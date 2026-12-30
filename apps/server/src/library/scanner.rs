//! Library scanning.
//!
//! A single worker processes scan requests one library at a time. A scan walks
//! the library folders, diffs the files against the database (size + mtime),
//! probes new/changed files through the transcoder with bounded concurrency,
//! writes items in short transactions, removes vanished files (unless their
//! drive is offline; a file renamed or moved keeps its row, and its new title
//! what people did with the old one), gives the audiobooks it touched what
//! their first parts say, refreshes sidecar artwork, subtitles and NFO files
//! (whose ids decide a title's match, and whose fields win over the online
//! source's), recomputes counts and finally lets the metadata agent enrich
//! new items. Titles that went leave what people watched of them for those
//! that come back ([`super::gone`]).
//!
//! The database has a single writer, which progress reports, logins and
//! edits wait for: whatever takes time (matching sidecar files, deciding
//! what changed) is done before taking it, and only changes are written.

use std::collections::{BTreeMap, HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{Duration, Instant};

use futures::StreamExt;
use parking_lot::Mutex;
use pley_transcoder_api::{MediaInfo, StreamKind};
use serde::{Deserialize, Serialize};
use sqlx::{Connection, SqliteConnection};
use tokio::sync::mpsc;

use super::nfo::{self, Nfo, NfoFields, NfoIds, NfoKind};
use super::parse::{AudiobookName, EpisodeName, parse_audiobook, parse_episode, parse_movie, parse_track, show_dir};
use super::scope::{MOST_PATHS, Scope};
use super::sidecar::{ExternalSub, Sidecars};
use super::walk::{Extra, ExtraKind, FoundFile, Walked, walk, walk_part};
use super::{LibraryKind, LibraryRow, get_library, list_libraries};
use crate::db::Db;
use crate::events::{EventBus, ScanPhase, ServerEvent};
use crate::metadata::MetadataAgent;
use crate::schedule::LibraryHold;
use crate::settings::SettingsStore;
use crate::store::Store;
use crate::transcoder::{Transcoder, TranscoderError};
use crate::util::{Pace, normalize_key, now, path_str, sort_title};

const PROBE_CONCURRENCY: usize = 6;
const WRITE_BATCH: usize = 64;
/// Rows changed per transaction when a scan applies what changed.
const CHANGE_BATCH: usize = 500;
/// How often, at most, a scan writing titles has the query planner's
/// statistics refreshed (see [`crate::db::Db::optimize`]): those of a
/// library a tenth the size make searches during a first scan take seconds,
/// long enough to keep the scan itself waiting for the database.
const STATISTICS_EVERY: Duration = Duration::from_secs(15);

#[derive(Debug, Clone, Serialize)]
pub struct ScanStatus {
    pub library_id: i64,
    pub library_name: String,
    pub phase: ScanPhase,
    pub processed: u64,
    pub total: u64,
    pub started_at: i64,
    /// The library's first scan: Home says how far it is.
    pub first: bool,
    /// About how many seconds its files have left to be read, or its
    /// titles' details to be fetched, once that can be told from how fast
    /// they've gone.
    pub left_secs: Option<u64>,
    /// The phase `left_secs` is told for, and how fast it goes.
    #[serde(skip)]
    pace: Option<(ScanPhase, Pace)>,
}

impl ScanStatus {
    /// A scan waiting for its turn from now.
    fn queued(library_id: i64, library_name: String) -> Self {
        Self {
            library_id,
            library_name,
            phase: ScanPhase::Queued,
            processed: 0,
            total: 0,
            started_at: now(),
            first: false,
            left_secs: None,
            pace: None,
        }
    }

    /// The scan is at `processed` of `total` in `phase`, with about how long
    /// that has left.
    fn update(&mut self, phase: ScanPhase, processed: u64, total: u64) {
        self.phase = phase;
        self.processed = processed;
        self.total = total;
        // Measured from where the phase began: reading files and fetching
        // details go at their own paces.
        if self.pace.is_none_or(|(measured, _)| measured != phase) {
            self.pace =
                matches!(phase, ScanPhase::Probing | ScanPhase::Metadata).then(|| (phase, Pace::new(processed)));
        }
        self.left_secs = self.pace.and_then(|(_, pace)| pace.left(processed, total));
    }
}

#[derive(Debug, Clone)]
struct ScanRequest {
    library_id: i64,
    /// Probe every file again, changed or not.
    force: bool,
    /// Walk the folders and write what changed.
    files: bool,
    /// Only where these paths changed ([`Scope`]); `None`: the whole
    /// library.
    changed: Option<Vec<PathBuf>>,
    /// Nothing but a scan of where paths changed was asked: none is needed
    /// when they changed only where scans never look.
    changes_only: bool,
    /// The library is still changing elsewhere, and is scanned again with the
    /// rest once it is quiet. Until then files are half copied, and half
    /// moved: this scan never looks at all of the library, and writes nothing
    /// when a file it looks at went or may be another's copy.
    meanwhile: bool,
    /// Then fetch metadata for the titles that have none.
    metadata: bool,
    /// Fetch every title's metadata again, not only what has none. Apart
    /// from `force`: a refresh that joins a waiting scan must not make it
    /// probe every file.
    refetch: bool,
}

impl ScanRequest {
    fn new(library_id: i64, force: bool, files: bool, metadata: bool, refetch: bool) -> Self {
        Self { library_id, force, files, changed: None, changes_only: false, meanwhile: false, metadata, refetch }
    }

    /// Two requests for one library as one: what either asked for. Files
    /// walked where either changed are walked where both did (all of them
    /// past [`MOST_PATHS`]), and a walk of the whole library takes in any
    /// other.
    fn merge(&mut self, other: ScanRequest) {
        self.changed = match (self.files, other.files) {
            (true, true) => match (self.changed.take(), other.changed) {
                (Some(mut mine), Some(theirs)) => {
                    mine.extend(theirs);
                    mine.sort();
                    mine.dedup();
                    (mine.len() <= MOST_PATHS).then_some(mine)
                }
                _ => None,
            },
            (false, true) => other.changed,
            (_, false) => self.changed.take(),
        };
        self.changes_only &= other.changes_only;
        self.meanwhile = match (self.files, other.files) {
            (true, true) => self.meanwhile && other.meanwhile,
            (true, false) => self.meanwhile,
            (false, _) => other.meanwhile,
        };
        self.force |= other.force;
        self.files |= other.files;
        self.metadata |= other.metadata;
        self.refetch |= other.refetch;
    }
}

pub struct Scanner {
    db: Db,
    transcoder: Arc<Transcoder>,
    events: EventBus,
    metadata: Arc<MetadataAgent>,
    store: Arc<Store>,
    settings: Arc<SettingsStore>,
    /// Held through a library's first scan (see [`crate::schedule`]).
    hold: Arc<LibraryHold>,
    queue: mpsc::UnboundedSender<ScanRequest>,
    status: Mutex<HashMap<i64, ScanStatus>>,
    /// Libraries being added, their first scans not queued yet (see
    /// [`Adding`]).
    adding: Mutex<HashSet<i64>>,
    /// First scans that finished while other first scans are under way:
    /// Home ticks them off until the last is done.
    first_done: Mutex<Vec<ScanStatus>>,
    failures: Mutex<ScanFailures>,
    /// What the last scan of all of each library couldn't reach.
    unreached: Mutex<HashMap<i64, Unreached>>,
    /// Libraries whose scans leave copies of a movie unmerged
    /// ([`super::merge`]) and show folders in their shows ([`super::shows`]),
    /// while an import holds the ids of their titles (see [`MergesHeld`]).
    merges_held: Mutex<HashSet<i64>>,
    /// The `tvshow.nfo` files the last scan of each library read
    /// ([`super::shows::NfoCache`]).
    show_nfos: Mutex<HashMap<i64, super::shows::NfoCache>>,
}

/// Has a library being added count as being scanned until dropped (see
/// [`Scanner::adding`]).
pub struct Adding {
    scanner: Arc<Scanner>,
    library: i64,
}

impl Drop for Adding {
    fn drop(&mut self) {
        self.scanner.adding.lock().remove(&self.library);
    }
}

/// Holds off merging copies of a movie, and moving show folders to other
/// shows, in libraries after their scans until dropped (see
/// [`Scanner::hold_merges`]).
pub struct MergesHeld {
    scanner: Arc<Scanner>,
    libraries: Vec<i64>,
}

impl Drop for MergesHeld {
    fn drop(&mut self) {
        let mut held = self.scanner.merges_held.lock();
        for library in &self.libraries {
            held.remove(library);
        }
    }
}

#[derive(Debug, Default, Clone, Copy)]
struct Totals {
    added: u64,
    /// Files changed, and files renamed or moved ([`Totals::moved`]).
    updated: u64,
    removed: u64,
    moved: u64,
}

/// What a scan went through and how long each of its phases took, for the
/// log: a slow scan says where its time went.
#[derive(Debug, Default)]
struct Phases {
    /// Of a scan of what changed, the folders (and library folders' files)
    /// it looked at.
    changed: Option<usize>,
    folders: usize,
    files: usize,
    /// Listing the folders, and indexing the sidecar files found.
    walk: Duration,
    /// Telling new, changed and vanished files apart.
    diff: Duration,
    /// Waiting for the transcoder's probes.
    probe: Duration,
    /// Saving files and items, removing vanished ones, counting children.
    write: Duration,
    /// Subtitles, local artwork and NFO files next to unchanged files.
    sidecars: Duration,
    metadata: Duration,
}

/// Whether a scan walked a folder with all it holds, its sidecar files
/// included: a scan of what changed walks only part of the library.
type Covers = Arc<dyn Fn(&Path) -> bool + Send + Sync>;

/// A duration for the log: `35ms`, `1.2s`.
fn took(duration: Duration) -> String {
    if duration < Duration::from_secs(1) {
        format!("{}ms", duration.as_millis())
    } else {
        format!("{:.1}s", duration.as_secs_f64())
    }
}

/// What a scan of a whole library couldn't reach, for Settings →
/// Troubleshooting.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Unreached {
    /// When it looked, in Unix seconds.
    pub at: i64,
    /// Library folders that weren't there, or were empty when they held
    /// media before (a drive not mounted).
    pub offline: Vec<PathBuf>,
    /// Folders within the others that couldn't be read.
    pub unreadable: Vec<PathBuf>,
    /// Drives within the others that are away ([`super::drives`]).
    pub drives: Vec<PathBuf>,
}

/// Libraries whose last scan failed. `walked_at` only moves when a scan
/// succeeds, so without this a library that cannot be scanned (a full disk, a
/// read-only or damaged database) would be walked and probed again every
/// minute.
#[derive(Debug, Default)]
pub struct ScanFailures {
    failed: HashMap<i64, Failed>,
}

#[derive(Debug, Clone)]
struct Failed {
    /// When the last scan failed.
    at: i64,
    /// How many failed in a row.
    times: u32,
    /// The last one's error.
    error: String,
}

impl ScanFailures {
    /// How long to wait after `failures` failed scans in a row: 5 minutes,
    /// doubling up to 6 hours, never longer than the scan interval.
    pub fn retry_delay(failures: u32, interval: i64) -> i64 {
        let delay = (300i64 << failures.saturating_sub(1).min(7)).min(6 * 3600);
        if interval > 0 { delay.min(interval) } else { delay }
    }

    /// When a library's last scan failed and why, if it did.
    pub fn last(&self, library_id: i64) -> Option<(i64, String)> {
        self.failed.get(&library_id).map(|failed| (failed.at, failed.error.clone()))
    }

    /// A scan ended at `at`: with `error`, or well.
    pub fn record(&mut self, library_id: i64, error: Option<String>, at: i64) {
        match error {
            Some(error) => {
                let times = self.failed.get(&library_id).map_or(0, |failed| failed.times) + 1;
                self.failed.insert(library_id, Failed { at, times, error });
            }
            None => {
                self.failed.remove(&library_id);
            }
        }
    }

    /// Whether a library whose last scan failed should not be scanned yet.
    pub fn backing_off(&self, library_id: i64, interval: i64, now: i64) -> bool {
        self.failed.get(&library_id).is_some_and(|failed| now - failed.at < Self::retry_delay(failed.times, interval))
    }

    /// Whether the periodic scan of `lib`, every `interval` seconds since it
    /// was last scanned whole (since its last scan, where that isn't
    /// known), is due.
    pub fn due(&self, lib: &LibraryRow, interval: i64, now: i64) -> bool {
        match self.failed.get(&lib.id) {
            Some(failed) => now - failed.at >= Self::retry_delay(failed.times, interval),
            None => lib.walked_at.or(lib.scanned_at).is_none_or(|t| now - t >= interval),
        }
    }
}

/// Moves the requests in `rx` to `pending`, one for each library.
fn take_requests(rx: &mut mpsc::UnboundedReceiver<ScanRequest>, pending: &mut Vec<ScanRequest>) {
    while let Ok(req) = rx.try_recv() {
        match pending.iter_mut().find(|p| p.library_id == req.library_id) {
            Some(existing) => existing.merge(req),
            None => pending.push(req),
        }
    }
}

impl Scanner {
    pub fn new(
        db: Db,
        transcoder: Arc<Transcoder>,
        events: EventBus,
        metadata: Arc<MetadataAgent>,
        store: Arc<Store>,
        settings: Arc<SettingsStore>,
        hold: Arc<LibraryHold>,
    ) -> Arc<Self> {
        let (tx, rx) = mpsc::unbounded_channel();
        let scanner = Arc::new(Self {
            db,
            transcoder,
            events,
            metadata,
            store,
            settings,
            hold,
            queue: tx,
            status: Mutex::default(),
            adding: Mutex::default(),
            first_done: Mutex::default(),
            failures: Mutex::default(),
            unreached: Mutex::default(),
            merges_held: Mutex::default(),
            show_nfos: Mutex::default(),
        });
        tokio::spawn(scanner.clone().worker(rx));
        scanner
    }

    /// Library `library_id` is being added: the periodic scan leaves it to
    /// whoever adds it, who takes this before the library can be listed and
    /// drops it once its first scan is queued. If adding it fails before
    /// that, the periodic scan picks it up.
    pub fn adding(self: &Arc<Self>, library_id: i64) -> Adding {
        self.adding.lock().insert(library_id);
        Adding { scanner: self.clone(), library: library_id }
    }

    /// Scans of `libraries` leave copies of a movie unmerged, and show
    /// folders in their shows, until the answer is dropped: an import's,
    /// while it brings what was done with the titles it found by their ids.
    pub fn hold_merges(self: &Arc<Self>, libraries: &[i64]) -> MergesHeld {
        self.merges_held.lock().extend(libraries);
        MergesHeld { scanner: self.clone(), libraries: libraries.to_vec() }
    }

    /// Whether the periodic scan of `lib` is due ([`ScanFailures::due`]).
    pub fn due(&self, lib: &LibraryRow, interval: i64) -> bool {
        self.failures.lock().due(lib, interval, now())
    }

    /// Whether a library whose last scan failed should not be scanned yet.
    pub fn backing_off(&self, library_id: i64, interval: i64) -> bool {
        self.failures.lock().backing_off(library_id, interval, now())
    }

    /// When the last scan of a library failed and why, if it did, and what
    /// the last one of all of it couldn't reach (`None`: there was none
    /// since the server started).
    pub fn trouble(&self, library_id: i64) -> (Option<(i64, String)>, Option<Unreached>) {
        (self.failures.lock().last(library_id), self.unreached.lock().get(&library_id).cloned())
    }

    /// Scans a library: its files, then metadata for what has none.
    pub fn enqueue(&self, library_id: i64, force: bool) {
        self.request(ScanRequest::new(library_id, force, true, true, force), false);
    }

    /// Scans where `paths` changed in a library ([`Scope`]), then fetches
    /// metadata for what has none. A library never scanned is scanned whole.
    pub fn enqueue_changes(&self, library_id: i64, paths: Vec<PathBuf>) {
        let request = ScanRequest {
            changed: (paths.len() <= MOST_PATHS).then_some(paths),
            changes_only: true,
            ..ScanRequest::new(library_id, false, true, true, false)
        };
        self.request(request, false);
    }

    /// Scans where `paths` changed in a library that is still changing
    /// elsewhere, as [`Self::enqueue_changes`] will with the rest.
    pub fn enqueue_settled(&self, library_id: i64, paths: Vec<PathBuf>) {
        let request = ScanRequest {
            changed: Some(paths),
            changes_only: true,
            meanwhile: true,
            ..ScanRequest::new(library_id, false, true, true, false)
        };
        self.request(request, false);
    }

    /// Scans a library just added: a first scan from the moment it's
    /// queued, so Home lists it while it waits behind another.
    pub fn enqueue_new(&self, library_id: i64) {
        self.request(ScanRequest::new(library_id, false, true, true, false), true);
    }

    /// Scans a library's files only, leaving metadata for later: the Plex
    /// import brings Plex's matches first, so the fetch finds their ids.
    pub fn enqueue_files(&self, library_id: i64) {
        self.request(ScanRequest::new(library_id, false, true, false, false), false);
    }

    /// Forgets the drive that was at `path` in a library, with its titles:
    /// the scan this queues takes them away ([`super::drives::forget`]).
    pub async fn forget_drive(&self, lib: &LibraryRow, path: &Path) -> sqlx::Result<()> {
        super::drives::forget(&self.db, lib, path).await?;
        if let Some(unreached) = self.unreached.lock().get_mut(&lib.id) {
            unreached.drives.retain(|drive| !drive.starts_with(path));
        }
        self.enqueue(lib.id, false);
        Ok(())
    }

    /// Fetches every title's metadata in a library again, without scanning
    /// its files: what TMDB says of them, their collections included.
    pub fn enqueue_refresh(&self, library_id: i64) {
        self.request(ScanRequest::new(library_id, false, false, true, true), false);
    }

    /// Fetches metadata for a library's titles that have none, without
    /// walking its folders again.
    pub fn enqueue_metadata(&self, library_id: i64) {
        self.request(ScanRequest::new(library_id, false, false, true, false), false);
    }

    /// Queues `req`; `first` when it's the library's first scan.
    fn request(&self, req: ScanRequest, first: bool) {
        let library_id = req.library_id;
        let mut status = self.status.lock();
        status.entry(library_id).or_insert_with(|| ScanStatus::queued(library_id, String::new())).first |= first;
        // Sent before the status is let go of: a scan of the library ending
        // now leaves the status to this one ([`Scanner::worker`]).
        let _ = self.queue.send(req);
        drop(status);
        self.tell(library_id, ScanPhase::Queued);
    }

    /// Tells apps the scan of a library is in `phase`, with nothing counted.
    fn tell(&self, library_id: i64, phase: ScanPhase) {
        self.events.send(ServerEvent::ScanProgress { library_id, phase, processed: 0, total: 0 });
    }

    pub async fn enqueue_all(&self, force: bool) -> sqlx::Result<()> {
        for lib in list_libraries(&self.db).await? {
            self.request(ScanRequest::new(lib.id, force, true, true, force), lib.scanned_at.is_none());
        }
        Ok(())
    }

    pub fn statuses(&self) -> Vec<ScanStatus> {
        let mut list: Vec<_> = self.status.lock().values().cloned().collect();
        // Seconds tie often, and the map has no order of its own: the
        // library added first goes first, so the list doesn't reshuffle.
        list.sort_by_key(|s| (s.started_at, s.library_id));
        list
    }

    /// The first scans done while others are queued or running; none once
    /// the last is done. A library scanned again since isn't among them.
    pub fn first_scans_done(&self) -> Vec<ScanStatus> {
        let status = self.status.lock();
        self.first_done.lock().iter().filter(|s| !status.contains_key(&s.library_id)).cloned().collect()
    }

    /// Whether a scan of a library is queued or running, or its first is
    /// about to be queued.
    pub fn is_scanning(&self, library_id: i64) -> bool {
        // In this order: a library being added has a status before it leaves
        // `adding`.
        self.adding.lock().contains(&library_id) || self.status.lock().contains_key(&library_id)
    }

    /// Where a library's scan is, while it's queued or running.
    pub fn status_of(&self, library_id: i64) -> Option<ScanStatus> {
        self.status.lock().get(&library_id).cloned()
    }

    async fn worker(self: Arc<Self>, mut rx: mpsc::UnboundedReceiver<ScanRequest>) {
        let mut pending: Vec<ScanRequest> = Vec::new();
        // A new library's files and metadata go before other library work,
        // and so do other first scans queued behind it: released between
        // two, the seek previews of the first would start beside the next.
        // A later scan, with no first scan to come, lets it go.
        let mut hold = None;
        loop {
            // One queued while the last ran keeps the hold; only an empty
            // queue lets library work go.
            if pending.is_empty()
                && let Ok(req) = rx.try_recv()
            {
                pending.push(req);
            }
            if pending.is_empty() {
                hold = None;
                match rx.recv().await {
                    Some(req) => pending.push(req),
                    None => break,
                }
            }
            take_requests(&mut rx, &mut pending);
            let req = pending.remove(0);
            if req.files && self.first_scan(req.library_id).await {
                hold.get_or_insert_with(|| self.hold.take());
            } else if hold.is_some() && !self.first_pending(&pending).await {
                // Only a library's first scan holds library work back: a
                // later one, with none to come, lets it go.
                hold = None;
            }
            let started = Instant::now();
            let result = self.scan(&req).await;
            let scanned = matches!(result, Ok(Some(_)));
            // A request that scanned nothing, or only where paths changed,
            // says nothing of a library whose scans of all of it fail: it
            // waits on.
            let in_part = matches!(&result, Ok(Some((_, phases))) if phases.changed.is_some());
            if (scanned && !in_part) || result.is_err() {
                let error = result.as_ref().err().map(|err| format!("{err:#}"));
                self.failures.lock().record(req.library_id, error, now());
            }
            match result {
                Ok(Some((t, p))) => tracing::info!(
                    "library {} scanned{} in {}: {} added, {} updated ({} moved), {} removed ({} folders, {} media files; \
                     walk {}, diff {}, probe {}, write {}, sidecars {}, metadata {})",
                    req.library_id,
                    p.changed.map(|n| format!(" where {n} folders changed")).unwrap_or_default(),
                    took(started.elapsed()),
                    t.added,
                    t.updated,
                    t.moved,
                    t.removed,
                    p.folders,
                    p.files,
                    took(p.walk),
                    took(p.diff),
                    took(p.probe),
                    took(p.write),
                    took(p.sidecars),
                    took(p.metadata)
                ),
                Ok(None) => {}
                Err(err) => tracing::error!("scan of library {} failed: {err:#}", req.library_id),
            }
            // Asked for again while it was scanned: its next scan is queued.
            let again = {
                let mut status = self.status.lock();
                let mut first_done = self.first_done.lock();
                take_requests(&mut rx, &mut pending);
                let again = pending.iter().any(|p| p.library_id == req.library_id);
                if let Some(done) = status.remove(&req.library_id) {
                    if again {
                        let mut next = ScanStatus::queued(req.library_id, done.library_name.clone());
                        next.first = done.first && !scanned;
                        status.insert(req.library_id, next);
                    }
                    if done.first && scanned {
                        first_done.retain(|s| s.library_id != req.library_id);
                        first_done.push(ScanStatus { phase: ScanPhase::Done, left_secs: None, ..done });
                    }
                }
                if !status.values().any(|s| s.first) {
                    first_done.clear();
                }
                again
            };
            self.tell(req.library_id, ScanPhase::Done);
            if again {
                self.tell(req.library_id, ScanPhase::Queued);
            }
        }
    }

    /// Whether one of `pending` is a library's first scan.
    async fn first_pending(&self, pending: &[ScanRequest]) -> bool {
        for req in pending {
            if req.files && self.first_scan(req.library_id).await {
                return true;
            }
        }
        false
    }

    /// Whether `library_id` was never scanned.
    async fn first_scan(&self, library_id: i64) -> bool {
        get_library(&self.db, library_id).await.ok().flatten().is_some_and(|lib| lib.scanned_at.is_none())
    }

    fn set_status(&self, lib: &LibraryRow, phase: ScanPhase, processed: u64, total: u64) {
        let mut status = self.status.lock();
        let entry = status.entry(lib.id).or_insert_with(|| ScanStatus {
            library_id: lib.id,
            library_name: lib.name.clone(),
            phase,
            processed,
            total,
            started_at: now(),
            first: false,
            left_secs: None,
            pace: None,
        });
        entry.library_name = lib.name.clone();
        entry.update(phase, processed, total);
        drop(status);
        self.events.send(ServerEvent::ScanProgress { library_id: lib.id, phase, processed, total });
    }

    async fn scan(&self, req: &ScanRequest) -> anyhow::Result<Option<(Totals, Phases)>> {
        let &ScanRequest { library_id, force, refetch, .. } = req;
        let Some(lib) = get_library(&self.db, library_id).await? else {
            return Ok(None);
        };
        if req.files
            && lib.scanned_at.is_none()
            && let Some(status) = self.status.lock().get_mut(&library_id)
        {
            status.first = true;
        }
        // Where paths changed: the part of the library they're in, unless
        // it was never scanned, every file is probed again, or titles of it
        // have lost their files, wherever those are.
        let scope = match &req.changed {
            Some(paths)
                if req.files && !force && lib.scanned_at.is_some() && !lost_files(&self.db, library_id).await? =>
            {
                let (roots, kind, mut paths, meanwhile) = (lib.paths(), lib.kind(), paths.clone(), req.meanwhile);
                crate::util::blocking(move || {
                    // For what went, the library folder's own files are
                    // looked at too: that waits for the rest.
                    if meanwhile {
                        paths.retain(|path| path.exists());
                    }
                    Ok(Scope::of(&roots, kind, &paths))
                })
                .await?
            }
            _ => None,
        };
        // Changes only where scans never look (a NAS's thumbnails, a recycle
        // bin) change nothing.
        let idle = scope.as_ref().map_or(req.meanwhile, Scope::is_empty);
        if idle && req.changes_only {
            return Ok(None);
        }
        self.events.send(ServerEvent::ScanStarted { library_id });
        let nothing = || (Totals::default(), Phases { changed: Some(0), ..Default::default() }, 0, 0);
        let (totals, mut phases, processed, total) = match scope {
            _ if idle => nothing(),
            // All of the library, where the part that changed isn't enough.
            mut scope if req.files => loop {
                if let Some(scanned) = self.scan_files(&lib, force, scope.take(), req.meanwhile).await? {
                    break scanned;
                }
                if req.meanwhile {
                    tracing::info!("library {library_id}: this waits until it no longer changes");
                    break nothing();
                }
                tracing::info!("library {library_id}: scanning all of it");
            },
            _ => (Totals::default(), Phases::default(), 0, 0),
        };
        // Whether the whole library was walked: as asked, or because the
        // part that changed wasn't enough.
        let whole = phases.changed.is_none();

        let mut phase = Instant::now();
        let kinds = if lib.is_mixed() { vec![LibraryKind::Movies, LibraryKind::Shows] } else { vec![lib.kind()] };
        for kind in kinds.into_iter().filter(|&k| req.metadata && self.metadata.enabled_for(k)) {
            self.set_status(&lib, ScanPhase::Metadata, 0, 0);
            let progress = |done: u64, total: u64| self.set_status(&lib, ScanPhase::Metadata, done, total);
            // Titles found nothing for are looked up again as the whole
            // library is scanned, not as each change in it is: some sources
            // answer a request a second.
            let mut section = lib.clone();
            section.kind = kind.as_str().to_owned();
            if let Err(err) = self.metadata.refresh_library(&section, refetch, whole, &progress).await {
                tracing::warn!("metadata refresh for library {} failed: {err:#}", lib.id);
            }
            self.events.send(ServerEvent::LibraryChanged { library_id });
        }
        // Copies of a movie matched to the same title (by TMDB, or by their
        // NFO files without it) become one movie.
        if (lib.kind() == LibraryKind::Movies || lib.is_mixed()) && !self.merges_held.lock().contains(&library_id) {
            match super::merge::same_movies(&self.db, library_id).await {
                Ok(merged) if !merged.is_empty() => self.events.send(ServerEvent::LibraryChanged { library_id }),
                Ok(_) => {}
                Err(err) => tracing::warn!("merging copies of the same movie in library {library_id} failed: {err}"),
            }
        }
        // Now that new titles are matched, those that came back get what
        // people watched of them before they went.
        match super::gone::give_back(&self.db, library_id).await {
            Ok(given) if given > 0 => self.events.send(ServerEvent::LibraryChanged { library_id }),
            Ok(_) => {}
            Err(err) => tracing::warn!("giving titles of library {library_id} their watch state back failed: {err}"),
        }
        if totals.removed > 0 || totals.moved > 0 {
            self.metadata.prune_people().await;
        }
        phases.metadata = phase.elapsed();
        if req.files {
            // New and changed files get their fingerprint; then whatever
            // removed items left behind goes.
            let store = self.store.clone();
            let removed = totals.removed > 0;
            tokio::spawn(async move {
                store.fingerprint_pending().await;
                if removed && let Err(err) = store.clean().await {
                    tracing::warn!("storage clean-up failed: {err:#}");
                }
            });
        }

        self.set_status(&lib, ScanPhase::Done, processed, total);
        self.events.send(ServerEvent::ScanFinished {
            library_id,
            added: totals.added,
            updated: totals.updated,
            removed: totals.removed,
        });
        phase = Instant::now();
        self.db.optimize().await;
        phases.write += phase.elapsed();
        Ok(Some((totals, phases)))
    }

    /// The files part of a scan: walks the folders, probes and writes what
    /// changed, sidecars and NFO files, counts, and the overrides over it.
    /// With a `scope`, only that part of the library. Gives the totals, the
    /// phases' times, and the files probed of those to probe; `None`, with
    /// nothing written, when that part isn't enough: a file may have moved
    /// to or from the rest of the library ([`Scope::missed`],
    /// [`half_a_move`]), or may yet, `meanwhile`.
    async fn scan_files(
        &self,
        lib: &LibraryRow,
        force: bool,
        scope: Option<Scope>,
        meanwhile: bool,
    ) -> anyhow::Result<Option<(Totals, Phases, u64, u64)>> {
        let library_id = lib.id;
        let kind = lib.kind();
        let folders: HashMap<_, _> = lib.mixed_folders().unwrap_or_default().into_iter().collect();
        let has_shows = kind == LibraryKind::Shows || !folders.is_empty();
        let mixed = !folders.is_empty();
        let read_nfo = self.metadata.read_nfo();
        let strm_files = self.settings.get().strm_files;
        let roots = lib.paths();
        self.set_status(lib, ScanPhase::Walking, 0, 0);

        let mut phase = Instant::now();
        // In a TV library, with the show each episode and bonus material is
        // in (see `super::shows`).
        let mut existing: Vec<KnownFile> = sqlx::query_as(if has_shows {
            "SELECT f.id, f.item_id, f.path, COALESCE(f.link_size, f.size) AS size, f.mtime, f.probed, f.external_subs,
                    f.duration_ms, CASE i.kind WHEN 'episode' THEN i.grandparent_id WHEN 'extra' THEN (SELECT id FROM items WHERE id = i.parent_id AND kind = 'show') END
                    AS show_id
                 FROM media_files f JOIN items i ON i.id = f.item_id WHERE f.library_id = ?"
        } else {
            "SELECT id, item_id, path, COALESCE(link_size, size) AS size, mtime, probed, external_subs, duration_ms,
                    NULL AS show_id
                 FROM media_files WHERE library_id = ?"
        })
        .bind(library_id)
        .fetch_all(&self.db.read)
        .await?;
        // The folders media was found in before, and the drives in them (see
        // `super::drives`).
        let super::drives::Recorded { folders: known_ids, drives } = super::drives::recorded(&self.db, lib).await?;
        let reading = phase.elapsed();

        // Sidecar files are indexed once: matching them file by file against
        // the whole library made every scan quadratic in its size.
        phase = Instant::now();
        let walk = {
            let roots = roots.clone();
            // Not those on a drive mounted in a library folder: its folder may
            // go for as long as it is away.
            let known: Vec<String> = match scope {
                Some(_) => existing
                    .iter()
                    .filter(|file| !super::drives::mounted(&drives, Path::new(&file.path)))
                    .map(|file| file.path.clone())
                    .collect(),
                None => Vec::new(),
            };
            crate::util::blocking(move || {
                // Of the library folders that were the same folders before
                // and after the walk (not mounted or unmounted meanwhile).
                let before: Vec<_> = roots.iter().map(|root| super::walk::folder_id(root)).collect();
                let mut walked = match &scope {
                    Some(scope) => walk_part(&roots, kind, scope.parts()),
                    None => walk(&roots, kind),
                };
                // A title's folder that went from a library folder without
                // a change naming it may be anywhere in the library under
                // another name: only all of it tells.
                if scope.as_ref().is_some_and(|scope| scope.missed(&walked.listed, known.iter().map(String::as_str))) {
                    tracing::info!("library {library_id}: changes went unnoticed");
                    return Ok(None);
                }
                if mixed {
                    super::mixed::classify(&mut walked, &folders, read_nfo, strm_files);
                }
                let sidecars = Sidecars::new(std::mem::take(&mut walked.sidecars));
                let folder_ids: HashMap<PathBuf, super::walk::FolderId> = roots
                    .iter()
                    .zip(before)
                    .filter_map(|(root, before)| {
                        let id = before?;
                        (super::walk::folder_id(root) == Some(id)).then(|| (root.clone(), id))
                    })
                    .collect();
                Ok(Some((walked, Arc::new(sidecars), scope.map(Arc::new), folder_ids)))
            })
            .await?
        };
        let Some((mut walked, sidecars, scope, folder_ids)) = walk else { return Ok(None) };
        let mut phases = Phases {
            changed: scope.as_ref().map(|scope| scope.len()),
            folders: walked.folders,
            files: walked.media.len(),
            walk: phase.elapsed(),
            ..Default::default()
        };
        // Whether a folder's files and sidecar files were all walked: always
        // in a scan of the whole library.
        let covers: Covers = {
            let scope = scope.clone();
            Arc::new(move |dir: &Path| scope.as_ref().is_none_or(|scope| scope.covers(dir)))
        };

        phase = Instant::now();
        // Files outside what was walked are as they were (none of them is
        // taken for gone, renamed or moved), and a library folder with one
        // still holds media.
        let mut holds_media: HashSet<&PathBuf> = walked.media.iter().map(|file| &file.root).collect();
        let mut outside = Vec::new();
        if let Some(scope) = &scope {
            (existing, outside) = existing.into_iter().partition(|file| scope.holds(Path::new(&file.path)));
            for file in &outside {
                holds_media.extend(roots.iter().filter(|root| Path::new(&file.path).starts_with(root)));
            }
        }
        let existing_by_path: HashMap<&str, &KnownFile> = existing.iter().map(|f| (f.path.as_str(), f)).collect();

        let mut to_process = Vec::new();
        let mut unchanged = Vec::new();
        let mut reclassified = HashMap::new();
        let mut seen = HashSet::new();
        // `.strm` files turned off: left out, so those listed before go.
        for file in walked.media.iter().filter(|f| strm_files || !super::walk::is_strm(&f.path)) {
            let key = path_str(&file.path);
            match existing_by_path.get(key.as_str()) {
                Some(known)
                    if mixed
                        && known.show_id.is_some() != (file.kind == LibraryKind::Shows)
                        && known.size == file.size
                        && known.mtime == file.mtime =>
                {
                    // A new folder type keeps stream data even if probing is unavailable.
                    reclassified.insert(key.clone(), known.duration_ms);
                    to_process.push(file.clone());
                }
                Some(known) if !force && known.size == file.size && known.mtime == file.mtime && known.probed => {
                    unchanged.push((known.id, file.path.clone(), known.external_subs.clone()));
                }
                _ => to_process.push(file.clone()),
            }
            seen.insert(key);
        }
        // A root that suddenly holds no media at all may be an unmounted
        // drive: the mount point, another folder, exists but is empty. Its
        // items are kept, unless it is the folder in which media was found
        // before, emptied (where that can't be told, they are kept too). A
        // scan of part of the library takes the files it left as they were
        // to be there (a folder that went may well have held all the media
        // of what was looked at), and says nothing of a library folder it
        // didn't list.
        let listed = |root: &PathBuf| scope.is_none() || walked.listed.contains_key(root);
        let empty: Vec<&PathBuf> = roots.iter().filter(|root| !holds_media.contains(root) && listed(root)).collect();
        for root in empty {
            if !walked.offline_roots.contains(root) && existing.iter().any(|f| Path::new(&f.path).starts_with(root)) {
                let known = known_ids.get(&path_str(root));
                if folder_ids.get(root).zip(known).is_some_and(|(id, known)| id.same_folder(known)) {
                    tracing::info!("library folder {} was emptied; its titles go", root.display());
                } else {
                    tracing::warn!("library folder {} is empty; assuming its drive is not mounted", root.display());
                    walked.offline_roots.push(root.clone());
                }
            }
        }
        // So may a drive within one.
        let files = existing.iter().chain(&outside).map(|file| Path::new(&file.path));
        let away = super::drives::look(&self.db, lib, &drives, &walked, files, &*covers).await?;
        walked.away = away.drives;
        if scope.is_none() {
            let (offline, unreadable) = (walked.offline_roots.clone(), walked.unreadable.clone());
            let unreached = Unreached { at: now(), offline, unreadable, drives: away.named };
            self.unreached.lock().insert(library_id, unreached);
        }
        // The folders media was found in this time are those to tell apart
        // next time, if it was all on their own device. Media on another (a
        // drive mounted in the folder, or one a link leads to) can go while
        // the folder stays the same: such a folder is never taken for
        // emptied. Only a scan of the whole library sees all of a folder's
        // media; any scan forgets a folder found to hold some elsewhere.
        // Only what changed is written.
        let mut found_in: HashMap<&PathBuf, bool> = HashMap::new();
        for file in &walked.media {
            let own = folder_ids.get(&file.root).is_some_and(|id| file.device == Some(id.device));
            *found_in.entry(&file.root).or_insert(true) &= own;
        }
        let changed: Vec<(String, super::walk::FolderId)> = folder_ids
            .iter()
            .filter(|(root, _)| scope.is_none() && found_in.get(root) == Some(&true))
            .map(|(root, id)| (path_str(root), *id))
            .filter(|(path, id)| known_ids.get(path) != Some(id))
            .collect();
        let paths: HashSet<String> = roots.iter().map(|root| path_str(root)).collect();
        let elsewhere: HashSet<String> =
            found_in.iter().filter(|(_, own)| !**own).map(|(root, _)| path_str(root)).collect();
        let dropped: Vec<&String> =
            known_ids.keys().filter(|path| !paths.contains(*path) || elsewhere.contains(*path)).collect();
        if !changed.is_empty() || !dropped.is_empty() {
            let mut tx = self.db.write.begin().await?;
            for (path, id) in &changed {
                sqlx::query(
                    "INSERT INTO library_folders (library_id, path, device, inode, created) VALUES (?, ?, ?, ?, ?)
                     ON CONFLICT (library_id, path)
                     DO UPDATE SET device = excluded.device, inode = excluded.inode, created = excluded.created",
                )
                .bind(library_id)
                .bind(path)
                .bind(id.device)
                .bind(id.inode)
                .bind(id.created)
                .execute(&mut *tx)
                .await?;
            }
            for path in dropped {
                sqlx::query("DELETE FROM library_folders WHERE library_id = ? AND path = ?")
                    .bind(library_id)
                    .bind(path)
                    .execute(&mut *tx)
                    .await?;
            }
            tx.commit().await?;
        }
        let missing: Vec<&KnownFile> = existing
            .iter()
            .filter(|f| !seen.contains(&f.path) && !walked.maybe_unavailable(Path::new(&f.path)))
            .collect();
        let playable = existing.iter().filter(|f| seen.contains(&f.path)).chain(&outside);
        let (kept, vanished) = kept_for_drives(&missing, &drives, &walked.away, playable);
        let removed: Vec<i64> = vanished.iter().map(|f| f.id).collect();
        // A new file that is a vanished one renamed or moved keeps its row
        // and its title's state (see `Writer::write` and `relink`).
        let new: Vec<&FoundFile> =
            to_process.iter().filter(|f| !existing_by_path.contains_key(path_str(&f.path).as_str())).collect();
        // While the library changes, what went may be on its way elsewhere in
        // it, and a new file the size of another a copy that takes its place:
        // both ends are told together once the library is quiet.
        if meanwhile {
            let sizes: HashSet<i64> = outside.iter().map(|file| file.size).collect();
            if !missing.is_empty() || new.iter().any(|file| sizes.contains(&file.size)) {
                tracing::info!("library {library_id}: a file may be on its way elsewhere");
                return Ok(None);
            }
        }
        let moved = moved_files(&self.db, &missing, &new).await?;
        // A scan of part of the library may see one end of a move only: a
        // title left without files, whose file came where no change named,
        // or a new file that went from where none did. All of the library
        // shows both, and the title keeps what was done with it.
        if scope.is_some() && half_a_move(&existing, &outside, &vanished, &new, &moved).await? {
            tracing::info!("library {library_id}: a file may have moved where no change named");
            return Ok(None);
        }
        // Its bytes are the same: what probing found in it stands, unless
        // every file is to be probed again (read as its turn comes).
        let probed: HashSet<i64> = missing.iter().filter(|f| f.probed).map(|f| f.id).collect();
        let probed_before: HashMap<String, i64> = if force {
            HashMap::new()
        } else {
            moved.iter().filter(|(_, id)| probed.contains(id)).map(|(path, id)| (path.clone(), *id)).collect()
        };
        // A book whose files go or change may begin with another part after
        // the scan, or with none: it is read again (see `read_books`).
        let mut books = HashSet::new();
        if kind == LibraryKind::Audiobooks {
            let files: Vec<i64> = removed
                .iter()
                .copied()
                .chain(to_process.iter().filter_map(|f| existing_by_path.get(path_str(&f.path).as_str()).map(|k| k.id)))
                .collect();
            if !files.is_empty() {
                let parents: Vec<i64> = sqlx::query_scalar(
                    "SELECT DISTINCT i.parent_id FROM media_files f JOIN items i ON i.id = f.item_id
                     WHERE f.id IN (SELECT value FROM json_each(?)) AND i.kind = 'part' AND i.parent_id IS NOT NULL",
                )
                .bind(serde_json::to_string(&files)?)
                .fetch_all(&self.db.read)
                .await?;
                books.extend(parents);
            }
        }
        // Which show each show folder of a TV library goes into, and the
        // files of those that go to another show (see `super::shows`).
        let mut placement = super::shows::Placement::default();
        let mut moves = HashMap::new();
        if has_shows {
            let tvshow_nfo = |path: &Path| path.file_stem().is_some_and(|stem| stem.eq_ignore_ascii_case("tvshow"));
            let scan = super::shows::Scan {
                library_id,
                media: walked
                    .media
                    .iter()
                    .filter(|f| f.kind == LibraryKind::Shows && (strm_files || !super::walk::is_strm(&f.path)))
                    .collect(),
                known: existing.iter().filter_map(|f| Some((f.path.as_str(), (f.show_id?, f.duration_ms)))).collect(),
                sidecars: sidecars.clone(),
                read_nfo: self.metadata.read_nfo(),
                listed: walked
                    .nfo_files
                    .iter()
                    .filter(|(path, _)| tvshow_nfo(path))
                    .map(|(p, v)| (p.clone(), *v))
                    .collect(),
                unavailable: walked.unavailable(),
                held: self.merges_held.lock().contains(&library_id),
                // The shows with show folders outside a scan of part of the
                // library (not just files directly in a library folder).
                outside: scope.as_ref().map(|_| {
                    let in_show_folder = |path: &Path| {
                        let root = roots
                            .iter()
                            .filter(|root| path.starts_with(root))
                            .max_by_key(|root| root.as_os_str().len());
                        root.is_some_and(|root| show_dir(path, root).is_some())
                    };
                    let mut shows = HashSet::new();
                    for file in &outside {
                        if let Some(show) = file.show_id
                            && !shows.contains(&show)
                            && in_show_folder(Path::new(&file.path))
                        {
                            shows.insert(show);
                        }
                    }
                    shows
                }),
            };
            match super::shows::plan(&self.db, scan, &self.show_nfos).await? {
                Some(planned) => (placement, moves) = planned,
                None => {
                    tracing::info!("library {library_id}: a show's folders change where it has others");
                    return Ok(None);
                }
            }
        }
        // Those that aren't read again anyway are written again as they are.
        let mut as_they_are: HashSet<_> = reclassified.keys().cloned().collect();
        moves.extend(reclassified);
        if !moves.is_empty() {
            let reading: HashSet<String> = to_process.iter().map(|f| path_str(&f.path)).collect();
            for file in &walked.media {
                let path = path_str(&file.path);
                if moves.contains_key(&path) && !reading.contains(&path) {
                    to_process.push(file.clone());
                    as_they_are.insert(path);
                }
            }
        }

        phases.diff = reading + phase.elapsed();

        let mut totals = Totals { removed: removed.len() as u64, ..Default::default() };
        let total = to_process.len() as u64;
        self.set_status(lib, ScanPhase::Probing, 0, total);
        // Probes and writes take turns: the time spent writing is taken out
        // of the probing time.
        phase = Instant::now();
        let mut writing = Duration::ZERO;
        // (Not for `.strm` files, which a scan doesn't probe, nor for files
        // renamed or moved, or whose show folder went to another show.)
        let to_probe = to_process.iter().any(|file| {
            let path = path_str(&file.path);
            !super::walk::is_strm(&file.path)
                && !probed_before.contains_key(path.as_str())
                && !as_they_are.contains(&path)
        });
        if to_probe && !self.transcoder.is_available() {
            self.transcoder.wait_ready(Duration::from_secs(90)).await;
        }

        // Shows are named after the folders that stay theirs before the
        // writes, so that the bonus material of a folder that leaves finds
        // its new show.
        let left: Vec<i64> = placement.leaving.iter().map(|(_, show)| *show).collect();
        if !left.is_empty() || !placement.paths.is_empty() || !placement.keys_changed.is_empty() {
            if !left.is_empty() {
                tracing::info!("library {library_id}: {} show folders go to another show", left.len());
            }
            let mut tx = self.db.write.begin().await?;
            super::shows::prepare(&mut tx, &placement).await?;
            tx.commit().await?;
        }
        let last = super::merge::last_item(&mut *self.db.read.acquire().await?).await?;
        let mut writer = Writer::new(lib, &sidecars, force, moved, placement.keys, last);
        let (as_they_are, moves) = (&as_they_are, &moves);
        let mut batch: Vec<(FoundFile, ProbeOutcome)> = Vec::with_capacity(WRITE_BATCH);
        let mut processed = 0u64;
        let mut last_emit = Instant::now();
        let mut last_flush = Instant::now();
        let mut last_statistics = Instant::now();
        let transcoder = self.transcoder.clone();
        // Bonus material goes in after the movies and shows it belongs to.
        let (extras, regular): (Vec<FoundFile>, Vec<FoundFile>) =
            to_process.into_iter().partition(|f| f.extra.is_some());
        for files in [regular, extras] {
            let mut results = futures::stream::iter(files.into_iter().map(|file| {
                let transcoder = transcoder.clone();
                let before = probed_before.get(path_str(&file.path).as_str()).copied();
                let db = self.db.clone();
                async move {
                    if !as_they_are.is_empty() {
                        let path = path_str(&file.path);
                        if as_they_are.contains(&path) {
                            return (file, ProbeOutcome::Moved(moves.get(&path).copied().flatten()));
                        }
                    }
                    // What a `.strm` file names isn't asked by a scan (see
                    // `crate::strm`): only the file is read.
                    if super::walk::is_strm(&file.path) {
                        let path = file.path.clone();
                        let key = crate::util::blocking(move || Ok(crate::strm::key_of(&path))).await.ok().flatten();
                        return (file, ProbeOutcome::Link(key));
                    }
                    if let Some(id) = before
                        && let Some(info) = probe_found(&db, id).await
                    {
                        return (file, ProbeOutcome::Ok(info));
                    }
                    let outcome = match transcoder.probe(&path_str(&file.path)).await {
                        Ok(info) => ProbeOutcome::Ok(Box::new(info)),
                        // ffprobe ran and cannot read the file: don't retry every scan.
                        Err(TranscoderError::Api { code, message, .. }) if code == "ffmpeg_failed" => {
                            tracing::warn!("could not probe {}: {message}", file.path.display());
                            ProbeOutcome::Failed
                        }
                        // Unreachable transcoder, timeout (sleeping NAS), …: try again next scan.
                        Err(err) => {
                            tracing::debug!("probe of {} postponed: {err}", file.path.display());
                            ProbeOutcome::Unavailable
                        }
                    };
                    (file, outcome)
                }
            }))
            .buffer_unordered(PROBE_CONCURRENCY);

            while let Some(result) = results.next().await {
                batch.push(result);
                processed += 1;
                if batch.len() >= WRITE_BATCH || last_flush.elapsed() > Duration::from_millis(750) {
                    let flushing = Instant::now();
                    self.flush(&mut writer, &mut batch, &existing_by_path, &mut totals, moves).await?;
                    if last_statistics.elapsed() > STATISTICS_EVERY {
                        self.db.optimize().await;
                        last_statistics = Instant::now();
                    }
                    writing += flushing.elapsed();
                    last_flush = Instant::now();
                }
                if last_emit.elapsed() > Duration::from_millis(400) {
                    self.set_status(lib, ScanPhase::Probing, processed, total);
                    last_emit = Instant::now();
                }
            }
            let flushing = Instant::now();
            self.flush(&mut writer, &mut batch, &existing_by_path, &mut totals, moves).await?;
            writing += flushing.elapsed();
        }
        self.set_status(lib, ScanPhase::Probing, processed, total);
        phases.probe = phase.elapsed().saturating_sub(writing);

        // Vanished files go (not those renamed or moved), and so do the items
        // they leave empty.
        phase = Instant::now();
        let kept: Vec<(i64, i64)> =
            kept.iter().filter(|f| !writer.relinked.contains(&f.id)).map(|f| (f.id, f.item_id)).collect();
        let replaced = super::drives::replaced(&self.db, &kept, &writer.written).await?;
        let removed: Vec<i64> =
            removed.into_iter().filter(|id| !writer.relinked.contains(id)).chain(replaced).collect();
        totals.removed = removed.len() as u64;
        totals.moved = writer.relinked.len() as u64;
        for chunk in removed.chunks(CHANGE_BATCH) {
            let placeholders = vec!["?"; chunk.len()].join(",");
            let sql = format!("DELETE FROM media_files WHERE id IN ({placeholders})");
            let mut q = sqlx::query(sqlx::AssertSqlSafe(sql.as_str()));
            for id in chunk {
                q = q.bind(id);
            }
            let mut tx = self.db.write.begin().await?;
            if q.execute(&mut *tx).await?.rows_affected() > 0 {
                // Listings show an item's files (sizes, bitrates): one that
                // keeps its other files still lists differently.
                sqlx::query(
                    "INSERT INTO listing_versions (scope, id, version) VALUES ('library', ?, 1)
                     ON CONFLICT (scope, id) DO UPDATE SET version = version + 1",
                )
                .bind(library_id)
                .execute(&mut *tx)
                .await?;
            }
            tx.commit().await?;
        }
        if lib.is_mixed() {
            let mut tx = self.db.write.begin().await?;
            labels_follow(&mut tx, library_id).await?;
            tx.commit().await?;
        }
        let mut containers = Vec::new();
        loop {
            let mut tx = self.db.write.begin().await?;
            let Some(went) = relink(&mut tx, library_id).await? else { break };
            tx.commit().await?;
            containers.extend(went);
        }
        let mut tx = self.db.write.begin().await?;
        // Seasons that folders left get a folder of theirs again, also after
        // a scan that stopped before.
        if has_shows {
            super::shows::season_folders(&mut tx, library_id, &roots).await?;
        }
        // A movie whose files went to another, but for one that is gone,
        // goes into it now (unless a file of it renamed took what was done
        // with it to another above).
        for &(from, into) in &writer.versions {
            super::merge::absorb(&mut tx, from, into).await?;
        }
        cleanup_orphans(&mut tx, library_id, &containers).await?;
        tx.commit().await?;
        if kind == LibraryKind::Audiobooks {
            books.extend(writer.containers.values());
            // And books a scan stopped part way made but never read: their
            // files are unchanged since, so nothing above names them.
            // `read_books` always gives a book its writers.
            let unread: Vec<i64> = sqlx::query_scalar(
                "SELECT id FROM items
                 WHERE library_id = ? AND kind = 'audiobook' AND authors IS NULL AND metadata_locked = 0",
            )
            .bind(library_id)
            .fetch_all(&self.db.read)
            .await?;
            books.extend(unread);
            self.read_books(lib, books).await?;
        }
        writing += phase.elapsed();

        // Sidecar subtitles and local artwork can change without their video
        // changing. What changed is worked out from the index, off the async
        // workers and without the writer; only that is written.
        // A scan of part of the library leaves the items it didn't walk all
        // of as they are, and looks only at those of the files it walked,
        // with their seasons and shows, albums and artists.
        phase = Instant::now();
        let touched = match &scope {
            None => None,
            Some(_) => {
                let mut ids: HashSet<i64> =
                    existing.iter().map(|file| file.item_id).chain(writer.written.iter().copied()).collect();
                let above: Vec<(Option<i64>, Option<i64>)> = sqlx::query_as(
                    "SELECT parent_id, grandparent_id FROM items WHERE id IN (SELECT value FROM json_each(?))",
                )
                .bind(serde_json::to_string(&ids)?)
                .fetch_all(&self.db.read)
                .await?;
                ids.extend(above.into_iter().flat_map(|(parent, grandparent)| [parent, grandparent]).flatten());
                Some(serde_json::to_string(&ids)?)
            }
        };
        let rows: Vec<ArtworkRow> =
            sqlx::query_as(ARTWORK_ROWS).bind(library_id).bind(&touched).fetch_all(&self.db.read).await?;
        let (subtitles, artwork) = {
            let sidecars = sidecars.clone();
            let covers = covers.clone();
            crate::util::blocking(move || {
                // Music and audiobooks have no subtitles (scans don't look
                // for them).
                let subtitles = if kind.is_audio() {
                    Vec::new()
                } else {
                    let unchanged = unchanged.into_iter().filter(|(_, path, _)| path.parent().is_some_and(&*covers));
                    subtitle_changes(unchanged.collect(), &sidecars)
                };
                Ok((subtitles, artwork_changes(rows, &sidecars, &*covers)))
            })
            .await?
        };
        for chunk in subtitles.chunks(CHANGE_BATCH) {
            let mut tx = self.db.write.begin().await?;
            for change in chunk {
                // Unless something else changed it meanwhile.
                sqlx::query("UPDATE media_files SET external_subs = ? WHERE id = ? AND external_subs = ?")
                    .bind(&change.subs)
                    .bind(change.file_id)
                    .bind(&change.before)
                    .execute(&mut *tx)
                    .await?;
            }
            tx.commit().await?;
        }
        let at = now();
        for chunk in artwork.chunks(CHANGE_BATCH) {
            let mut tx = self.db.write.begin().await?;
            for change in chunk {
                change.save(&mut tx, at).await?;
            }
            tx.commit().await?;
        }
        if subtitles.len() + artwork.len() > 0 {
            tracing::debug!(
                "library {library_id}: subtitles of {} files and artwork of {} items changed",
                subtitles.len(),
                artwork.len()
            );
        }
        // NFO files too, before what they set is applied below.
        if !kind.is_audio() {
            self.read_nfos(lib, &sidecars, &mut walked, covers, touched.as_deref()).await?;
        }
        phases.sidecars = phase.elapsed();

        phase = Instant::now();
        let mut tx = self.db.write.begin().await?;
        update_counts(&mut tx, library_id).await?;
        // The periodic scan, of the whole library, is due on time however
        // often parts of it change.
        sqlx::query(
            "UPDATE libraries SET scanned_at = ?1, walked_at = CASE WHEN ?2 THEN ?1 ELSE walked_at END WHERE id = ?3",
        )
        .bind(now())
        .bind(scope.is_none())
        .bind(library_id)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        // Scanning rewrites titles of unmatched items and local artwork; NFO
        // files win, and hand edits over them.
        crate::overrides::apply_library(&self.db, library_id).await?;
        writing += phase.elapsed();
        self.events.send(ServerEvent::LibraryChanged { library_id });
        phases.write = writing;
        Ok(Some((totals, phases, processed, total)))
    }

    /// See [`read_books`].
    async fn read_books(&self, lib: &LibraryRow, books: HashSet<i64>) -> anyhow::Result<()> {
        read_books(&self.db, lib, books).await
    }

    /// Reads the NFO files of the library's movies, shows, seasons and
    /// episodes that appeared or changed, and lets go of those that went
    /// (all of them when NFO files aren't read). Like artwork, what changed
    /// is worked out off the async workers and without the writer, and only
    /// that is written. Of the `touched` items only (a JSON array), when
    /// given.
    async fn read_nfos(
        &self,
        lib: &LibraryRow,
        sidecars: &Arc<Sidecars>,
        walked: &mut Walked,
        covers: Covers,
        touched: Option<&str>,
    ) -> anyhow::Result<()> {
        let rows: Vec<NfoRow> = sqlx::query_as(NFO_ROWS).bind(lib.id).bind(touched).fetch_all(&self.db.read).await?;
        if rows.is_empty() {
            return Ok(());
        }
        let files: Vec<(i64, String)> =
            sqlx::query_as(NFO_FILES).bind(lib.id).bind(touched).fetch_all(&self.db.read).await?;
        let context = NfoContext {
            read: self.metadata.read_nfo(),
            roots: lib.paths(),
            auto: lib
                .mixed_folders()
                .unwrap_or_default()
                .into_iter()
                .filter_map(|(root, kind)| (kind == super::FolderKind::Auto).then_some(root))
                .collect(),
            shows: super::mixed::show_folders(walked.nfo_files.keys()),
            unavailable: walked.unavailable(),
            listed: std::mem::take(&mut walked.nfo_files),
            region: crate::ratings::region(&self.db).await?,
            covers,
        };
        let changes = {
            let sidecars = sidecars.clone();
            crate::util::blocking(move || Ok(nfo_changes(rows, files, &sidecars, &context))).await?
        };
        for chunk in changes.chunks(CHANGE_BATCH) {
            let mut tx = self.db.write.begin().await?;
            for change in chunk {
                change.save(&mut tx).await?;
            }
            tx.commit().await?;
        }
        let read = changes.iter().filter(|c| c.after.is_some()).count();
        if !changes.is_empty() {
            tracing::info!("library {}: {read} NFO files read, {} gone", lib.id, changes.len() - read);
        }
        Ok(())
    }

    /// Writes `batch`. `moves` are the files that go to another show, with
    /// their length.
    async fn flush(
        &self,
        writer: &mut Writer<'_>,
        batch: &mut Vec<(FoundFile, ProbeOutcome)>,
        existing: &HashMap<&str, &KnownFile>,
        totals: &mut Totals,
        moves: &HashMap<String, Option<i64>>,
    ) -> anyhow::Result<()> {
        if batch.is_empty() {
            return Ok(());
        }
        let mut tx = self.db.write.begin().await?;
        for (file, outcome) in batch.drain(..) {
            let path = path_str(&file.path);
            let known = existing.get(path.as_str());
            // A forced rescan while the transcoder is down must not replace
            // good probe data (and music tags) with nothing. A file whose
            // show changes still goes there, as it is.
            let outcome = match outcome {
                ProbeOutcome::Unavailable if known.is_some_and(|k| k.size == file.size && k.mtime == file.mtime) => {
                    match moves.get(&path) {
                        Some(duration) => ProbeOutcome::Moved(*duration),
                        None => continue,
                    }
                }
                outcome => outcome,
            };
            // A file renamed or moved is a file changed.
            let moved = writer.moved.get(path.as_str()).copied();
            let is_new = known.is_none() && moved.is_none();
            // Where the file was: what kept people from it goes with it.
            let was = match (known, moved) {
                (Some(known), _) => super::merge::place(&mut tx, known.item_id).await?,
                (None, Some(id)) => {
                    let item: Option<i64> = sqlx::query_scalar("SELECT item_id FROM media_files WHERE id = ?")
                        .bind(id)
                        .fetch_optional(&mut *tx)
                        .await?;
                    match item {
                        Some(item) => super::merge::place(&mut tx, item).await?,
                        None => None,
                    }
                }
                (None, None) => None,
            };
            match writer.write(&mut tx, &file, outcome).await {
                Ok(_) if is_new => totals.added += 1,
                Ok(item) => {
                    totals.updated += 1;
                    let made = match item {
                        Some(item) => super::merge::place(&mut tx, item).await?,
                        None => None,
                    };
                    if let (Some(made), Some(was)) = (made, was) {
                        super::merge::keep_limits(&mut tx, made, was, writer.last).await?;
                    }
                    let Some((known, item)) = known.zip(item).filter(|(known, item)| known.item_id != *item) else {
                        continue;
                    };
                    match file.kind {
                        // A movie whose every file now makes another (copies
                        // their names once made a movie of their own, now
                        // read as that one's editions) goes into it, with
                        // what was done with it: as its last file does, since
                        // a scan that stopped after would leave it without
                        // files, to be removed by the next. One with a file
                        // left is seen again once the files that went are
                        // removed.
                        LibraryKind::Movies if known.show_id.is_none() => {
                            if !super::merge::absorb(&mut tx, known.item_id, item).await? {
                                writer.versions.push((known.item_id, item));
                            }
                        }
                        // An episode whose file went to another, as when its
                        // show folder went to another show, gives it what was
                        // done with it once it has no file left, as a file
                        // renamed does (`relink`).
                        LibraryKind::Shows | LibraryKind::Movies => {
                            sqlx::query("UPDATE media_files SET moved_from = COALESCE(moved_from, ?) WHERE id = ?")
                                .bind(known.item_id)
                                .bind(known.id)
                                .execute(&mut *tx)
                                .await?;
                        }
                        LibraryKind::Music | LibraryKind::Audiobooks => {}
                    }
                }
                Err(err) => tracing::warn!("could not save {}: {err:#}", file.path.display()),
            }
        }
        tx.commit().await?;
        Ok(())
    }
}

/// A media file of the library as the database knows it.
#[derive(sqlx::FromRow)]
struct KnownFile {
    id: i64,
    item_id: i64,
    path: String,
    /// The file's own size: a `.strm` file's, not its media's.
    size: i64,
    mtime: i64,
    probed: bool,
    external_subs: String,
    duration_ms: Option<i64>,
    /// In a TV library, the show its episode or bonus material is in.
    show_id: Option<i64>,
}

enum ProbeOutcome {
    Ok(Box<MediaInfo>),
    /// The transcoder could not be reached or timed out: store the file
    /// unprobed (unless it is already known), retry next scan.
    Unavailable,
    /// ffprobe rejected the file: store it as probed so we don't retry every scan.
    Failed,
    /// A `.strm` file, with the key of the address it names
    /// ([`crate::strm::Target::key`]; `None`: it names nothing to play). Its
    /// media is looked at when it is first opened or played.
    Link(Option<String>),
    /// An unchanged file whose folder went to another show: not read again,
    /// with the length read from it before.
    Moved(Option<i64>),
}

/// Writes items for scanned files, caching container ids for the scan.
struct Writer<'a> {
    library_id: i64,
    sidecars: &'a Sidecars,
    containers: HashMap<String, i64>,
    /// A scan of every file again, changed or not.
    force: bool,
    /// New files that are vanished ones renamed or moved, by their paths,
    /// with the vanished files' ids ([`moved_files`]), until written.
    moved: HashMap<String, i64>,
    /// The ids of those written.
    relinked: HashSet<i64>,
    /// Known files, where they were, that now make another movie, which
    /// kept other files: the movie each was in, and the one it is in now.
    versions: Vec<(i64, i64)>,
    /// The items files were written to.
    written: HashSet<i64>,
    /// Show folder → the key of the show its episodes go into
    /// ([`super::shows`]).
    shows: HashMap<PathBuf, String>,
    /// The last item there was before the scan wrote any.
    last: i64,
}

struct NewItem {
    parent_id: Option<i64>,
    grandparent_id: Option<i64>,
    kind: &'static str,
    key: String,
    title: String,
    /// What it sorts by, when its title's [`sort_title`] isn't it.
    sort_title: Option<String>,
    original_title: Option<String>,
    year: Option<i32>,
    idx: Option<i32>,
    disc: Option<i32>,
    duration_ms: Option<i64>,
    path: Option<String>,
    release_date: Option<String>,
    genres: Option<String>,
    tmdb_id: Option<i64>,
    imdb_id: Option<String>,
    tvdb_id: Option<i64>,
}

impl NewItem {
    fn new(kind: &'static str, key: String, title: String) -> Self {
        Self {
            parent_id: None,
            grandparent_id: None,
            kind,
            key,
            title,
            sort_title: None,
            original_title: None,
            year: None,
            idx: None,
            disc: None,
            duration_ms: None,
            path: None,
            release_date: None,
            genres: None,
            tmdb_id: None,
            imdb_id: None,
            tvdb_id: None,
        }
    }
}

impl<'a> Writer<'a> {
    fn new(
        lib: &LibraryRow,
        sidecars: &'a Sidecars,
        force: bool,
        moved: HashMap<String, i64>,
        shows: HashMap<PathBuf, String>,
        last: i64,
    ) -> Self {
        Self {
            library_id: lib.id,
            sidecars,
            containers: HashMap::new(),
            force,
            moved,
            relinked: HashSet::new(),
            versions: Vec::new(),
            written: HashSet::new(),
            shows,
            last,
        }
    }

    /// Writes `file` and the item it is in, whose id it gives (none for
    /// bonus material whose movie or show isn't in the library yet).
    async fn write(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        outcome: ProbeOutcome,
    ) -> anyhow::Result<Option<i64>> {
        let (info, probed, link, as_it_is) = match outcome {
            ProbeOutcome::Ok(info) => (Some(*info), true, None, None),
            ProbeOutcome::Unavailable => (None, false, None, None),
            ProbeOutcome::Failed => (None, true, None, None),
            ProbeOutcome::Link(key) => (None, true, Some(key), None),
            ProbeOutcome::Moved(duration) => (None, true, None, Some(duration)),
        };
        let duration = as_it_is.unwrap_or_else(|| info.as_ref().and_then(|i| i.duration_ms));
        let item_id = match (&file.extra, file.kind) {
            (Some(extra), _) => match self.write_extra(conn, file, extra, duration).await? {
                Some(id) => id,
                // Its movie or show is not in the library (yet): next scan.
                None => return Ok(None),
            },
            (None, LibraryKind::Movies) => self.write_movie(conn, file, duration).await?,
            (None, LibraryKind::Shows) => self.write_episode(conn, file, duration).await?,
            (None, LibraryKind::Music) => self.write_track(conn, file, info.as_ref(), duration).await?,
            (None, LibraryKind::Audiobooks) => self.write_part(conn, file, info.as_ref(), duration).await?,
        };
        let path = path_str(&file.path);
        self.written.insert(item_id);
        if as_it_is.is_some() {
            // The file is as it was: only its episode changed.
            sqlx::query("UPDATE media_files SET item_id = ? WHERE library_id = ? AND path = ?")
                .bind(item_id)
                .bind(self.library_id)
                .bind(&path)
                .execute(&mut *conn)
                .await?;
            return Ok(Some(item_id));
        }
        let subs = if file.kind.is_audio() { Vec::new() } else { self.sidecars.subtitles(&file.path) };
        // A file renamed or moved keeps its row, and with it its id, the
        // subtitles people added to it and its markers. The item it was a
        // file of is noted until its new one has what people did with it
        // (`relink`), the next scan's if this one stops before.
        let Some(id) = self.moved.remove(&path) else {
            match link {
                Some(key) => {
                    upsert_link(conn, self.library_id, item_id, file, key.as_deref(), &subs, self.force).await?
                }
                None => upsert_file(conn, self.library_id, item_id, file, info.as_ref(), &subs, probed).await?,
            }
            return Ok(Some(item_id));
        };
        // Renamed and written together, or neither (a savepoint).
        let mut both = conn.begin().await?;
        sqlx::query("UPDATE media_files SET path = ?, moved_from = COALESCE(moved_from, item_id) WHERE id = ?")
            .bind(&path)
            .bind(id)
            .execute(&mut *both)
            .await?;
        match link {
            Some(key) => {
                upsert_link(&mut both, self.library_id, item_id, file, key.as_deref(), &subs, self.force).await?
            }
            None => upsert_file(&mut both, self.library_id, item_id, file, info.as_ref(), &subs, probed).await?,
        }
        both.commit().await?;
        self.relinked.insert(id);
        Ok(Some(item_id))
    }

    async fn container(&mut self, conn: &mut SqliteConnection, item: NewItem) -> anyhow::Result<i64> {
        if let Some(id) = self.containers.get(&item.key) {
            return Ok(*id);
        }
        let key = item.key.clone();
        let id = upsert_item(conn, self.library_id, &item).await?;
        self.containers.insert(key, id);
        Ok(id)
    }

    /// Bonus material, as an item under its movie or show.
    async fn write_extra(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        extra: &Extra,
        duration: Option<i64>,
    ) -> anyhow::Result<Option<i64>> {
        let Some(owner) = self.extra_owner(conn, file, extra).await? else {
            tracing::debug!("no movie or show for the extra {}", file.path.display());
            return Ok(None);
        };
        let stem = file.path.file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default();
        let mut item = NewItem::new("extra", format!("extra:{}", path_str(&file.path)), extra_title(&stem, extra));
        item.parent_id = Some(owner);
        item.duration_ms = duration;
        let id = upsert_item(conn, self.library_id, &item).await?;
        sqlx::query("UPDATE items SET extra_type = ? WHERE id = ?")
            .bind(extra.kind.as_str())
            .bind(id)
            .execute(&mut *conn)
            .await?;
        Ok(Some(id))
    }

    /// The movie or show bonus material belongs to: the movie whose file is
    /// in the owner folder (by name for `…-trailer` files, or the folder's
    /// only movie), or the show its show folder goes into
    /// ([`super::shows`]), else the show of that folder (or of that season
    /// folder).
    async fn extra_owner(
        &self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        extra: &Extra,
    ) -> sqlx::Result<Option<i64>> {
        if file.kind == LibraryKind::Shows
            && let Some(key) = show_dir(&file.path, file.naming_root())
                .filter(|folder| extra.owner_dir.starts_with(folder))
                .and_then(|folder| self.shows.get(&folder))
        {
            let show = match self.containers.get(key) {
                Some(id) => Some(*id),
                None => {
                    sqlx::query_scalar("SELECT id FROM items WHERE library_id = ? AND key = ?")
                        .bind(self.library_id)
                        .bind(key)
                        .fetch_optional(&mut *conn)
                        .await?
                }
            };
            if show.is_some() {
                return Ok(show);
            }
        }
        let dir = path_str(&extra.owner_dir);
        match file.kind {
            LibraryKind::Movies => {
                // The paths that begin with the folder's, a range of their
                // index: LIKE would go through every file of the library.
                let candidates: Vec<(i64, String)> = sqlx::query_as(
                    "SELECT f.item_id, f.path FROM media_files f JOIN items i ON i.id = f.item_id
                     WHERE f.library_id = ? AND i.kind = 'movie' AND f.path >= ? AND f.path < ?",
                )
                .bind(self.library_id)
                .bind(&dir)
                .bind(format!("{dir}{}", char::MAX))
                .fetch_all(&mut *conn)
                .await?;
                let direct: Vec<(i64, String)> = candidates
                    .into_iter()
                    .filter(|(_, path)| Path::new(path).parent() == Some(extra.owner_dir.as_path()))
                    .collect();
                if let Some(stem) = &extra.owner_stem {
                    let named = direct.iter().find(|(_, path)| {
                        Path::new(path).file_stem().is_some_and(|s| s.to_string_lossy().eq_ignore_ascii_case(stem))
                    });
                    if let Some((id, _)) = named {
                        return Ok(Some(*id));
                    }
                }
                let movies: HashSet<i64> = direct.iter().map(|(id, _)| *id).collect();
                Ok(if movies.len() == 1 { movies.into_iter().next() } else { None })
            }
            LibraryKind::Shows => {
                let row: Option<(i64, String, Option<i64>)> = sqlx::query_as(
                    "SELECT id, kind, parent_id FROM items
                     WHERE library_id = ? AND kind IN ('show', 'season') AND path = ? ORDER BY kind = 'season' LIMIT 1",
                )
                .bind(self.library_id)
                .bind(&dir)
                .fetch_optional(&mut *conn)
                .await?;
                Ok(row.map(|(id, kind, parent)| if kind == "season" { parent.unwrap_or(id) } else { id }))
            }
            LibraryKind::Music | LibraryKind::Audiobooks => Ok(None),
        }
    }

    async fn write_movie(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        duration: Option<i64>,
    ) -> anyhow::Result<i64> {
        Ok(movie_for_file(conn, self.library_id, &file.path, &file.root, duration, true).await?)
    }

    async fn write_episode(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        duration: Option<i64>,
    ) -> anyhow::Result<i64> {
        let name = parse_episode(&file.path, file.naming_root());
        // The show its folder goes into (see `super::shows`), else the one
        // its name makes.
        let show_key = match name.show_dir.as_ref().and_then(|dir| self.shows.get(dir)) {
            Some(key) => key.clone(),
            None => super::shows::name_key(&name.show, name.show_year, name.show_tmdb_id),
        };
        let mut show = NewItem::new("show", show_key, name.show.clone());
        show.year = name.show_year;
        show.tmdb_id = name.show_tmdb_id;
        show.tvdb_id = name.show_tvdb_id;
        show.imdb_id = name.show_imdb_id.clone();
        show.path = name.show_dir.as_deref().map(path_str);
        let show_id = self.container(conn, show).await?;

        let mut season =
            NewItem::new("season", format!("season:{show_id}:{}", name.season), season_title(name.season.into()));
        season.parent_id = Some(show_id);
        season.idx = Some(name.season);
        season.path = name.season_dir.as_deref().map(path_str);
        let season_id = self.container(conn, season).await?;

        let title = episode_title(&name, &file.path);
        let key = match name.episode {
            Some(number) => format!("episode:{season_id}:{number}"),
            // No number in the name: the title tells the episode apart, so
            // a season's unnumbered episodes never merge into one. Metadata
            // may number it by its title (see `metadata`).
            None => format!("episode:{season_id}:title:{}", normalize_key(&title)),
        };
        let mut episode = NewItem::new("episode", key, title);
        episode.parent_id = Some(season_id);
        episode.grandparent_id = Some(show_id);
        episode.idx = name.episode;
        episode.duration_ms = duration;
        episode.release_date = name.air_date.clone();
        episode.year = name.air_date.as_deref().and_then(|d| d.get(..4)).and_then(|y| y.parse().ok());
        Ok(upsert_item(conn, self.library_id, &episode).await?)
    }

    async fn write_track(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        info: Option<&MediaInfo>,
        duration: Option<i64>,
    ) -> anyhow::Result<i64> {
        let empty = Default::default();
        let tags = info.map(|i| &i.tags).unwrap_or(&empty);
        let name = parse_track(&file.path, &file.root, tags);

        let mut artist =
            NewItem::new("artist", format!("artist:{}", normalize_key(&name.album_artist)), name.album_artist.clone());
        artist.path = name.artist_dir.as_deref().map(path_str);
        let artist_id = self.container(conn, artist).await?;

        let genres = name.genre.as_ref().map(|g| serde_json::json!([g]).to_string());
        let mut album =
            NewItem::new("album", format!("album:{artist_id}:{}", normalize_key(&name.album)), name.album.clone());
        album.parent_id = Some(artist_id);
        album.year = name.year;
        album.path = Some(path_str(&name.album_dir));
        album.genres = genres.clone();
        let album_id = self.container(conn, album).await?;

        let mut track = NewItem::new("track", format!("track:{}", path_str(&file.path)), name.title.clone());
        track.parent_id = Some(album_id);
        track.grandparent_id = Some(artist_id);
        track.idx = name.track;
        track.disc = name.disc;
        track.year = name.year;
        track.duration_ms = duration;
        track.genres = genres;
        track.original_title = (name.artist != name.album_artist).then(|| name.artist.clone());
        Ok(upsert_item(conn, self.library_id, &track).await?)
    }
}

impl Writer<'_> {
    /// An audiobook's file: a part of its book, which is made when it's
    /// new. What the book says (its title, writers, series…) comes after the
    /// scan's writes, from its first part (see [`Scanner::read_books`]).
    async fn write_part(
        &mut self,
        conn: &mut SqliteConnection,
        file: &FoundFile,
        info: Option<&MediaInfo>,
        duration: Option<i64>,
    ) -> anyhow::Result<i64> {
        let empty = Default::default();
        let tags = info.map(|i| &i.tags).unwrap_or(&empty);
        let name = parse_audiobook(&file.path, &file.root, tags);
        let book_id = self.book(conn, &name).await?;

        let mut part = NewItem::new("part", format!("part:{}", path_str(&file.path)), name.part_title);
        // Parts sort by their files' names (see `library::part_order`).
        part.sort_title = Some(name.part_sort);
        part.parent_id = Some(book_id);
        part.idx = name.part;
        part.disc = name.disc;
        part.year = name.year;
        part.duration_ms = duration;
        Ok(upsert_item(conn, self.library_id, &part).await?)
    }

    /// The book `name`'s file is a part of: one that exists is left as it
    /// is, a new one is made with what `name` says.
    async fn book(&mut self, conn: &mut SqliteConnection, name: &AudiobookName) -> anyhow::Result<i64> {
        let key = format!("audiobook:{}", name.book_key);
        if let Some(id) = self.containers.get(&key) {
            return Ok(*id);
        }
        let known: Option<i64> = sqlx::query_scalar("SELECT id FROM items WHERE library_id = ? AND key = ?")
            .bind(self.library_id)
            .bind(&key)
            .fetch_optional(&mut *conn)
            .await?;
        let id = match known {
            Some(id) => id,
            None => {
                let mut book = NewItem::new("audiobook", key.clone(), name.title.clone());
                book.year = name.year;
                book.path = name.book_dir.as_deref().map(path_str);
                upsert_item(conn, self.library_id, &book).await?
            }
        };
        self.containers.insert(key, id);
        Ok(id)
    }
}

/// Of the books in a JSON array, the first part of each, with the tags
/// read from its file: in the order parts play, of those whose files were
/// read. Only the first parts' files are fetched whole.
const FIRST_PARTS: &str = concat!(
    "SELECT r.book, f.path, f.media_info FROM (
        SELECT p.parent_id AS book, f.id AS file,
               ROW_NUMBER() OVER (PARTITION BY p.parent_id ORDER BY f.media_info IS NULL, ",
    super::part_order!(),
    ") AS n
        FROM items p JOIN media_files f ON f.item_id = p.id
        WHERE p.parent_id IN (SELECT value FROM json_each(?)) AND p.kind = 'part') r
     JOIN media_files f ON f.id = r.file
     WHERE r.n = 1"
);

#[derive(sqlx::FromRow)]
struct FirstPart {
    book: i64,
    path: String,
    media_info: Option<String>,
}

/// The tags of a file's stored `MediaInfo`, without the rest of it.
#[derive(Deserialize)]
struct StoredTags {
    #[serde(default)]
    tags: BTreeMap<String, String>,
}

/// Gives `books` of library `lib` what their first parts say of them: their
/// titles, writers, series and the rest. A scan reads a book's files in any
/// order, and one file added later (untagged, say) must not decide it. The
/// tags are the ones stored when the files were read; like artwork, this is
/// worked out without the writer, and only changes are written.
pub(crate) async fn read_books(db: &Db, lib: &LibraryRow, books: HashSet<i64>) -> anyhow::Result<()> {
    if books.is_empty() {
        return Ok(());
    }
    let firsts: Vec<FirstPart> =
        sqlx::query_as(FIRST_PARTS).bind(serde_json::to_string(&books)?).fetch_all(&db.read).await?;
    let roots = lib.paths();
    let names = crate::util::blocking(move || {
        Ok(firsts
            .into_iter()
            .filter_map(|first| {
                let tags = first.media_info.as_deref().and_then(|info| serde_json::from_str::<StoredTags>(info).ok());
                let path = PathBuf::from(first.path);
                // The library's folder the file was found in, the deepest
                // when one is in another.
                let root =
                    roots.iter().filter(|root| path.starts_with(root)).max_by_key(|root| root.as_os_str().len())?;
                Some((first.book, parse_audiobook(&path, root, &tags.map(|t| t.tags).unwrap_or_default())))
            })
            .collect::<Vec<_>>())
    })
    .await?;
    let at = now();
    for chunk in names.chunks(CHANGE_BATCH) {
        let mut tx = db.write.begin().await?;
        for (book, name) in chunk {
            save_book(&mut tx, *book, name, at).await?;
        }
        tx.commit().await?;
    }
    Ok(())
}

/// Book `id` is what its files say again, for the next refresh to fill in
/// the rest: `clear`'s details go first (those the files don't give, such
/// as a release date, would stay otherwise), then its first part is read
/// again, and hand edits go back over it.
pub(crate) async fn read_book_again(db: &Db, id: i64, clear: &[&str]) -> anyhow::Result<()> {
    // The details a book's files or sources give; the title is always read again.
    const CLEARED: &[&str] =
        &["year", "summary", "genres", "release_date", "authors", "narrators", "series", "series_index"];
    let mut tx = db.write.begin().await?;
    for column in CLEARED.iter().filter(|c| clear.contains(c)) {
        // `column` is one of CLEARED, so formatting it into SQL is safe.
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE items SET {column} = NULL, metadata_at = NULL WHERE id = ? AND kind = 'audiobook'"
        )))
        .bind(id)
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    let library: Option<i64> = sqlx::query_scalar("SELECT library_id FROM items WHERE id = ? AND kind = 'audiobook'")
        .bind(id)
        .fetch_optional(&db.read)
        .await?;
    if let Some(library) = library
        && let Some(lib) = super::get_library(db, library).await?
    {
        read_books(db, &lib, HashSet::from([id])).await?;
    }
    crate::overrides::apply(db, &[id]).await?;
    Ok(())
}

/// Writes what a book's first part says of it where that changed: its
/// folder, and unless its details are locked, the rest. That takes away
/// what an online source filled in, so the book is looked up again after
/// the scan.
async fn save_book(conn: &mut SqliteConnection, id: i64, name: &AudiobookName, now: i64) -> anyhow::Result<()> {
    let path = name.book_dir.as_deref().map(path_str);
    sqlx::query("UPDATE items SET path = ?1, updated_at = ?2 WHERE id = ?3 AND path IS NOT ?1")
        .bind(&path)
        .bind(now)
        .bind(id)
        .execute(&mut *conn)
        .await?;
    let genres = name.genre.as_ref().map(|g| serde_json::json!([g]).to_string());
    let authors = serde_json::to_string(&name.authors)?;
    let narrators = (!name.narrators.is_empty()).then(|| serde_json::to_string(&name.narrators)).transpose()?;
    sqlx::query(
        "UPDATE items SET title = ?1, sort_title = ?2, year = ?3, genres = ?4, authors = ?5, narrators = ?6,
                          series = ?7, series_index = ?8, summary = ?9, updated_at = ?10, metadata_at = NULL
         WHERE id = ?11 AND metadata_locked = 0
           AND (title IS NOT ?1 OR sort_title IS NOT ?2 OR year IS NOT ?3 OR genres IS NOT ?4 OR authors IS NOT ?5
                OR narrators IS NOT ?6 OR series IS NOT ?7 OR series_index IS NOT ?8 OR summary IS NOT ?9)",
    )
    .bind(&name.title)
    .bind(sort_title(&name.title))
    .bind(name.year)
    .bind(genres)
    .bind(authors)
    .bind(narrators)
    .bind(&name.series)
    .bind(name.series_index)
    .bind(&name.summary)
    .bind(now)
    .bind(id)
    .execute(&mut *conn)
    .await?;
    Ok(())
}

/// A season's title before metadata names it.
fn season_title(number: i64) -> String {
    if number == 0 { "Specials".to_owned() } else { format!("Season {number}") }
}

/// An episode's title from its file's name: the title in it, else its
/// number (`Episode 3`, `Episodes 1-2`), else the name itself.
fn episode_title(name: &EpisodeName, file: &Path) -> String {
    name.title.clone().unwrap_or_else(|| match (name.episode, name.episode_end) {
        (Some(number), Some(end)) => format!("Episodes {number}-{end}"),
        (Some(number), None) => format!("Episode {number}"),
        (None, _) => file.file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default(),
    })
}

/// A movie file's key: its TMDB id when its name gives one, else its title
/// and year.
pub(super) fn movie_key(path: &Path, root: &Path) -> String {
    let name = parse_movie(path, root);
    match name.tmdb_id {
        Some(id) => format!("movie:tmdb:{id}"),
        None => format!("movie:{}:{}", normalize_key(&name.title), name.year.unwrap_or(0)),
    }
}

/// The movie a file is a copy of: the one its name's key makes, or, with
/// `aliases`, the movie that key's movie was merged into
/// ([`super::merge`]).
pub(super) async fn movie_for_file(
    conn: &mut SqliteConnection,
    library_id: i64,
    path: &Path,
    root: &Path,
    duration: Option<i64>,
    aliases: bool,
) -> sqlx::Result<i64> {
    let key = movie_key(path, root);
    if aliases {
        let merged: Option<i64> =
            sqlx::query_scalar("SELECT item_id FROM item_aliases WHERE library_id = ? AND key = ?")
                .bind(library_id)
                .bind(&key)
                .fetch_optional(&mut *conn)
                .await?;
        if let Some(id) = merged {
            return Ok(id);
        }
    }
    let name = parse_movie(path, root);
    let mut item = NewItem::new("movie", key, name.title);
    item.year = name.year;
    item.duration_ms = duration;
    item.tmdb_id = name.tmdb_id;
    item.imdb_id = name.imdb_id;
    item.path = path.parent().filter(|p| *p != root).map(path_str);
    upsert_item(conn, library_id, &item).await
}

async fn upsert_item(conn: &mut SqliteConnection, library_id: i64, item: &NewItem) -> sqlx::Result<i64> {
    let now = now();
    // Titles and years come from the files until a metadata agent matched the
    // item; music tags keep them (MusicBrainz only fills in what they lack).
    sqlx::query_scalar(
        "INSERT INTO items (id, library_id, parent_id, grandparent_id, kind, key, title, sort_title, original_title, year, idx,
                            disc, duration_ms, path, release_date, genres, tmdb_id, imdb_id, tvdb_id, added_at, updated_at)
         VALUES ((SELECT last + 1 FROM item_ids), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, key) DO UPDATE SET
            parent_id = excluded.parent_id,
            grandparent_id = excluded.grandparent_id,
            title = CASE WHEN (items.metadata_at IS NULL OR items.kind IN ('artist', 'album')) AND items.metadata_locked = 0 THEN excluded.title ELSE items.title END,
            sort_title = CASE WHEN (items.metadata_at IS NULL OR items.kind IN ('artist', 'album')) AND items.metadata_locked = 0 THEN excluded.sort_title ELSE items.sort_title END,
            original_title = CASE WHEN (items.metadata_at IS NULL OR items.kind IN ('artist', 'album')) AND items.metadata_locked = 0 THEN excluded.original_title ELSE items.original_title END,
            year = CASE WHEN (items.metadata_at IS NULL OR items.kind IN ('artist', 'album')) AND items.metadata_locked = 0 THEN COALESCE(excluded.year, items.year) ELSE items.year END,
            -- A name without a number keeps the one metadata gave it by title.
            idx = COALESCE(excluded.idx, items.idx),
            disc = excluded.disc,
            duration_ms = COALESCE(excluded.duration_ms, items.duration_ms),
            -- A show stays named after its first folder: the scan names it
            -- after another when that one goes (see `shows::place`).
            path = CASE WHEN items.kind = 'show' THEN COALESCE(items.path, excluded.path)
                        ELSE COALESCE(excluded.path, items.path) END,
            release_date = COALESCE(excluded.release_date, items.release_date),
            genres = COALESCE(excluded.genres, items.genres),
            tmdb_id = COALESCE(items.tmdb_id, excluded.tmdb_id),
            imdb_id = COALESCE(items.imdb_id, excluded.imdb_id),
            tvdb_id = COALESCE(items.tvdb_id, excluded.tvdb_id),
            updated_at = excluded.updated_at
         RETURNING id",
    )
    .bind(library_id)
    .bind(item.parent_id)
    .bind(item.grandparent_id)
    .bind(item.kind)
    .bind(&item.key)
    .bind(&item.title)
    .bind(item.sort_title.clone().unwrap_or_else(|| sort_title(&item.title)))
    .bind(&item.original_title)
    .bind(item.year)
    .bind(item.idx)
    .bind(item.disc)
    .bind(item.duration_ms)
    .bind(&item.path)
    .bind(&item.release_date)
    .bind(&item.genres)
    .bind(item.tmdb_id)
    .bind(&item.imdb_id)
    .bind(item.tvdb_id)
    .bind(now)
    .bind(now)
    .fetch_one(conn)
    .await
}

async fn upsert_file(
    conn: &mut SqliteConnection,
    library_id: i64,
    item_id: i64,
    file: &FoundFile,
    info: Option<&MediaInfo>,
    subs: &[ExternalSub],
    probed: bool,
) -> anyhow::Result<()> {
    let video = info.and_then(|i| i.video());
    let audio = info.and_then(|i| i.default_audio());
    let container = info
        .and_then(|i| i.container.clone())
        .or_else(|| file.path.extension().map(|e| e.to_string_lossy().to_ascii_lowercase()));
    let (path, duration_ms) = (path_str(&file.path), info.and_then(|i| i.duration_ms));
    crate::markers::forget_other_cut(conn, library_id, &path, (file.size, file.mtime), duration_ms).await?;
    let now = now();
    sqlx::query(
        "INSERT INTO media_files (id, item_id, library_id, path, size, mtime, container, duration_ms, bitrate, width,
                                  height, video_codec, dynamic_range, audio_codec, media_info, external_subs, probed,
                                  added_at, updated_at)
         VALUES ((SELECT last + 1 FROM file_ids), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(path, library_id) DO UPDATE SET
            item_id = excluded.item_id, size = excluded.size, mtime = excluded.mtime,
            container = excluded.container, duration_ms = excluded.duration_ms, bitrate = excluded.bitrate,
            width = excluded.width, height = excluded.height, video_codec = excluded.video_codec,
            dynamic_range = excluded.dynamic_range,
            audio_codec = excluded.audio_codec, media_info = excluded.media_info, external_subs = excluded.external_subs,
            probed = excluded.probed, updated_at = excluded.updated_at,
            -- A changed file gets fingerprinted again.
            fingerprint = CASE WHEN media_files.size = excluded.size AND media_files.mtime = excluded.mtime
                               THEN media_files.fingerprint END",
    )
    .bind(item_id)
    .bind(library_id)
    .bind(path)
    .bind(file.size)
    .bind(file.mtime)
    .bind(container)
    .bind(duration_ms)
    .bind(info.and_then(|i| i.bitrate))
    .bind(video.and_then(|v| v.width))
    .bind(video.and_then(|v| v.height))
    .bind(video.map(|v| v.codec.clone()))
    .bind(video.map(|v| v.dynamic_range().as_str()))
    .bind(audio.map(|a| a.codec.clone()))
    .bind(info.map(serde_json::to_string).transpose()?)
    .bind(serde_json::to_string(subs)?)
    .bind(probed)
    .bind(now)
    .bind(now)
    .execute(conn)
    .await?;
    Ok(())
}

/// [`upsert_file`] for a `.strm` file, which names the address `link_key`
/// tells from others. What was found of its media when it was played (its
/// streams, its length, its size: see [`crate::strm::ready`]) stays for as
/// long as the file names that address, unless every file is scanned again
/// (`force`); else it is unknown until the file is opened or played, and
/// its container reads `strm` meanwhile.
async fn upsert_link(
    conn: &mut SqliteConnection,
    library_id: i64,
    item_id: i64,
    file: &FoundFile,
    link_key: Option<&str>,
    subs: &[ExternalSub],
    force: bool,
) -> anyhow::Result<()> {
    let now = now();
    sqlx::query(
        "INSERT INTO media_files (id, item_id, library_id, path, size, link_size, link_key, mtime, container,
                                  external_subs, probed, added_at, updated_at)
         VALUES ((SELECT last + 1 FROM file_ids), ?1, ?2, ?3, 0, ?4, ?5, ?6, 'strm', ?7, 1, ?8, ?8)
         ON CONFLICT(path, library_id) DO UPDATE SET
            item_id = excluded.item_id, link_size = excluded.link_size,
            link_key = excluded.link_key, mtime = excluded.mtime, external_subs = excluded.external_subs,
            probed = 1, updated_at = excluded.updated_at,
            size = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.size ELSE 0 END,
            container = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.container
                             ELSE 'strm' END,
            duration_ms = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.duration_ms END,
            bitrate = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.bitrate END,
            width = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.width END,
            height = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.height END,
            video_codec = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.video_codec END,
            dynamic_range = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9
                                 THEN media_files.dynamic_range END,
            audio_codec = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.audio_codec END,
            media_info = CASE WHEN media_files.link_key IS excluded.link_key AND NOT ?9 THEN media_files.media_info END,
            fingerprint = CASE WHEN media_files.link_size = excluded.link_size AND media_files.mtime = excluded.mtime
                               THEN media_files.fingerprint END",
    )
    .bind(item_id)
    .bind(library_id)
    .bind(path_str(&file.path))
    .bind(file.size)
    .bind(link_key)
    .bind(file.mtime)
    .bind(serde_json::to_string(subs)?)
    .bind(now)
    .bind(force)
    .execute(conn)
    .await?;
    Ok(())
}

/// Of the known files `missing` from the library, those that stay for the
/// drive they are on, one of `drives` and `away`, and those that went. A copy of a title
/// that has another file goes, wherever it was: apps would play it first
/// when it is the better one. `playable` are the known files still there.
fn kept_for_drives<'a>(
    missing: &[&'a KnownFile],
    drives: &HashMap<PathBuf, super::walk::Drive>,
    away: &[PathBuf],
    playable: impl Iterator<Item = &'a KnownFile>,
) -> (Vec<&'a KnownFile>, Vec<&'a KnownFile>) {
    if away.is_empty() {
        return (Vec::new(), missing.to_vec());
    }
    let playable: HashSet<i64> = playable.map(|file| file.item_id).collect();
    let away: HashSet<&Path> = away.iter().map(PathBuf::as_path).collect();
    let on_one_away = |file: &KnownFile| {
        super::drives::drive_of(drives, Path::new(&file.path)).is_some_and(|drive| away.contains(drive))
    };
    missing.iter().partition(|file| !playable.contains(&file.item_id) && on_one_away(file))
}

/// Whether a scan of part of a library saw one end only of a file renamed
/// or moved, the other being in the rest of the library:
///
/// - a `vanished` file that isn't among those `moved` within the part, was
///   the last of its title (no file of it stays, in the part or `outside`
///   it), and has no `new` file beside it where it was (a copy replaced is
///   no title gone);
/// - a `new` file the size of a known file `outside` the part that is no
///   longer there. A few files of that size at most are looked for: files
///   alike can't tell which went where.
async fn half_a_move(
    existing: &[KnownFile],
    outside: &[KnownFile],
    vanished: &[&KnownFile],
    new: &[&FoundFile],
    moved: &HashMap<String, i64>,
) -> anyhow::Result<bool> {
    const ALIKE: usize = 8;
    let placed: HashSet<i64> = moved.values().copied().collect();
    let gone: HashSet<i64> = vanished.iter().map(|file| file.id).collect();
    let stays: HashSet<i64> =
        existing.iter().filter(|file| !gone.contains(&file.id)).chain(outside).map(|file| file.item_id).collect();
    let coming: HashSet<&Path> = new.iter().filter_map(|file| file.path.parent()).collect();
    let last_of_its_title = |file: &&KnownFile| {
        !placed.contains(&file.id)
            && !stays.contains(&file.item_id)
            && !Path::new(&file.path).parent().is_some_and(|dir| coming.contains(dir))
    };
    if vanished.iter().any(last_of_its_title) {
        return Ok(true);
    }
    let sizes: HashSet<i64> = new
        .iter()
        .filter(|file| file.size > 0 && !moved.contains_key(path_str(&file.path).as_str()))
        .map(|file| file.size)
        .collect();
    let alike: Vec<PathBuf> =
        outside.iter().filter(|file| sizes.contains(&file.size)).take(ALIKE).map(|file| (&file.path).into()).collect();
    if alike.is_empty() {
        return Ok(false);
    }
    crate::util::blocking(move || {
        let gone = |path: &PathBuf| {
            std::fs::symlink_metadata(path).is_err_and(|err| err.kind() == std::io::ErrorKind::NotFound)
        };
        Ok(alike.iter().any(gone))
    })
    .await
}

/// Renamed and moved files: the new files whose size and fingerprint are a
/// vanished file's, by their paths, with that file's id. Only the new files
/// of a vanished file's size are read (their ends, for the fingerprint), so
/// a scan where no file went reads none; a vanished file not fingerprinted
/// yet is matched by none.
async fn moved_files(db: &Db, vanished: &[&KnownFile], new: &[&FoundFile]) -> anyhow::Result<HashMap<String, i64>> {
    let sizes: HashSet<i64> = vanished.iter().map(|f| f.size).filter(|&size| size > 0).collect();
    let new: Vec<(PathBuf, i64)> =
        new.iter().filter(|f| sizes.contains(&f.size)).map(|f| (f.path.clone(), f.size)).collect();
    if new.is_empty() {
        return Ok(HashMap::new());
    }
    let new_sizes: HashSet<i64> = new.iter().map(|(_, size)| *size).collect();
    let ids: Vec<i64> = vanished.iter().filter(|f| new_sizes.contains(&f.size)).map(|f| f.id).collect();
    let fingerprints: Vec<(i64, String)> = sqlx::query_as(
        "SELECT id, fingerprint FROM media_files
         WHERE id IN (SELECT value FROM json_each(?)) AND length(fingerprint) = 16 ORDER BY id",
    )
    .bind(serde_json::to_string(&ids)?)
    .fetch_all(&db.read)
    .await?;
    if fingerprints.is_empty() {
        return Ok(HashMap::new());
    }
    let size_of: HashMap<i64, i64> = vanished.iter().map(|f| (f.id, f.size)).collect();
    let mut gone: HashMap<(i64, String), Vec<i64>> = HashMap::new();
    for (id, fingerprint) in fingerprints {
        gone.entry((size_of[&id], fingerprint)).or_default().push(id);
    }
    // Read a few at a time, as files are probed: a library whose folder was
    // mounted elsewhere has every file to read.
    let mut found: HashMap<(i64, String), Vec<PathBuf>> = HashMap::new();
    let mut reads = futures::stream::iter(new.into_iter().map(|(path, size)| async move {
        let read = path.clone();
        let fingerprint = crate::util::blocking(move || Ok(crate::store::fingerprint(&read)?)).await.ok();
        (path, size, fingerprint)
    }))
    .buffer_unordered(PROBE_CONCURRENCY);
    while let Some((path, size, fingerprint)) = reads.next().await {
        if let Some(fingerprint) = fingerprint {
            found.entry((size, fingerprint)).or_default().push(path);
        }
    }
    // Copies alike (files of silence, placeholders) can't tell which went
    // where: only a file that is the one of its kind both before and after
    // counts.
    let mut moved = HashMap::new();
    for (key, paths) in found {
        if let ([path], Some([id])) = (paths.as_slice(), gone.get(&key).map(Vec::as_slice)) {
            moved.insert(path_str(path), *id);
        }
    }
    Ok(moved)
}

/// What probing found in the media file `id`, when it was probed.
async fn probe_found(db: &Db, id: i64) -> Option<Box<MediaInfo>> {
    let info: Option<String> =
        sqlx::query_scalar("SELECT media_info FROM media_files WHERE id = ? AND probed = 1 AND media_info IS NOT NULL")
            .bind(id)
            .fetch_optional(&db.read)
            .await
            .ok()
            .flatten();
    serde_json::from_str(&info?).ok()
}

/// Keeps the labels of a mixed library's files on the titles they make now.
/// Another type for a folder can turn one title into several, or a show into
/// movies, and profiles are kept from titles by labels: each file's new title
/// has those its old one had, its season's and show's among them.
///
/// A show or season takes a label when all its episodes have it, so that a
/// profile that never sees the label doesn't see the show's name, and one
/// that always sees it is shown no other episode. Runs before [`relink`],
/// while the old titles are there.
async fn labels_follow(conn: &mut SqliteConnection, library_id: i64) -> sqlx::Result<()> {
    const CAME: &str = "came(item_id, label) AS (
             SELECT f.item_id, l.label FROM media_files f JOIN items w ON w.id = f.moved_from
             JOIN item_labels l ON l.item_id IN (w.id, w.parent_id, w.grandparent_id)
             WHERE f.library_id = ? AND f.moved_from IS NOT NULL AND f.moved_from != f.item_id)";
    // The show, then the season for what the show doesn't take.
    for above in ["grandparent_id", "parent_id"] {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "WITH {CAME}, labeled(id, label) AS (
                 SELECT item_id, label FROM came
                 UNION SELECT e.id, l.label FROM items e JOIN item_labels l ON l.item_id IN (e.id, e.parent_id)
                 WHERE e.{above} IN (SELECT n.{above} FROM came JOIN items n ON n.id = came.item_id))
             INSERT OR IGNORE INTO item_labels (item_id, label)
             SELECT e.{above}, l.label FROM labeled l JOIN items e ON e.id = l.id
             WHERE e.kind = 'episode' AND EXISTS (SELECT 1 FROM media_files f WHERE f.item_id = e.id)
               AND l.label COLLATE NOCASE IN (SELECT label FROM came)
               AND NOT EXISTS (SELECT 1 FROM item_labels has
                               WHERE has.item_id = e.grandparent_id AND has.label = l.label)
             GROUP BY e.{above}, l.label COLLATE NOCASE
             HAVING COUNT(DISTINCT e.id) = (
                 SELECT COUNT(*) FROM items o WHERE o.{above} = e.{above} AND o.kind = 'episode'
                   AND EXISTS (SELECT 1 FROM media_files f WHERE f.item_id = o.id))"
        )))
        .bind(library_id)
        .execute(&mut *conn)
        .await?;
    }
    sqlx::query(sqlx::AssertSqlSafe(format!(
        "WITH {CAME}
         INSERT OR IGNORE INTO item_labels (item_id, label)
         SELECT n.id, came.label FROM came JOIN items n ON n.id = came.item_id
         WHERE n.kind IN ('movie', 'episode')
           AND NOT EXISTS (SELECT 1 FROM item_labels has
                           WHERE has.item_id IN (n.parent_id, n.grandparent_id) AND has.label = came.label)"
    )))
    .bind(library_id)
    .execute(&mut *conn)
    .await?;
    Ok(())
}

/// Gives the titles renamed and moved files make now what people did with
/// those they made before, which have no file left ([`super::merge::carry`]):
/// a movie renamed, an episode moved to another show's folder. A batch at a
/// time: returns the containers (seasons, shows, albums, artists, books) the
/// titles of the batch were in, each with the one its title went to, or
/// `None` once none is left.
async fn relink(conn: &mut SqliteConnection, library_id: i64) -> anyhow::Result<Option<Vec<(i64, i64)>>> {
    let moved: Vec<(i64, i64, i64)> = sqlx::query_as(
        "SELECT id, moved_from, item_id FROM media_files WHERE library_id = ? AND moved_from IS NOT NULL
         ORDER BY id LIMIT ?",
    )
    .bind(library_id)
    .bind(CHANGE_BATCH as i64)
    .fetch_all(&mut *conn)
    .await?;
    if moved.is_empty() {
        return Ok(None);
    }
    let mut containers = Vec::new();
    for &(_, from, into) in moved.iter().filter(|(_, from, into)| from != into) {
        let found: Option<(String, Option<i64>, Option<i64>)> = sqlx::query_as(
            "SELECT kind, parent_id, grandparent_id FROM items
             WHERE id = ? AND NOT EXISTS (SELECT 1 FROM media_files f WHERE f.item_id = items.id)",
        )
        .bind(from)
        .fetch_optional(&mut *conn)
        .await?;
        let Some((kind, parent, grandparent)) = found else { continue };
        // A film that became bonus material, say, is another thing.
        let found: Option<(Option<i64>, Option<i64>)> = sqlx::query_as(
            "SELECT parent_id, grandparent_id FROM items WHERE id = ?1
                AND (kind = ?2 OR (kind IN ('movie', 'episode') AND ?2 IN ('movie', 'episode')))",
        )
        .bind(into)
        .bind(&kind)
        .fetch_optional(&mut *conn)
        .await?;
        let Some((into_parent, into_grandparent)) = found else { continue };
        // A former one-episode show can give its favorites to the movie
        // once its last episode has gone. Shared containers stay intact.
        if kind == "episode" && into_grandparent.is_none() {
            containers.extend([parent, grandparent].into_iter().flatten().map(|id| (id, into)));
        }
        if kind == "movie"
            && let Some(show) = into_grandparent
        {
            movie_to_show(conn, show, from).await?;
        }
        super::merge::carry(conn, into, from).await?;
        // The season and show an episode went to, a show it was told apart
        // into say, were in the library since it came.
        if kind == "episode" {
            sqlx::query(
                "UPDATE items SET added_at = (SELECT added_at FROM items WHERE id = ?1)
                 WHERE id IN (?2, ?3) AND added_at > (SELECT added_at FROM items WHERE id = ?1)",
            )
            .bind(into)
            .bind(into_parent)
            .bind(into_grandparent)
            .execute(&mut *conn)
            .await?;
        }
        if matches!(kind.as_str(), "episode" | "track" | "part") {
            for pair in [(parent, into_parent), (grandparent, into_grandparent)] {
                if let (Some(was), Some(is)) = pair
                    && was != is
                {
                    containers.push((was, is));
                }
            }
        }
    }
    let files: Vec<i64> = moved.iter().map(|(file, ..)| *file).collect();
    sqlx::query("UPDATE media_files SET moved_from = NULL WHERE id IN (SELECT value FROM json_each(?))")
        .bind(serde_json::to_string(&files)?)
        .execute(&mut *conn)
        .await?;
    Ok(Some(containers))
}

/// Gives `show` what people did with `movie`, now an episode of it, that an
/// episode can't hold: its place on My List and in collections. The rest
/// goes to the episode ([`super::merge::carry`]), but for a match made by
/// hand (Fix Match), which is a film's.
async fn movie_to_show(conn: &mut SqliteConnection, show: i64, movie: i64) -> sqlx::Result<()> {
    let statements = [
        "INSERT OR IGNORE INTO watchlist (user_id, item_id, added_at)
         SELECT user_id, ?1, added_at FROM watchlist WHERE item_id = ?2",
        "DELETE FROM watchlist WHERE item_id = ?2",
        // TMDB's collections are of films alone.
        "INSERT OR IGNORE INTO collection_items (collection_id, item_id, position)
         SELECT ci.collection_id, ?1, ci.position FROM collection_items ci JOIN collections c ON c.id = ci.collection_id
         WHERE ci.item_id = ?2 AND c.tmdb_id IS NULL",
        "DELETE FROM collection_items WHERE item_id = ?2",
        "DELETE FROM item_overrides WHERE item_id = ?2 AND field = ?3",
    ];
    for sql in statements {
        sqlx::query(sql).bind(show).bind(movie).bind(crate::overrides::MATCH).execute(&mut *conn).await?;
    }
    Ok(())
}

/// Whether titles of a library are without files, as no scan leaves them:
/// another library on the same folder took them, before each had its own. A
/// scan of all of it finds them again; one of a part would remove the titles
/// ([`cleanup_orphans`]).
async fn lost_files(db: &Db, library_id: i64) -> sqlx::Result<bool> {
    sqlx::query_scalar(sqlx::AssertSqlSafe(format!("SELECT EXISTS ({ORPHANS})")))
        .bind(library_id)
        .fetch_one(&db.read)
        .await
}

/// The titles of a library without files.
const ORPHANS: &str =
    "SELECT id FROM items WHERE library_id = ? AND kind IN ('movie', 'episode', 'track', 'part', 'extra')
     AND NOT EXISTS (SELECT 1 FROM media_files f WHERE f.item_id = items.id)";

/// Removes the items left without files: titles, then the containers left
/// empty. What people watched of the movies and episodes that go is kept a
/// while ([`super::gone`]). A container whose titles were all renamed or
/// moved into one other container (`containers`, from [`relink`]) gives
/// that one what people did with it before it goes: a show's folder renamed
/// keeps the show on My List.
async fn cleanup_orphans(
    conn: &mut SqliteConnection,
    library_id: i64,
    containers: &[(i64, i64)],
) -> anyhow::Result<()> {
    let orphans: Vec<i64> = sqlx::query_scalar(ORPHANS).bind(library_id).fetch_all(&mut *conn).await?;
    if !orphans.is_empty() {
        let orphans = serde_json::to_string(&orphans)?;
        super::gone::keep(conn, &orphans, now()).await?;
        sqlx::query("DELETE FROM items WHERE id IN (SELECT value FROM json_each(?))")
            .bind(&orphans)
            .execute(&mut *conn)
            .await?;
    }
    // Each container with the one its titles went to, unless they went to
    // several.
    let mut went: BTreeMap<i64, Option<i64>> = BTreeMap::new();
    for &(from, into) in containers {
        went.entry(from).and_modify(|to| *to = to.filter(|t| *t == into)).or_insert(Some(into));
    }
    for kinds in ["('season', 'album', 'audiobook')", "('show', 'artist')"] {
        for (&from, &into) in &went {
            let Some(into) = into else { continue };
            let left: bool = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
                "SELECT EXISTS (SELECT 1 FROM items WHERE id = ? AND kind IN {kinds}
                     AND NOT EXISTS (SELECT 1 FROM items c WHERE c.parent_id = items.id AND c.kind != 'extra'))
                    AND EXISTS (SELECT 1 FROM items WHERE id = ?)"
            )))
            .bind(from)
            .bind(into)
            .fetch_one(&mut *conn)
            .await?;
            if left {
                // A show's match (Fix Match) says nothing of a movie.
                sqlx::query(
                    "DELETE FROM item_overrides WHERE item_id = ? AND field = ?
                     AND EXISTS (SELECT 1 FROM items WHERE id = ? AND kind = 'movie')",
                )
                .bind(from)
                .bind(crate::overrides::MATCH)
                .bind(into)
                .execute(&mut *conn)
                .await?;
                super::merge::carry(conn, into, from).await?;
            }
        }
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM items WHERE library_id = ? AND kind IN {kinds}
             AND NOT EXISTS (SELECT 1 FROM items c WHERE c.parent_id = items.id AND c.kind != 'extra')"
        )))
        .bind(library_id)
        .execute(&mut *conn)
        .await?;
    }
    Ok(())
}

async fn update_counts(conn: &mut SqliteConnection, library_id: i64) -> sqlx::Result<()> {
    // `+kind`: children are counted through the parent indexes. Before the
    // first `PRAGMA optimize` SQLite would otherwise go through every episode
    // of the library for each show (seconds of holding the writer).
    // Only counts that changed are written: every write to an item makes
    // apps fetch the library's listings again (see `listing_versions`).
    let statements = [
        "UPDATE items SET leaf_count = c.leaves, child_count = c.children
         FROM (SELECT p.id,
                 (SELECT COUNT(*) FROM items e WHERE e.grandparent_id = p.id AND +e.kind = 'episode') AS leaves,
                 (SELECT COUNT(*) FROM items s WHERE s.parent_id = p.id AND +s.kind = 'season') AS children
               FROM items p WHERE p.library_id = ? AND p.kind = 'show') AS c
         WHERE items.id = c.id AND (items.leaf_count IS NOT c.leaves OR items.child_count IS NOT c.children)",
        "UPDATE items SET leaf_count = c.leaves
         FROM (SELECT p.id, (SELECT COUNT(*) FROM items e WHERE e.parent_id = p.id) AS leaves
               FROM items p WHERE p.library_id = ? AND p.kind = 'season') AS c
         WHERE items.id = c.id AND items.leaf_count IS NOT c.leaves",
        "UPDATE items SET leaf_count = c.leaves, child_count = c.children
         FROM (SELECT p.id,
                 (SELECT COUNT(*) FROM items t WHERE t.grandparent_id = p.id AND +t.kind = 'track') AS leaves,
                 (SELECT COUNT(*) FROM items a WHERE a.parent_id = p.id) AS children
               FROM items p WHERE p.library_id = ? AND p.kind = 'artist') AS c
         WHERE items.id = c.id AND (items.leaf_count IS NOT c.leaves OR items.child_count IS NOT c.children)",
        "UPDATE items SET leaf_count = c.leaves, duration_ms = c.duration
         FROM (SELECT p.id,
                 (SELECT COUNT(*) FROM items t WHERE t.parent_id = p.id) AS leaves,
                 (SELECT SUM(t.duration_ms) FROM items t WHERE t.parent_id = p.id) AS duration
               FROM items p WHERE p.library_id = ? AND p.kind IN ('album', 'audiobook')) AS c
         WHERE items.id = c.id AND (items.leaf_count IS NOT c.leaves OR items.duration_ms IS NOT c.duration)",
    ];
    for sql in statements {
        sqlx::query(sql).bind(library_id).execute(&mut *conn).await?;
    }
    Ok(())
}

/// The sidecar subtitles of a file whose video did not change.
struct SubtitleChange {
    file_id: i64,
    /// What the database has, and what it gets.
    before: String,
    subs: String,
}

/// Subtitles appear, change and go without their video changing: what the
/// index finds for `files` (id, path, stored `external_subs`) where it is
/// not what the database has.
fn subtitle_changes(files: Vec<(i64, PathBuf, String)>, sidecars: &Sidecars) -> Vec<SubtitleChange> {
    files
        .into_iter()
        .filter_map(|(file_id, path, before)| {
            let subs = serde_json::to_string(&sidecars.subtitles(&path)).ok()?;
            (subs != before).then_some(SubtitleChange { file_id, before, subs })
        })
        .collect()
}

/// Items and the files their local artwork is looked for next to, of
/// library `?1` (of those in the JSON array `?2` only, unless it's null).
/// An audiobook's file is its first part's.
const ARTWORK_ROWS: &str = concat!(
    "SELECT i.id, i.kind, i.path, i.idx, i.poster, i.backdrop, i.thumb, p.path AS parent_path,
        CASE WHEN i.kind = 'audiobook'
             THEN (SELECT f.path FROM media_files f JOIN items c ON c.id = f.item_id
                   WHERE c.parent_id = i.id ORDER BY ",
    super::part_order!(),
    " LIMIT 1)
             ELSE (SELECT f.path FROM media_files f WHERE f.item_id = i.id ORDER BY f.id LIMIT 1) END AS file_path
     FROM items i LEFT JOIN items p ON p.id = i.parent_id
     WHERE i.library_id = ?1 AND i.kind IN ('movie', 'show', 'season', 'episode', 'artist', 'album', 'audiobook')
       AND (?2 IS NULL OR i.id IN (SELECT value FROM json_each(?2)))"
);

#[derive(sqlx::FromRow)]
struct ArtworkRow {
    id: i64,
    kind: String,
    path: Option<String>,
    idx: Option<i64>,
    poster: Option<String>,
    backdrop: Option<String>,
    thumb: Option<String>,
    parent_path: Option<String>,
    file_path: Option<String>,
}

/// A picture of an item that changes: what the database has, what it gets.
type Swap = Option<(Option<String>, Option<String>)>;

/// New local artwork of an item.
struct ArtworkChange {
    id: i64,
    poster: Swap,
    backdrop: Swap,
    thumb: Swap,
}

impl ArtworkChange {
    async fn save(&self, conn: &mut SqliteConnection, now: i64) -> sqlx::Result<()> {
        let mut query = sqlx::query(
            "UPDATE items SET
                poster = CASE WHEN ? AND poster IS ? THEN ? ELSE poster END,
                backdrop = CASE WHEN ? AND backdrop IS ? THEN ? ELSE backdrop END,
                thumb = CASE WHEN ? AND thumb IS ? THEN ? ELSE thumb END,
                updated_at = ?
             WHERE id = ?",
        );
        // Each picture only changes if it is still what the scan saw: an edit
        // or a metadata refresh meanwhile wins.
        for swap in [&self.poster, &self.backdrop, &self.thumb] {
            let (before, after) = swap.clone().unwrap_or_default();
            query = query.bind(swap.is_some()).bind(before).bind(after);
        }
        query.bind(now).bind(self.id).execute(conn).await?;
        Ok(())
    }
}

/// Local artwork (poster.jpg, fanart.jpg, season01-poster.jpg, …) that is
/// not what the items have. Local files win over downloaded artwork;
/// vanished local files are cleared. Only of items whose folders were all
/// walked (`covers`): the others' artwork isn't in `sidecars`.
fn artwork_changes(rows: Vec<ArtworkRow>, sidecars: &Sidecars, covers: &dyn Fn(&Path) -> bool) -> Vec<ArtworkChange> {
    let lookup = |dir: &str, bases: &[String]| -> Option<String> {
        sidecars.image(Path::new(dir), bases).map(|path| path_str(&path))
    };
    let strings = |names: &[&str]| names.iter().map(|s| (*s).to_owned()).collect::<Vec<_>>();
    // Books side by side in a folder (an author's `.m4b` files of one
    // series) share it: its pictures are none of theirs. Counted here, from
    // the rows at hand, rather than per book in the query, as items have no
    // index on their folders.
    let mut book_dirs: HashMap<String, usize> = HashMap::new();
    for row in rows.iter().filter(|r| r.kind == "audiobook") {
        if let Some(path) = &row.path {
            *book_dirs.entry(path.clone()).or_default() += 1;
        }
    }
    let mut changes = Vec::new();
    for row in rows {
        // The folders its pictures are looked for in: its file's, its own
        // and, for a season, its show's.
        let file_dir = row.file_path.as_deref().and_then(|p| Path::new(p).parent()).map(path_str);
        let show_dir = row.parent_path.as_deref().filter(|_| row.kind == "season");
        if ![file_dir.as_deref(), row.path.as_deref(), show_dir].into_iter().flatten().all(|dir| covers(Path::new(dir)))
        {
            continue;
        }
        let file_stem_bases = |suffixes: &[&str]| -> Vec<String> {
            let stem = row
                .file_path
                .as_deref()
                .and_then(|p| Path::new(p).file_stem())
                .map(|s| s.to_string_lossy().into_owned())
                .unwrap_or_default();
            suffixes.iter().map(|s| format!("{stem}{s}")).collect()
        };
        let (poster, backdrop, thumb) = match row.kind.as_str() {
            "movie" => {
                let dir = file_dir.clone().unwrap_or_default();
                let poster = lookup(&dir, &file_stem_bases(&["-poster", "-cover", ""])).or_else(|| {
                    row.path
                        .as_deref()
                        .and_then(|p| lookup(p, &strings(&["poster", "folder", "cover", "movie", "default"])))
                });
                let backdrop = lookup(&dir, &file_stem_bases(&["-fanart", "-backdrop"])).or_else(|| {
                    row.path.as_deref().and_then(|p| lookup(p, &strings(&["fanart", "backdrop", "background", "art"])))
                });
                (poster, backdrop, None)
            }
            "show" | "artist" => {
                let path = row.path.as_deref().unwrap_or_default();
                let names: &[&str] = if row.kind == "show" {
                    &["poster", "folder", "show", "cover"]
                } else {
                    &["artist", "folder", "poster", "cover"]
                };
                (
                    lookup(path, &strings(names)),
                    lookup(path, &strings(&["fanart", "backdrop", "background", "art"])),
                    None,
                )
            }
            "season" => {
                let n = row.idx.unwrap_or(1);
                let in_show = row.parent_path.as_deref().and_then(|show| {
                    let names = if n == 0 {
                        vec!["season-specials-poster".to_owned(), "season00-poster".to_owned()]
                    } else {
                        vec![format!("season{n:02}-poster"), format!("season{n}-poster")]
                    };
                    lookup(show, &names)
                });
                let in_dir = row.path.as_deref().and_then(|p| lookup(p, &strings(&["poster", "folder", "cover"])));
                (in_dir.or(in_show), None, None)
            }
            "album" => {
                let path = row.path.as_deref().unwrap_or_default();
                (lookup(path, &strings(&["cover", "folder", "front", "album", "poster"])), None, None)
            }
            "audiobook" => {
                // `Book.m4b` beside `Book.jpg`, else the cover of the book's
                // own folder; embedded art comes on request (see `catalog`).
                let named =
                    file_dir.as_deref().and_then(|dir| lookup(dir, &file_stem_bases(&["", "-cover", "-poster"])));
                let own_folder = row.path.as_deref().filter(|path| book_dirs.get(*path) == Some(&1));
                let poster = named.or_else(|| {
                    own_folder.and_then(|path| lookup(path, &strings(&["cover", "folder", "front", "poster"])))
                });
                (poster, None, None)
            }
            "episode" => {
                let dir = file_dir.clone().unwrap_or_default();
                (None, None, lookup(&dir, &file_stem_bases(&["-thumb", ""])))
            }
            _ => (None, None, None),
        };

        // An audiobook's local pictures are only the ones found for it: one
        // its folder gave it before the folder was found to be another
        // book's too, or its author's, goes.
        let only_found = row.kind == "audiobook";
        let decide = |current: &Option<String>, local: Option<String>| -> Swap {
            let after = match (current, local) {
                (Some(cur), Some(new)) if *cur == new => return None,
                (_, Some(new)) => Some(new),
                // Clear local artwork that vanished, or became a link to
                // something else (downloaded art lives in the blob store).
                (Some(cur), None)
                    if !crate::store::is_blob(cur)
                        && (only_found
                            || !(Path::new(cur).exists() && super::walk::leads_to_its_kind(Path::new(cur)))) =>
                {
                    None
                }
                _ => return None,
            };
            Some((current.clone(), after))
        };
        let change = ArtworkChange {
            id: row.id,
            poster: decide(&row.poster, poster),
            backdrop: decide(&row.backdrop, backdrop),
            thumb: decide(&row.thumb, thumb),
        };
        if change.poster.is_some() || change.backdrop.is_some() || change.thumb.is_some() {
            changes.push(change);
        }
    }
    changes
}

/// Movies, shows, seasons and episodes of library `?1` (of those in the
/// JSON array `?2` only, unless it's null), with the NFO file each had at
/// the last scan.
const NFO_ROWS: &str = "SELECT i.id, i.kind, i.path, i.idx, i.parent_id, i.grandparent_id, s.idx AS season, i.title,
        i.tmdb_id, i.imdb_id, i.tvdb_id, i.tvmaze_id, i.metadata_locked,
        EXISTS (SELECT 1 FROM item_overrides o WHERE o.item_id = i.id AND o.field = 'match') AS rematched,
        n.path AS nfo_path, n.size AS nfo_size, n.mtime AS nfo_mtime, n.ids AS nfo_ids, n.fields AS nfo_fields,
        n.locked AS nfo_locked
     FROM items i LEFT JOIN items s ON s.id = i.parent_id AND i.kind = 'episode'
     LEFT JOIN item_nfo n ON n.item_id = i.id
     WHERE i.library_id = ?1 AND i.kind IN ('movie', 'show', 'season', 'episode')
       AND (?2 IS NULL OR i.id IN (SELECT value FROM json_each(?2)))";

/// The files of library `?1`'s movies and episodes (of those in the JSON
/// array `?2` only, unless it's null), which NFO files are found next to.
const NFO_FILES: &str = "SELECT f.item_id, f.path FROM media_files f JOIN items i ON i.id = f.item_id
     WHERE f.library_id = ?1 AND i.kind IN ('movie', 'episode')
       AND (?2 IS NULL OR f.item_id IN (SELECT value FROM json_each(?2)))
     ORDER BY f.id";

#[derive(sqlx::FromRow)]
struct NfoRow {
    id: i64,
    kind: String,
    path: Option<String>,
    idx: Option<i64>,
    parent_id: Option<i64>,
    grandparent_id: Option<i64>,
    /// An episode's season number.
    season: Option<i64>,
    title: String,
    #[sqlx(flatten)]
    ids: ItemIds,
    metadata_locked: bool,
    /// Matched with Fix Match, which an NFO file's ids don't undo.
    rematched: bool,
    nfo_path: Option<String>,
    nfo_size: Option<i64>,
    nfo_mtime: Option<i64>,
    nfo_ids: Option<String>,
    nfo_fields: Option<String>,
    nfo_locked: Option<bool>,
}

impl NfoRow {
    /// The NFO file as the last scan read it.
    fn stored(&self) -> Option<ItemNfo> {
        Some(ItemNfo {
            path: self.nfo_path.clone()?,
            size: self.nfo_size?,
            mtime: self.nfo_mtime?,
            ids: self.nfo_ids.as_deref().and_then(|ids| serde_json::from_str(ids).ok()).unwrap_or_default(),
            fields: self.nfo_fields.as_deref().and_then(|f| serde_json::from_str(f).ok()).unwrap_or_default(),
            locked: self.nfo_locked.unwrap_or_default(),
        })
    }

    /// The item whose refresh fetches this one: a season's or an episode's
    /// show.
    fn refreshed_with(&self) -> Option<i64> {
        match self.kind.as_str() {
            "season" => self.parent_id,
            "episode" => self.grandparent_id,
            _ => Some(self.id),
        }
    }
}

/// An item's ids at the metadata sources.
#[derive(Debug, Clone, Default, PartialEq, sqlx::FromRow)]
pub(crate) struct ItemIds {
    pub tmdb_id: Option<i64>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<i64>,
    pub tvmaze_id: Option<i64>,
}

/// Whether an NFO file describes the title its item is matched to, so that
/// its fields and lockdata are the item's: always, but for a movie or a
/// show matched with Fix Match to a title none of the file's ids name.
/// `overrides::RATING_LOCKED` says the same in SQL.
pub(crate) fn nfo_describes(kind: &str, item: &ItemIds, nfo: &NfoIds) -> bool {
    let named = ItemIds::of_nfo(kind, nfo);
    !matches!(kind, "movie" | "show") || named == ItemIds::default() || item.shares_with(&named)
}

/// Which ids an item of `kind` takes from its NFO file (TMDB, IMDb,
/// TheTVDB, TVmaze): a movie's TMDB and IMDb ids, a show's from every
/// source, an episode's own, none of a season.
fn nfo_ids_taken(kind: &str) -> [bool; 4] {
    match kind {
        "movie" => [true, true, false, false],
        "show" => [true, true, true, true],
        "episode" => [true, true, true, false],
        _ => [false; 4],
    }
}

impl ItemIds {
    /// The ids an item of `kind` takes from its NFO file.
    pub(super) fn of_nfo(kind: &str, nfo: &NfoIds) -> Self {
        let [tmdb, imdb, tvdb, tvmaze] = nfo_ids_taken(kind);
        Self {
            tmdb_id: nfo.tmdb.filter(|_| tmdb),
            imdb_id: nfo.imdb.clone().filter(|_| imdb),
            tvdb_id: nfo.tvdb.filter(|_| tvdb),
            tvmaze_id: nfo.tvmaze.filter(|_| tvmaze),
        }
    }

    /// Whether the two have an id in common: they name the same title.
    pub(super) fn shares_with(&self, other: &Self) -> bool {
        fn same<T: PartialEq>(a: &Option<T>, b: &Option<T>) -> bool {
            matches!((a, b), (Some(a), Some(b)) if a == b)
        }
        same(&self.tmdb_id, &other.tmdb_id)
            || same(&self.imdb_id, &other.imdb_id)
            || same(&self.tvdb_id, &other.tvdb_id)
            || same(&self.tvmaze_id, &other.tvmaze_id)
    }

    /// Whether the two have different ids of the same kind: they name
    /// different titles.
    pub(super) fn conflicts_with(&self, other: &Self) -> bool {
        fn differs<T: PartialEq>(a: &Option<T>, b: &Option<T>) -> bool {
            matches!((a, b), (Some(a), Some(b)) if a != b)
        }
        differs(&self.tmdb_id, &other.tmdb_id)
            || differs(&self.imdb_id, &other.imdb_id)
            || differs(&self.tvdb_id, &other.tvdb_id)
            || differs(&self.tvmaze_id, &other.tvmaze_id)
    }

    /// What an item of `kind` holding these ids holds once it takes the ids
    /// of its NFO file, if that changes anything. A movie's or a show's ids
    /// decide its match: unless one of them is the NFO file's, they came
    /// from the names or a search, maybe for another title, and give way to
    /// the NFO file's, from which the source finds the rest. An episode's
    /// ids decide nothing: those it lacks are added, and only one it holds
    /// differently means another title, whose other ids go too.
    fn with_nfo(&self, kind: &str, nfo: &NfoIds) -> Option<Self> {
        let wanted = Self::of_nfo(kind, nfo);
        if wanted == Self::default() {
            return None;
        }
        let keep = match kind {
            "movie" | "show" => self.shares_with(&wanted),
            _ => !self.conflicts_with(&wanted),
        };
        let [tmdb, imdb, tvdb, tvmaze] = nfo_ids_taken(kind);
        fn pick<T>(keep: bool, taken: bool, want: Option<T>, have: Option<T>) -> Option<T> {
            if keep || !taken { want.or(have) } else { want }
        }
        let next = Self {
            tmdb_id: pick(keep, tmdb, wanted.tmdb_id, self.tmdb_id),
            imdb_id: pick(keep, imdb, wanted.imdb_id, self.imdb_id.clone()),
            tvdb_id: pick(keep, tvdb, wanted.tvdb_id, self.tvdb_id),
            tvmaze_id: pick(keep, tvmaze, wanted.tvmaze_id, self.tvmaze_id),
        };
        (next != *self).then_some(next)
    }

    /// What an item of `kind` holding these ids holds once its NFO file no
    /// longer gives the ids `gone`, if that changes anything. A movie or a
    /// show still matched by them goes back to the ids in its names
    /// (`named`), and the source finds it as it would without the file.
    fn without_nfo(&self, kind: &str, gone: &NfoIds, named: impl FnOnce() -> Self) -> Option<Self> {
        if !matches!(kind, "movie" | "show") || !self.shares_with(&Self::of_nfo(kind, gone)) {
            return None;
        }
        let next = named();
        (next != *self).then_some(next)
    }
}

/// An item's NFO file, and what the scan read in it.
#[derive(Debug, Clone, PartialEq)]
struct ItemNfo {
    path: String,
    size: i64,
    mtime: i64,
    ids: NfoIds,
    fields: NfoFields,
    locked: bool,
}

impl ItemNfo {
    /// Whether it sets anything at all (an NFO file of the wrong kind, or
    /// release notes, doesn't).
    fn sets_anything(&self) -> bool {
        self.locked || self.ids != NfoIds::default() || self.fields != NfoFields::default()
    }
}

/// What the NFO pass of a scan needs besides the items.
struct NfoContext {
    /// Whether NFO files are read (the `read_nfo` setting).
    read: bool,
    roots: Vec<PathBuf>,
    /// A mixed library's folders whose types are detected, and the folders a
    /// `tvshow.nfo` makes a show's there.
    auto: HashSet<PathBuf>,
    shows: HashSet<PathBuf>,
    /// Folders the walk couldn't read: NFO files in them haven't gone.
    unavailable: Vec<PathBuf>,
    /// The size and modification time of the NFO files the walk listed.
    listed: HashMap<PathBuf, (i64, i64)>,
    /// The server's country, whose rating is taken of several countries'.
    region: String,
    /// Whether a folder was walked with its sidecar files: only items
    /// whose files' and own folders all were are looked at.
    covers: Covers,
}

/// An item whose NFO file appeared, changed or went.
struct NfoChange {
    item_id: i64,
    /// The item whose online metadata has to be fetched again: the item, or
    /// a season's or an episode's show.
    refresh: Option<i64>,
    /// As the database has it, and as it is now.
    before: Option<ItemNfo>,
    after: Option<ItemNfo>,
    /// The item's ids as seen, and what they become.
    ids: Option<(ItemIds, ItemIds)>,
    /// Columns that the NFO file set and no longer does: the value it set,
    /// and what the item gets back (its names', or nothing until the next
    /// refresh fills it).
    reverts: Vec<(&'static str, String, Option<String>)>,
    /// Columns that the NFO file sets to something else now: the value it
    /// set, and what takes its place as the default under an edit.
    changed: Vec<(&'static str, String, Option<String>)>,
    /// Jellyfin's lockdata, as the item has it and as the NFO file has it.
    locked: Option<(bool, bool)>,
}

impl NfoChange {
    async fn save(&self, conn: &mut SqliteConnection) -> sqlx::Result<()> {
        if let Some((seen, next)) = &self.ids {
            // Only if the item's ids are still as seen, and it wasn't matched
            // by hand meanwhile. Otherwise none of the change is kept: the
            // next scan finds the NFO file new or changed again and works it
            // out from the ids the item has then.
            let set = sqlx::query(
                "UPDATE items SET tmdb_id = ?, imdb_id = ?, tvdb_id = ?, tvmaze_id = ?
                 WHERE id = ? AND tmdb_id IS ? AND imdb_id IS ? AND tvdb_id IS ? AND tvmaze_id IS ?
                   AND NOT EXISTS (SELECT 1 FROM item_overrides o WHERE o.item_id = items.id AND o.field = ?)",
            )
            .bind(next.tmdb_id)
            .bind(&next.imdb_id)
            .bind(next.tvdb_id)
            .bind(next.tvmaze_id)
            .bind(self.item_id)
            .bind(seen.tmdb_id)
            .bind(&seen.imdb_id)
            .bind(seen.tvdb_id)
            .bind(seen.tvmaze_id)
            .bind(crate::overrides::MATCH)
            .execute(&mut *conn)
            .await?;
            if set.rows_affected() == 0 {
                return Ok(());
            }
            // Matched to another title from now on.
            if *seen != ItemIds::default() && !seen.shares_with(next) {
                crate::overrides::rematched(conn, self.item_id).await?;
            }
        }
        match (&self.before, &self.after) {
            (_, Some(nfo)) => {
                // Unless the item went meanwhile.
                sqlx::query(
                    "INSERT INTO item_nfo (item_id, path, size, mtime, ids, fields, locked)
                     SELECT ?, ?, ?, ?, ?, ?, ? WHERE EXISTS (SELECT 1 FROM items WHERE id = ?)
                     ON CONFLICT(item_id) DO UPDATE SET path = excluded.path, size = excluded.size,
                        mtime = excluded.mtime, ids = excluded.ids, fields = excluded.fields, locked = excluded.locked",
                )
                .bind(self.item_id)
                .bind(&nfo.path)
                .bind(nfo.size)
                .bind(nfo.mtime)
                .bind(serde_json::to_string(&nfo.ids).map_err(|e| sqlx::Error::Encode(e.into()))?)
                .bind(serde_json::to_string(&nfo.fields).map_err(|e| sqlx::Error::Encode(e.into()))?)
                .bind(nfo.locked)
                .bind(self.item_id)
                .execute(&mut *conn)
                .await?;
            }
            (Some(_), None) => {
                sqlx::query("DELETE FROM item_nfo WHERE item_id = ?").bind(self.item_id).execute(&mut *conn).await?;
            }
            (None, None) => {}
        }
        for (column, set, new) in &self.changed {
            crate::overrides::default_gone(conn, self.item_id, column, set, new.as_deref()).await?;
        }
        let now = now();
        for (column, set, back) in &self.reverts {
            // `column` comes from `overrides::nfo_values`, so formatting it
            // into SQL is safe. Only what still holds the NFO file's value
            // goes back: an edit or a refresh meanwhile wins.
            let age =
                if *column == "content_rating" { ", content_rating_country = NULL, rating_age = NULL" } else { "" };
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "UPDATE items SET {column} = ?{age}, updated_at = ? WHERE id = ? AND {column} IS ?"
            )))
            .bind(back)
            .bind(now)
            .bind(self.item_id)
            .bind(set)
            .execute(&mut *conn)
            .await?;
            crate::overrides::default_gone(conn, self.item_id, column, set, back.as_deref()).await?;
        }
        if let Some((seen, locked)) = self.locked {
            sqlx::query("UPDATE items SET metadata_locked = ? WHERE id = ? AND metadata_locked = ?")
                .bind(locked)
                .bind(self.item_id)
                .bind(seen)
                .execute(&mut *conn)
                .await?;
        }
        if let Some(id) = self.refresh {
            sqlx::query("UPDATE items SET metadata_at = NULL WHERE id = ?").bind(id).execute(&mut *conn).await?;
        }
        Ok(())
    }
}

/// The NFO files that appeared, changed or went for `rows` (the movies,
/// shows, seasons and episodes of a library, `files` their files). Only
/// those are read; they are found with `sidecars`, the walk's index.
fn nfo_changes(rows: Vec<NfoRow>, files: Vec<(i64, String)>, sidecars: &Sidecars, cx: &NfoContext) -> Vec<NfoChange> {
    let mut files_of: HashMap<i64, Vec<String>> = HashMap::new();
    for (item, path) in files {
        files_of.entry(item).or_default().push(path);
    }
    let movie_ids: HashSet<i64> = rows.iter().filter(|r| r.kind == "movie").map(|r| r.id).collect();
    // `movie.nfo` is the movie's only in a folder that holds no other.
    let mut movies_in: HashMap<PathBuf, HashSet<i64>> = HashMap::new();
    for (item, paths) in &files_of {
        if movie_ids.contains(item) {
            for path in paths {
                if let Some(dir) = Path::new(path).parent() {
                    movies_in.entry(dir.to_path_buf()).or_default().insert(*item);
                }
            }
        }
    }
    // An episode of each show.
    let mut episode_of: HashMap<i64, i64> = HashMap::new();
    for row in rows.iter().filter(|r| r.kind == "episode") {
        if let Some(show) = row.grandparent_id {
            episode_of.entry(show).or_insert(row.id);
        }
    }
    let unavailable = |path: &Path| cx.unavailable.iter().any(|p| path.starts_with(p));
    let no_files = Vec::new();

    let mut changes = Vec::new();
    for row in rows {
        let files = files_of.get(&row.id).unwrap_or(&no_files);
        // A movie's or an episode's file's folders, a show's or a season's own.
        let walked = match row.kind.as_str() {
            "movie" | "episode" => files.iter().all(|file| Path::new(file).parent().is_some_and(&*cx.covers)),
            _ => row.path.as_deref().is_none_or(|path| (cx.covers)(Path::new(path))),
        };
        if !walked {
            continue;
        }
        let before = row.stored();
        let found = if cx.read { find_nfo(&row, files, sidecars, &movies_in) } else { None };
        let found = found.and_then(|path| {
            let (size, mtime) = match cx.listed.get(&path) {
                Some(listed) => *listed,
                // The listing didn't say.
                None => {
                    let meta = std::fs::metadata(&path).ok()?;
                    (meta.len() as i64, meta.modified().map(crate::util::system_time_secs).unwrap_or(0))
                }
            };
            Some((path_str(&path), size, mtime))
        });
        let after = match (&found, &before) {
            (Some((path, size, mtime)), Some(seen))
                if *path == seen.path && *size == seen.size && *mtime == seen.mtime =>
            {
                continue;
            }
            (Some((path, size, mtime)), _) => {
                tracing::debug!("reading the NFO file {path} of item {}", row.id);
                // A file that can't be read (too big, a link elsewhere) is as
                // good as none.
                nfo::read(Path::new(path)).map(|entries| {
                    let entry = entry_for(&row, entries);
                    let (ids, mut fields, locked) = entry.map(|e| (e.ids, e.fields, e.locked)).unwrap_or_default();
                    if row.kind == "season" {
                        // A season's NFO file names it and says what it is about.
                        fields = NfoFields { title: fields.title, summary: fields.summary, ..Default::default() };
                    }
                    ItemNfo { path: path.clone(), size: *size, mtime: *mtime, ids, fields, locked }
                })
            }
            (None, _) => None,
        };
        match (&before, &after) {
            (None, None) => continue,
            // Not gone: its folder couldn't be read this time.
            (Some(seen), None) if cx.read && unavailable(Path::new(&seen.path)) => continue,
            _ => {}
        }

        // A show is named in its episodes' paths.
        let named_in = match row.kind.as_str() {
            "show" => episode_of.get(&row.id).and_then(|e| files_of.get(e)).unwrap_or(&no_files),
            _ => files,
        };
        let ids = match (&before, &after) {
            _ if row.rematched => None,
            (_, Some(nfo)) if ItemIds::of_nfo(&row.kind, &nfo.ids) != ItemIds::default() => {
                let same = before.as_ref().is_some_and(|b| b.ids == nfo.ids);
                if same { None } else { row.ids.with_nfo(&row.kind, &nfo.ids) }
            }
            // It gives no ids any more: those it gave make way for the
            // names', or a search.
            (Some(seen), _) => row.ids.without_nfo(&row.kind, &seen.ids, || {
                named(&row, named_in, cx).map(|names| names.ids).unwrap_or_default()
            }),
            (None, _) => None,
        }
        .map(|next| (row.ids.clone(), next));
        let reverts = match &before {
            Some(seen) => nfo_reverts(&row, &seen.fields, after.as_ref().map(|a| &a.fields), named_in, cx),
            None => Vec::new(),
        };
        let changed = match (&before, &after) {
            (Some(seen), Some(nfo)) => nfo_changed(&row.kind, &seen.fields, &nfo.fields, &cx.region),
            _ => Vec::new(),
        };
        // Lockdata goes with the title the file describes.
        let matched = ids.as_ref().map_or(&row.ids, |(_, next)| next);
        let locked = after.as_ref().is_some_and(|a| a.locked && nfo_describes(&row.kind, matched, &a.ids));
        let locked = (row.metadata_locked != locked).then_some((row.metadata_locked, locked));
        // Online metadata is fetched again when the match changed (an
        // episode's ids don't decide it), the NFO file went or stopped
        // setting fields, or it no longer locks the item.
        let refetch = (ids.is_some() && matches!(row.kind.as_str(), "movie" | "show"))
            || !reverts.is_empty()
            || locked == Some((true, false))
            || (after.is_none() && before.as_ref().is_some_and(ItemNfo::sets_anything));
        let refresh = if refetch { row.refreshed_with() } else { None };
        changes.push(NfoChange { item_id: row.id, refresh, before, after, ids, reverts, changed, locked });
    }
    changes
}

/// Where an item's NFO file is: `<video>.nfo` next to a movie's or an
/// episode's file, or `movie.nfo` in a folder that holds one movie;
/// `tvshow.nfo` in a show's folder, `season.nfo` in a season's.
fn find_nfo(
    row: &NfoRow,
    files: &[String],
    sidecars: &Sidecars,
    movies_in: &HashMap<PathBuf, HashSet<i64>>,
) -> Option<PathBuf> {
    let next_to_files = || files.iter().find_map(|file| sidecars.nfo(Path::new(file)));
    match row.kind.as_str() {
        "movie" => next_to_files().or_else(|| {
            let dir = Path::new(files.first()?).parent()?;
            let alone = movies_in.get(dir).is_some_and(|movies| movies.len() == 1);
            if alone { sidecars.folder_nfo(dir, &["movie"]) } else { None }
        }),
        "episode" => next_to_files(),
        "show" => sidecars.folder_nfo(Path::new(row.path.as_deref()?), &["tvshow"]),
        "season" => sidecars.folder_nfo(Path::new(row.path.as_deref()?), &["season"]),
        _ => None,
    }
}

/// The entry of an NFO file that describes `row`: the movie, show or season
/// it holds, or the link to its page (a movie's mustn't name a show), else
/// for a movie the first episode's entry ([`Nfo::as_movie`]); of a
/// multi-episode file, the episode with the item's season and number.
fn entry_for(row: &NfoRow, entries: Vec<Nfo>) -> Option<Nfo> {
    let mut entries = entries.into_iter();
    match row.kind.as_str() {
        "movie" => {
            let (movies, others): (Vec<Nfo>, Vec<Nfo>) = entries.partition(|e| {
                e.kind == NfoKind::Movie || (e.kind == NfoKind::Link && e.links_to != Some(NfoKind::TvShow))
            });
            movies
                .into_iter()
                .next()
                .or_else(|| others.into_iter().find(|e| e.kind == NfoKind::Episode).map(Nfo::as_movie))
        }
        "show" => entries.find(is_show_entry),
        "season" => entries.find(|e| e.kind == NfoKind::Season),
        "episode" => {
            let episodes: Vec<Nfo> = entries.filter(|e| e.kind == NfoKind::Episode).collect();
            if episodes.len() == 1 {
                return episodes.into_iter().next();
            }
            episodes.into_iter().find(|e| e.season == row.season && e.episode == row.idx && row.idx.is_some())
        }
        _ => None,
    }
}

/// Whether an NFO file's entry describes a show: a show's, or a link to a
/// page that isn't a movie's.
pub(super) fn is_show_entry(entry: &Nfo) -> bool {
    entry.kind == NfoKind::TvShow || (entry.kind == NfoKind::Link && entry.links_to != Some(NfoKind::Movie))
}

/// What an item's file and folder names say, before any source described it.
struct Named {
    title: String,
    year: Option<i64>,
    release_date: Option<String>,
    /// A movie's or a show's ids (`{tmdb-603}`).
    ids: ItemIds,
}

/// What `row`'s names say: a movie's or an episode's file's, a show's
/// (`files` are then an episode's), a season's number.
fn named(row: &NfoRow, files: &[String], cx: &NfoContext) -> Option<Named> {
    if row.kind == "season" {
        return Some(Named { title: season_title(row.idx?), year: None, release_date: None, ids: ItemIds::default() });
    }
    let file = Path::new(files.first()?);
    let root = cx.roots.iter().find(|root| file.starts_with(root))?;
    let root = if cx.auto.contains(root) && matches!(row.kind.as_str(), "episode" | "show") {
        super::mixed::episode_root(file, root, &cx.shows).unwrap_or(root)
    } else {
        root
    };
    Some(match row.kind.as_str() {
        "movie" => {
            let name = parse_movie(file, root);
            let ids = ItemIds { tmdb_id: name.tmdb_id, imdb_id: name.imdb_id, ..Default::default() };
            Named { title: name.title, year: name.year.map(i64::from), release_date: None, ids }
        }
        "show" => {
            let name = parse_episode(file, root);
            let ids = ItemIds {
                tmdb_id: name.show_tmdb_id,
                imdb_id: name.show_imdb_id,
                tvdb_id: name.show_tvdb_id,
                tvmaze_id: None,
            };
            Named { title: name.show, year: name.show_year.map(i64::from), release_date: None, ids }
        }
        "episode" => {
            let name = parse_episode(file, root);
            let year = name.air_date.as_deref().and_then(|d| d.get(..4)).and_then(|y| y.parse().ok());
            Named { title: episode_title(&name, file), year, release_date: name.air_date, ids: ItemIds::default() }
        }
        _ => return None,
    })
}

/// The columns an NFO file sets to something else than it did: what it set,
/// and what it sets now. A content rating it changed has nothing under it:
/// the file's own is written over that while it has one, and the earlier one
/// must not come back when it has none, for age limits go by it.
fn nfo_changed(
    kind: &str,
    before: &NfoFields,
    after: &NfoFields,
    region: &str,
) -> Vec<(&'static str, String, Option<String>)> {
    let after: HashMap<&str, String> = crate::overrides::nfo_values(kind, after, region).into_iter().collect();
    let before = crate::overrides::nfo_values(kind, before, region);
    let country = before.iter().find(|(column, _)| *column == "content_rating_country").map(|(_, value)| value);
    let country_changed = after.get("content_rating_country") != country;
    before
        .into_iter()
        .filter(|(column, _)| *column != "content_rating_country")
        .filter_map(|(column, set)| {
            let new = after.get(column)?;
            let rating = column == "content_rating";
            (*new != set || (rating && country_changed)).then(|| (column, set, (!rating).then(|| new.clone())))
        })
        .collect()
}

/// The columns an NFO file set that it no longer sets (`after` is `None`
/// when it went): what each holds from it, and what it gets back. Titles,
/// years and dates come from the names, as for an item no source described:
/// without an online source nothing else would put them back. The rest is
/// emptied for the next refresh to fill.
fn nfo_reverts(
    row: &NfoRow,
    before: &NfoFields,
    after: Option<&NfoFields>,
    files: &[String],
    cx: &NfoContext,
) -> Vec<(&'static str, String, Option<String>)> {
    let kept: HashSet<&str> = after
        .map(|a| crate::overrides::nfo_values(&row.kind, a, &cx.region).into_iter().map(|(c, _)| c).collect())
        .unwrap_or_default();
    let gone: Vec<(&'static str, String)> = crate::overrides::nfo_values(&row.kind, before, &cx.region)
        .into_iter()
        // A rating's country goes with the rating.
        .filter(|(column, _)| !kept.contains(column) && *column != "content_rating_country")
        .collect();
    if gone.is_empty() {
        return Vec::new();
    }
    let names = named(row, files, cx);
    let title_back = gone.iter().any(|(c, _)| *c == "title");
    let mut reverts = Vec::new();
    for (column, set) in gone {
        let back = match column {
            "title" => match &names {
                Some(names) => Some(names.title.clone()),
                // Nothing to name it after: the NFO file's title stays.
                None => continue,
            },
            "sort_title" => {
                let title = match (&names, title_back) {
                    (Some(names), true) => names.title.as_str(),
                    (None, true) => continue,
                    (_, false) => row.title.as_str(),
                };
                Some(sort_title(title))
            }
            "year" => names.as_ref().and_then(|n| n.year).map(|y| y.to_string()),
            "release_date" => names.as_ref().and_then(|n| n.release_date.clone()),
            _ => None,
        };
        reverts.push((column, set, back));
    }
    reverts
}

/// Fix Match was undone: the ids of the item's NFO file decide its match
/// again, as when the file was read, its fields and lockdata are the
/// item's again, and its metadata is fetched again.
pub(crate) async fn nfo_match_dropped(db: &Db, item_id: i64) -> sqlx::Result<()> {
    #[derive(sqlx::FromRow)]
    struct Row {
        kind: String,
        nfo_ids: String,
        nfo_locked: bool,
        metadata_locked: bool,
        #[sqlx(flatten)]
        ids: ItemIds,
    }
    let row: Option<Row> = sqlx::query_as(
        "SELECT i.kind, n.ids AS nfo_ids, n.locked AS nfo_locked, i.metadata_locked,
                i.tmdb_id, i.imdb_id, i.tvdb_id, i.tvmaze_id
         FROM items i JOIN item_nfo n ON n.item_id = i.id WHERE i.id = ?",
    )
    .bind(item_id)
    .fetch_optional(&db.read)
    .await?;
    let Some(row) = row else { return Ok(()) };
    let Ok(nfo) = serde_json::from_str::<NfoIds>(&row.nfo_ids) else { return Ok(()) };
    let next = row.ids.with_nfo(&row.kind, &nfo);
    // Its lockdata is the item's again, with its title.
    let locked = row.nfo_locked && nfo_describes(&row.kind, next.as_ref().unwrap_or(&row.ids), &nfo);
    let locked = (locked != row.metadata_locked).then_some((row.metadata_locked, locked));
    if next.is_none() && locked.is_none() {
        return Ok(());
    }
    let change = NfoChange {
        item_id,
        refresh: Some(item_id),
        before: None,
        after: None,
        ids: next.map(|next| (row.ids, next)),
        reverts: Vec::new(),
        changed: Vec::new(),
        locked,
    };
    let mut tx = db.write.begin().await?;
    change.save(&mut tx).await?;
    tx.commit().await?;
    // The file describes the item again: its fields are the item's.
    crate::overrides::apply(db, &[item_id]).await
}

/// Is this file a good candidate for remuxing (copying H.264 into HLS)?
pub fn remux_candidate(container: Option<&str>, streams: &[pley_transcoder_api::MediaStream]) -> bool {
    let video = streams.iter().find(|s| s.kind == StreamKind::Video);
    video.is_some_and(|v| v.codec == "h264" && v.bit_depth.unwrap_or(8) <= 8 && !v.dynamic_range().is_hdr())
        && !matches!(container, Some("mp4" | "m4v" | "mov" | "webm"))
}

/// The title of bonus material: `Teaser.Final.mkv` → "Teaser Final"; a
/// `Movie (2020)-trailer.mkv` file is just "Trailer".
fn extra_title(stem: &str, extra: &Extra) -> String {
    if extra.owner_stem.is_some() {
        return match extra.kind {
            ExtraKind::Trailer => "Trailer",
            ExtraKind::BehindTheScenes => "Behind the Scenes",
            ExtraKind::DeletedScene => "Deleted Scene",
            ExtraKind::Featurette => "Featurette",
            ExtraKind::Interview => "Interview",
            ExtraKind::Scene => "Scene",
            ExtraKind::Short => "Short",
            ExtraKind::Other => "Extra",
        }
        .to_owned();
    }
    let cleaned: String = stem.chars().map(|c| if c == '.' || c == '_' { ' ' } else { c }).collect();
    let cleaned = cleaned.split_whitespace().collect::<Vec<_>>().join(" ");
    if cleaned.is_empty() { stem.to_owned() } else { cleaned }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_scan_says_how_long_its_phase_has_left_from_the_pace_since_it_began() {
        use std::time::Instant;
        let mut scan = ScanStatus {
            library_id: 1,
            library_name: "Movies".into(),
            phase: ScanPhase::Walking,
            processed: 0,
            total: 0,
            started_at: 0,
            first: true,
            left_secs: None,
            pace: None,
        };
        scan.update(ScanPhase::Walking, 0, 0);
        assert!(scan.pace.is_none(), "finding files has no count to go by");
        scan.update(ScanPhase::Probing, 100, 1000);
        assert_eq!(scan.left_secs, None, "too soon to tell");
        // 200 files read in 20 seconds: 700 more take 70.
        scan.pace = Some((ScanPhase::Probing, Pace::measured_since(Instant::now() - Duration::from_secs(20), 100)));
        scan.update(ScanPhase::Probing, 300, 1000);
        assert_eq!(scan.left_secs, Some(70));
        // Fetching details is measured afresh.
        scan.update(ScanPhase::Metadata, 0, 50);
        assert_eq!(scan.left_secs, None);
        assert!(matches!(scan.pace, Some((ScanPhase::Metadata, _))));
    }

    fn library(id: i64, scanned_at: Option<i64>) -> LibraryRow {
        LibraryRow {
            id,
            name: "Movies".into(),
            kind: "movies".into(),
            paths: "[]".into(),
            created_at: 0,
            scanned_at,
            walked_at: scanned_at,
            labels_pending: false,
            tmdb_collections: true,
            custom_cover: None,
        }
    }

    fn ids(tmdb: Option<i64>, imdb: Option<&str>, tvdb: Option<i64>, tvmaze: Option<i64>) -> ItemIds {
        ItemIds { tmdb_id: tmdb, imdb_id: imdb.map(str::to_owned), tvdb_id: tvdb, tvmaze_id: tvmaze }
    }

    fn nfo_ids(tmdb: Option<i64>, imdb: Option<&str>, tvdb: Option<i64>) -> NfoIds {
        NfoIds { tmdb, imdb: imdb.map(str::to_owned), tvdb, ..Default::default() }
    }

    #[test]
    fn requests_for_one_library_merge_into_what_either_asked() {
        let files = ScanRequest::new(1, false, true, false, false);
        let refresh = ScanRequest::new(1, false, false, true, true);
        let mut merged = files.clone();
        merged.merge(refresh.clone());
        assert!(merged.files && merged.metadata && merged.refetch);
        assert!(!merged.force, "a refresh doesn't make a waiting scan probe every file");
        let mut alone = refresh.clone();
        alone.merge(refresh.clone());
        assert!(!alone.files && alone.metadata);
        // A forced rescan stays one, whatever joins it.
        let forced = ScanRequest::new(1, true, true, true, true);
        let mut kept = forced;
        kept.merge(files.clone());
        assert!(kept.force && kept.refetch);
    }

    #[test]
    fn changes_merge_into_one_scan_of_where_either_changed() {
        let changed = |paths: &[&str]| ScanRequest {
            changed: Some(paths.iter().map(PathBuf::from).collect()),
            ..ScanRequest::new(1, false, true, true, false)
        };
        let mut merged = changed(&["/m/B", "/m/A"]);
        merged.merge(changed(&["/m/A", "/m/C"]));
        assert_eq!(merged.changed, Some(["/m/A", "/m/B", "/m/C"].map(PathBuf::from).to_vec()));
        // A refresh of metadata walks no files: what changed stays all of it.
        merged.merge(ScanRequest::new(1, false, false, true, true));
        assert_eq!(merged.changed.as_ref().map(Vec::len), Some(3));
        let mut refresh = ScanRequest::new(1, false, false, true, true);
        refresh.merge(changed(&["/m/A"]));
        assert_eq!(refresh.changed, Some(vec![PathBuf::from("/m/A")]));
        assert!(refresh.files && refresh.refetch);
        // Any other scan of its files makes it one of all that changed.
        let settled = ScanRequest { meanwhile: true, ..changed(&["/m/A"]) };
        for (other, meanwhile) in [
            (settled.clone(), true),
            (ScanRequest::new(1, false, false, true, true), true),
            (changed(&["/m/B"]), false),
            (ScanRequest::new(1, false, true, true, false), false),
        ] {
            let (mut one, mut two) = (settled.clone(), other.clone());
            one.merge(other);
            two.merge(settled.clone());
            assert_eq!((one.meanwhile, two.meanwhile), (meanwhile, meanwhile));
        }
        let mut metadata = ScanRequest::new(1, false, false, true, false);
        metadata.merge(ScanRequest::new(1, false, false, true, true));
        assert!(!metadata.meanwhile, "a scan of no files is of the whole library");
        // A scan of the whole library takes in what changed, either way.
        let mut whole = ScanRequest::new(1, false, true, true, false);
        whole.merge(changed(&["/m/A"]));
        assert_eq!(whole.changed, None);
        merged.merge(ScanRequest::new(1, false, true, false, false));
        assert_eq!(merged.changed, None);
    }

    #[test]
    fn an_nfo_files_ids_decide_a_match_unless_the_item_has_one_of_them() {
        let nfo = nfo_ids;
        let found = ids(None, None, None, None).with_nfo("movie", &nfo(None, Some("tt0133093"), None));
        assert_eq!(found, Some(ids(None, Some("tt0133093"), None, None)));
        // One of the item's ids is the NFO file's: the others stay.
        let matched = ids(Some(603), None, None, None);
        assert_eq!(
            matched.with_nfo("movie", &nfo(Some(603), Some("tt0133093"), None)),
            Some(ids(Some(603), Some("tt0133093"), None, None))
        );
        // The same ids change nothing; a movie takes no TheTVDB id.
        assert_eq!(matched.with_nfo("movie", &nfo(Some(603), None, Some(81189))), None);
        // None is: a search's or the names' ids give way, whether they
        // differ or the NFO file names another site.
        let searched = ids(Some(99), Some("tt0000099"), None, None);
        assert_eq!(
            searched.with_nfo("movie", &nfo(None, Some("tt0133093"), None)),
            Some(ids(None, Some("tt0133093"), None, None))
        );
        assert_eq!(matched.with_nfo("movie", &nfo(None, Some("tt0133093"), None)), found);
        // A show searched on TMDB, named by its TheTVDB id.
        let show = ids(Some(5), Some("tt0000005"), None, None);
        assert_eq!(show.with_nfo("show", &nfo(None, None, Some(81189))), Some(ids(None, None, Some(81189), None)));
        // One refreshed from TVmaze, which the NFO file's TheTVDB id confirms.
        let show = ids(None, Some("tt0000001"), Some(81189), Some(42));
        assert_eq!(
            show.with_nfo("show", &nfo(Some(1399), None, Some(81189))),
            Some(ids(Some(1399), Some("tt0000001"), Some(81189), Some(42)))
        );
        // An episode's ids decide nothing: a missing one is added, and only
        // another of the same kind means another episode.
        let episode = ids(Some(7), None, None, None);
        assert_eq!(episode.with_nfo("episode", &nfo(None, None, Some(9))), Some(ids(Some(7), None, Some(9), None)));
        let episode = ids(Some(7), None, Some(8), None);
        assert_eq!(episode.with_nfo("episode", &nfo(None, None, Some(9))), Some(ids(None, None, Some(9), None)));
        // A season takes none.
        assert_eq!(ids(None, None, None, None).with_nfo("season", &nfo(Some(1), None, None)), None);
    }

    #[test]
    fn the_ids_of_an_nfo_file_that_went_make_way_for_the_names() {
        let gone = nfo_ids(Some(8077), None, None);
        let matched = ids(Some(8077), Some("tt0103644"), None, None);
        assert_eq!(matched.without_nfo("movie", &gone, ItemIds::default), Some(ItemIds::default()));
        let named = || ids(Some(348), None, None, None);
        assert_eq!(matched.without_nfo("movie", &gone, named), Some(named()));
        // Matched to something else meanwhile, it stays.
        assert_eq!(ids(Some(679), None, None, None).without_nfo("movie", &gone, ItemIds::default), None);
        let show = ids(None, Some("tt4000001"), Some(290001), Some(4242));
        assert_eq!(
            show.without_nfo("show", &nfo_ids(None, None, Some(290001)), ItemIds::default),
            Some(ItemIds::default())
        );
        // An episode's ids decide nothing.
        assert_eq!(ids(Some(8077), None, None, None).without_nfo("episode", &gone, ItemIds::default), None);
    }

    fn nfo_row(kind: &str, season: Option<i64>, idx: Option<i64>) -> NfoRow {
        NfoRow {
            id: 1,
            kind: kind.into(),
            path: None,
            idx,
            parent_id: None,
            grandparent_id: None,
            season,
            title: String::new(),
            ids: ItemIds::default(),
            metadata_locked: false,
            rematched: false,
            nfo_path: None,
            nfo_size: None,
            nfo_mtime: None,
            nfo_ids: None,
            nfo_fields: None,
            nfo_locked: None,
        }
    }

    /// Some tools write `<episodedetails>` for every video they keep: beside
    /// a movie it describes the movie, but its ids, an episode's, aren't
    /// taken.
    #[test]
    fn a_movie_takes_an_episodes_entry_without_its_ids() {
        let written = nfo::parse(
            br#"<?xml version="1.0"?>
<episodedetails>
  <title>Title my movie</title>
  <premiered>2026-05-13</premiered>
  <plot>undefined
my content
</plot>
  <uniqueid type="tmdb">62085</uniqueid>
  <season>1</season>
  <episode>2</episode>
  <lockdata>true</lockdata>
</episodedetails>"#,
        );
        let movie = entry_for(&nfo_row("movie", None, None), written.clone()).unwrap();
        let f = &movie.fields;
        assert_eq!(f.title.as_deref(), Some("Title my movie"));
        assert_eq!((f.year, f.release_date.as_deref()), (Some(2026), Some("2026-05-13")));
        assert_eq!(f.summary.as_deref(), Some("undefined\nmy content"));
        assert_eq!((movie.ids, movie.season, movie.episode), (NfoIds::default(), None, None));
        assert!(movie.locked);
        // An episode's file is its own, ids and all.
        let episode = entry_for(&nfo_row("episode", Some(1), Some(2)), written).unwrap();
        assert_eq!(episode.ids.tmdb, Some(62085));

        // A movie's entry wins, wherever it is; of several episodes', the first.
        let movie = |xml: &[u8]| entry_for(&nfo_row("movie", None, None), nfo::parse(xml)).and_then(|e| e.fields.title);
        let both = b"<episodedetails><title>An episode</title></episodedetails><movie><title>A movie</title></movie>";
        assert_eq!(movie(both).as_deref(), Some("A movie"));
        let two =
            b"<episodedetails><title>One</title></episodedetails><episodedetails><title>Two</title></episodedetails>";
        assert_eq!(movie(two).as_deref(), Some("One"));
        // A show's or a season's doesn't describe a movie.
        assert_eq!(movie(b"<tvshow><title>A show</title></tvshow>"), None);
        assert_eq!(movie(b"<season><title>Season 1</title></season>"), None);
    }

    /// An NFO file's ids are applied only to the ids the scan saw; when they
    /// changed meanwhile (a refresh), nothing of the file is kept, so that
    /// the next scan reads it again rather than taking it as known.
    #[tokio::test]
    async fn an_nfo_file_whose_item_changed_meanwhile_is_read_again() {
        let dir = crate::testing::tempdir();
        let db = Db::open(&dir.path().join("pley.db")).await.unwrap();
        for sql in [
            "INSERT INTO libraries (id, name, kind, paths, created_at) VALUES (1, 'Movies', 'movies', '[]', 0)",
            "INSERT INTO items (id, library_id, kind, key, title, sort_title, added_at, updated_at)
             VALUES (1, 1, 'movie', 'm', 'M', 'm', 0, 0)",
        ] {
            sqlx::query(sql).execute(&db.write).await.unwrap();
        }
        let nfo = ItemNfo {
            path: "/m/M.nfo".into(),
            size: 10,
            mtime: 1,
            ids: nfo_ids(Some(603), None, None),
            fields: NfoFields::default(),
            locked: false,
        };
        let change = NfoChange {
            item_id: 1,
            refresh: Some(1),
            before: None,
            after: Some(nfo),
            ids: Some((ItemIds::default(), ids(Some(603), None, None, None))),
            reverts: Vec::new(),
            changed: Vec::new(),
            locked: None,
        };
        async fn stored(db: &Db) -> (Option<i64>, Option<String>, i64) {
            let item: (Option<i64>, Option<String>) =
                sqlx::query_as("SELECT tmdb_id, imdb_id FROM items WHERE id = 1").fetch_one(&db.read).await.unwrap();
            let nfos: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM item_nfo").fetch_one(&db.read).await.unwrap();
            (item.0, item.1, nfos)
        }

        // A refresh set an IMDb id since the scan looked.
        sqlx::query("UPDATE items SET imdb_id = 'tt0000001' WHERE id = 1").execute(&db.write).await.unwrap();
        let mut conn = db.write.acquire().await.unwrap();
        change.save(&mut conn).await.unwrap();
        drop(conn);
        assert_eq!(stored(&db).await, (None, Some("tt0000001".into()), 0));

        sqlx::query("UPDATE items SET imdb_id = NULL WHERE id = 1").execute(&db.write).await.unwrap();
        let mut conn = db.write.acquire().await.unwrap();
        change.save(&mut conn).await.unwrap();
        drop(conn);
        assert_eq!(stored(&db).await, (Some(603), None, 1));
    }

    #[tokio::test]
    async fn a_library_asked_for_again_during_its_scan_counts_as_being_scanned_until_it_was() {
        /// Waits for the end of a scan of library 1.
        async fn scanned(events: &mut tokio::sync::broadcast::Receiver<ServerEvent>) {
            let end = async {
                while !matches!(events.recv().await.unwrap(), ServerEvent::ScanFinished { library_id: 1, .. }) {}
                let done =
                    |event| matches!(event, ServerEvent::ScanProgress { library_id: 1, phase: ScanPhase::Done, .. });
                while !done(events.recv().await.unwrap()) {}
            };
            tokio::time::timeout(Duration::from_secs(30), end).await.expect("its scan ends");
        }

        let dir = crate::testing::tempdir();
        let mut config = crate::config::Config::for_data_dir(dir.path());
        config.transcoder_path = Some(dir.path().join("no-transcoder-in-tests"));
        let state = crate::state::AppState::init(config).await.unwrap();
        sqlx::query(
            "INSERT INTO libraries (id, name, kind, paths, created_at)
             VALUES (1, 'Movies', 'movies', '[]', 0), (2, 'Shows', 'shows', '[]', 0)",
        )
        .execute(&state.db.write)
        .await
        .unwrap();
        let scanner = &state.scanner;
        let mut events = state.events.subscribe();

        // Its first scan, which waits for the writer.
        let writer = state.db.write.acquire().await.unwrap();
        scanner.enqueue_new(1);
        while scanner.status_of(1).unwrap().phase == ScanPhase::Queued {
            tokio::time::sleep(Duration::from_millis(5)).await;
        }
        // Asked for again meanwhile, behind another library.
        scanner.enqueue(2, false);
        scanner.enqueue(1, false);
        drop(writer);

        scanned(&mut events).await;
        let status = scanner.status_of(1).expect("its next scan is queued");
        assert_eq!((status.phase, status.first), (ScanPhase::Queued, false));
        scanned(&mut events).await;
        assert!(!scanner.is_scanning(1));
    }

    #[test]
    fn failed_scans_are_tried_again_less_and_less_often() {
        const HOUR: i64 = 3600;
        let interval = 6 * HOUR; // the default
        let delays: Vec<i64> = (1..=9).map(|n| ScanFailures::retry_delay(n, interval)).collect();
        assert_eq!(delays, [300, 600, 1200, 2400, 4800, 9600, 19200, 21600, 21600]);
        assert_eq!(ScanFailures::retry_delay(3, 15 * 60), 15 * 60, "never longer than the interval");
        assert_eq!(ScanFailures::retry_delay(30, 0), 6 * HOUR, "periodic scans off: changes still wait");

        let mut failures = ScanFailures::default();
        let t = 100 * HOUR;
        let lib = library(1, Some(t - 7 * HOUR));
        assert!(failures.due(&lib, interval, t));
        failures.record(1, Some("disk full".into()), t);
        assert_eq!(failures.last(1), Some((t, "disk full".into())));
        // `scanned_at` is old: it used to be due again a minute later.
        assert!(!failures.due(&lib, interval, t + 60));
        assert!(failures.backing_off(1, interval, t + 60));
        assert!(failures.due(&lib, interval, t + 300));
        failures.record(1, Some("disk full".into()), t + 300);
        assert!(!failures.due(&lib, interval, t + 300 + 599));
        assert!(failures.due(&lib, interval, t + 300 + 600));
        assert!(!failures.backing_off(2, interval, t + 60), "other libraries are not held back");

        // A scan that works: the interval counts again.
        failures.record(1, None, t + 1000);
        assert_eq!(failures.last(1), None);
        let lib = library(1, Some(t + 1000));
        assert!(!failures.backing_off(1, interval, t + 1001));
        assert!(!failures.due(&lib, interval, t + 1000 + interval - 1));
        assert!(failures.due(&lib, interval, t + 1000 + interval));
    }
}
