// SPDX-License-Identifier: AGPL-3.0-only
//! Seek-bar preview thumbnails ("trickplay"): one small frame every few
//! seconds, tiled into JPEG sprite sheets. Only keyframes are decoded. A
//! Matroska file's are read through its Cues, only those shown
//! ([`PreviewFrames`]); otherwise the whole file is read, so a set takes as
//! long as its disk or share takes to give it (paused while a playback
//! starts, a transcode runs or a player's subtitles are read, see
//! [`crate::background`]); HDR and Dolby Vision are tone-mapped so previews
//! look like the transcoded picture. Results are cached per file version
//! until every sheet has been fetched (the server keeps its own copy), or for
//! a day (see `cache.rs`).
//!
//! Up to `--max-previews` sets are made at once ([`default_runs`]): a title
//! someone opened beside the libraries' backlog, which the Pley server
//! spreads over disks. Where runs can't be paused (macOS), one at a time: a
//! second would keep reading through every playback start and transcode.

use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use parking_lot::Mutex;
use pley_transcoder_api::{MediaInfo, MediaStream, Tonemapper, TrickplayInfo, TrickplayRequest};
use tokio::process::Command;
use tokio::sync::Semaphore;
use tokio::time::Instant;

use crate::background::Background;
use crate::cpuload::CpuMeter;
use crate::error::{ApiError, ApiResult};
use crate::extract::{KEEP_FRESH, Lock, Locks, is_matroska, kept_fresh, pass_timeout, step_aside};
use crate::ffmpeg::Ffmpeg;
use crate::matroska::{Budget, OPEN_GOP, PreviewFrames, TOOK_TOO_LONG};
use crate::plan::{
    PLACEBO_CURVE, PLACEBO_FALLBACK_PEAK, PLACEBO_STATIC_PEAK, ZSCALE_TONEMAP, placebo_still_options, tonemapx_still,
    untagged_hdr_fix,
};
use crate::probe::{Prober, Rejected};
use crate::readable::{FILE_LOOK, LOOKS_AT_ONCE, bounded, read_error, why_unread};
use crate::util::{MEDIA_INPUT_OPTIONS, background_priority, file_key, input_arg, touch};

const COLUMNS: u32 = 10;
const ROWS: u32 = 10;
/// JPEG quality of the sheets (FFmpeg's `-q:v`, 2 to 31, lower is better).
/// Thumbnails are small and seen in passing: at their size 7 looks no
/// different from 5, and takes a fifth less space.
const QUALITY: &str = "7";
/// The version of the sets made here ([`TrickplayInfo::version`]), raised
/// whenever they are made otherwise, so that servers make theirs again. 1:
/// sheets at [`QUALITY`] 7 rather than 5. 2: the right keyframe in the last
/// slots and in open-GOP films. Not raised for a change of HDR's tone curve:
/// servers would make every file's sets again, SDR ones too.
pub const VERSION: u32 = 2;
/// The memory the keyframes read through the Cues may take at once.
const KEYFRAME_READ_BYTES: u64 = 256 << 20;
/// The time in ms between two keyframes, at most, in most films: x264 and x265
/// put one every 250 pictures, 10.4 s at 24 a second.
const KEYFRAMES_APART: i64 = 10_500;
/// What FFmpeg decodes of a film it reads whole (`-skip_frame`), from the
/// least: its keyframes alone, all but its B pictures, and all but those no
/// other is made from.
const DECODED: [&str; 3] = [KEYFRAMES, "bidir", "noref"];
const KEYFRAMES: &str = "nokey";
/// The most kept of what ffprobe lists of a film's parts ([`tried_parts`]):
/// some 100,000 pictures.
const LISTED_BYTES: usize = 4 << 20;
/// The shortest time limit a set gets ([`run_limit`]).
const TIMEOUT: Duration = Duration::from_secs(60 * 60);
/// Sets whose fetched sheets are tracked at once (sets fetched only in part
/// are forgotten beyond that, and left to cache pruning), and files whose read
/// errors are counted (beyond that it is the storage that fails, not those
/// files, and the counts start over).
const MAX_TRACKED: usize = 1000;
/// How many times a set cut short by a read error is given up, to be made
/// when it is asked for again. The next is kept as far as it goes: a bad
/// sector would otherwise be read again at every scan.
const READ_ERROR_TRIES: u32 = 2;
/// A file isn't read again for its previews this soon after a read error: a
/// server asks again as each library's scan ends, and a player every 20
/// seconds, so that a share's short trouble would soon use up every try, and
/// a failing disk would be read over and over while the file plays from it.
const READ_ERRORS_APART: Duration = Duration::from_secs(10 * 60);
pub struct Trickplay {
    ff: Arc<Ffmpeg>,
    prober: Arc<Prober>,
    background: Arc<Background>,
    dir: PathBuf,
    /// `runs` generations at once: the Pley server sends no more, and asks
    /// for what it wants first. Further requests wait their turn.
    limiter: Semaphore,
    runs: usize,
    /// First looks at files ([`LOOKS_AT_ONCE`]).
    looks: Arc<Semaphore>,
    /// One generation per set, the lock forgotten however it ends.
    locks: Locks,
    /// Sheets fetched so far, per set.
    served: Mutex<HashMap<String, HashSet<u32>>>,
    /// Read errors, by their file's key, until a set of it is kept. Not by
    /// set: a file probed when it can't be read may seem shorter, and its set
    /// then has another interval.
    read_errors: Mutex<HashMap<String, ReadErrors>>,
    /// How busy the processors are: a CPU limit it finds sizes FFmpeg's
    /// threads.
    cpu: Arc<CpuMeter>,
}

/// A file's read errors ([`READ_ERRORS_APART`]).
struct ReadErrors {
    /// Those that cut a set short.
    count: u32,
    /// When the last one was met.
    at: Instant,
}

/// Thumbnails every 2–10 s: about 360 for a film, more density for short clips.
pub fn default_interval_ms(duration_ms: i64) -> i64 {
    ((duration_ms / 360).clamp(2_000, 10_000) / 1_000) * 1_000
}

/// Sets made at once unless `--max-previews` says otherwise: one for a title
/// someone opened and four for the libraries' backlog (the Pley server sends
/// no more). Where runs can't be paused (macOS), one: a second would keep
/// reading through every playback start and transcode.
pub fn default_runs() -> u32 {
    if cfg!(any(windows, target_os = "linux")) { 5 } else { 1 }
}

/// How long a set may take to make, paused time not counted: an hour, or
/// longer for a file too big to read in that time at 10 MB/s (a slow disk or
/// share, read by others meanwhile), as passes over whole files get
/// ([`pass_timeout`]). A 70 GB file gets about 2 hours.
fn run_limit(bytes: u64) -> Duration {
    pass_timeout(bytes).max(TIMEOUT)
}

/// FFmpeg's thread counts under a CPU limit (a container's `--cpus`), which
/// it doesn't see: it counts the processors it may run on, and threads past
/// the limit only get the whole control group throttled, the Pley server in
/// it too. None without one: FFmpeg's own counts serve best (4 threads of 16
/// made a run slower, and four runs no faster).
fn threads(quota: Option<f64>) -> Option<String> {
    quota.map(|cores| (cores.ceil().max(1.0) as u32).to_string())
}

/// What a probe that failed answers. Only a file ffprobe couldn't read is
/// one previews can't be made of; a timeout (a share whose disks sleep) or
/// ffprobe failing to start may pass, and isn't the file's failure.
fn probe_error(err: anyhow::Error) -> ApiError {
    if err.downcast_ref::<Rejected>().is_some() {
        ApiError::Failed(format!("probe failed: {err:#}"))
    } else {
        ApiError::Internal(err.context("probe failed"))
    }
}

/// Marks a set's folder as being written, for the cache's pruning: a marker
/// made and removed in it changes the folder's time on every system.
fn freshen(part: &Path) {
    let marker = part.join(".fresh");
    if std::fs::write(&marker, b"").is_ok() {
        let _ = std::fs::remove_file(&marker);
    }
}

impl Trickplay {
    pub fn new(
        ff: Arc<Ffmpeg>,
        prober: Arc<Prober>,
        background: Arc<Background>,
        dir: PathBuf,
        runs: u32,
        cpu: Arc<CpuMeter>,
    ) -> Self {
        let _ = std::fs::create_dir_all(&dir);
        let runs = runs.max(1) as usize;
        Self {
            ff,
            prober,
            background,
            dir,
            limiter: Semaphore::new(runs),
            runs,
            looks: Arc::new(Semaphore::new(LOOKS_AT_ONCE)),
            locks: Mutex::default(),
            served: Mutex::default(),
            read_errors: Mutex::default(),
            cpu,
        }
    }

    /// Sets being made now, those paused or waiting for a playback's start
    /// or a transcode included.
    pub fn running(&self) -> usize {
        self.runs.saturating_sub(self.limiter.available_permits())
    }

    pub fn sheet_path(&self, id: &str, n: u32) -> Option<PathBuf> {
        valid_id(id).then(|| self.dir.join(id).join(format!("{n}.jpg"))).filter(|p| p.is_file())
    }

    /// Note that sheet `n` of set `id` has been read for a client. Once every
    /// sheet of the set has been, the set is deleted: the server stores the
    /// sheets it fetches, so this copy would only take space. Blocking.
    pub fn sheet_served(&self, id: &str, n: u32) {
        if !valid_id(id) {
            return;
        }
        let dir = self.dir.join(id);
        let Some(info) = read_index(&dir) else { return };
        let complete = {
            let mut served = self.served.lock();
            if served.len() >= MAX_TRACKED && !served.contains_key(id) {
                served.clear();
            }
            let sheets = served.entry(id.to_owned()).or_default();
            sheets.insert(n);
            let complete = (0..info.sheets).all(|k| sheets.contains(&k));
            if complete {
                served.remove(id);
            }
            complete
        };
        if complete {
            match std::fs::remove_dir_all(&dir) {
                Ok(()) => tracing::debug!("seek previews {id} fetched in full, removed"),
                Err(err) => tracing::debug!("could not remove seek previews {id}: {err}"),
            }
        }
    }

    /// Counts a read error that cut a set of the file `key` short; whether
    /// the set is given up for it, to be made when it is asked for again.
    fn given_up(&self, key: &str) -> bool {
        self.read_failed(key, 1) <= READ_ERROR_TRIES
    }

    /// Notes that the file `key` couldn't be read just now, `sets` of it cut
    /// short: how many have been.
    fn read_failed(&self, key: &str, sets: u32) -> u32 {
        let mut files = self.read_errors.lock();
        if files.len() >= MAX_TRACKED && !files.contains_key(key) {
            files.clear();
        }
        let count = files.get(key).map_or(0, |errors| errors.count) + sets;
        files.insert(key.to_owned(), ReadErrors { count, at: Instant::now() });
        count
    }

    /// What a probe or a run that failed answers. FFmpeg and ffprobe fail the
    /// same way on a damaged file and on one that can't be read (its share
    /// dropped before enough of it was): the second isn't the file's failure,
    /// which the server would keep, and is asked for again later.
    async fn failed(&self, err: ApiError, path: &Path, key: &str) -> ApiError {
        if !matches!(err, ApiError::Failed(_)) {
            return err;
        }
        let why = match why_unread(self.looks.clone(), path).await {
            Ok(None) => return err,
            Ok(Some(why)) => why,
            Err(why) => return ApiError::Internal(why.into()),
        };
        // Not counted as a try: nothing was made that could be kept.
        self.read_failed(key, 0);
        self.prober.forget(key);
        ApiError::Internal(anyhow::anyhow!("the file couldn't be read: {why}"))
    }

    /// Refuses the file `key` for a while after a read error
    /// ([`READ_ERRORS_APART`]).
    fn readable(&self, key: &str) -> ApiResult<()> {
        match self.read_errors.lock().get(key) {
            Some(errors) if errors.at.elapsed() < READ_ERRORS_APART => Err(ApiError::Internal(anyhow::anyhow!(
                "the file couldn't be read a few minutes ago: it is read again later"
            ))),
            _ => Ok(()),
        }
    }

    pub async fn generate(&self, req: &TrickplayRequest) -> ApiResult<TrickplayInfo> {
        let path = Path::new(&req.path);
        // One look at the file, off the async workers: a share whose disks
        // sleep takes seconds to answer, and one that doesn't answer in a
        // minute, its turn included, is taken for one that isn't there (it
        // may be later).
        let file = path.to_owned();
        let looked = bounded(self.looks.clone(), FILE_LOOK, move || {
            let meta = std::fs::metadata(&file).ok().filter(|meta| meta.is_file())?;
            Some(file_key(&file).map(|key| (key, meta.len())))
        })
        .await;
        let (key, size) = match looked.map_err(|e| ApiError::Internal(e.into()))? {
            Some(found) => found?,
            None => return Err(ApiError::NotFound(format!("file not found: {}", req.path))),
        };
        self.readable(&key)?;
        let media = match self.prober.probe(path).await {
            Ok(media) => media,
            Err(err) => return Err(self.failed(probe_error(err), path, &key).await),
        };
        let video = media.video().ok_or_else(|| ApiError::BadRequest("the file has no video".into()))?;
        let duration =
            media.duration_ms.filter(|d| *d > 0).ok_or_else(|| ApiError::BadRequest("unknown duration".into()))?;
        let interval = req.interval_ms.unwrap_or_else(|| default_interval_ms(duration)).clamp(1_000, 60_000);
        let width = req.width.unwrap_or(320).clamp(96, 640) & !1;
        let (src_w, src_h) = (video.width.unwrap_or(1920).max(2), video.height.unwrap_or(1080).max(2));
        let height = ((width as f64 * src_h as f64 / src_w as f64 / 2.0).round() as u32 * 2).max(2);

        // A set made by another version is another set.
        let id = format!("{key}-{interval}-{width}-v{VERSION}");
        let dir = self.dir.join(&id);
        if let Some(info) = read_index(&dir) {
            touch(&dir.join("index.json"));
            return Ok(info);
        }
        let entry = Lock::acquire(&self.locks, &id);
        let _guard = entry.lock.lock().await;
        if let Some(info) = read_index(&dir) {
            touch(&dir.join("index.json"));
            return Ok(info);
        }
        let _permit = self.limiter.acquire().await.map_err(|e| ApiError::Internal(e.into()))?;
        // The run this one waited for may have met one.
        self.readable(&key)?;

        let range = video.dynamic_range();
        let caps = &self.ff.caps;
        let placebo = range.is_hdr() && caps.tonemappers.contains(&Tonemapper::Libplacebo);
        let picture = if placebo {
            // Handles Dolby Vision profile 5 too (its RPU is on every keyframe).
            // Tone mapped as the video is, by the stream's metadata.
            let fallback = if caps.placebo_fallback_peak { format!(":{PLACEBO_FALLBACK_PEAK}") } else { String::new() };
            let still = placebo_still_options(Some(video));
            format!(
                "libplacebo=w={width}:h={height}:format=yuv420p:colorspace=bt709:color_primaries=bt709:color_trc=bt709:range=tv:{PLACEBO_CURVE}:{PLACEBO_STATIC_PEAK}{fallback}{still}"
            )
        } else if range.is_hdr() && caps.tonemappers.contains(&Tonemapper::Zscale) {
            // zimg needs colors: Dolby Vision profile 5 frames have none.
            // tonemapx, which transcodes tone map with, reshapes them.
            let tags = untagged_hdr_fix(video).map(|f| format!("{f},")).unwrap_or_default();
            let curve = if caps.tonemapx { tonemapx_still(Some(video), caps) } else { ZSCALE_TONEMAP.to_owned() };
            format!("{tags}scale={width}:{height}:flags=bilinear,{curve}")
        } else {
            format!("scale={width}:{height}:flags=bilinear")
        };
        let slots = ((duration + interval - 1) / interval) as u32;

        // The set's folder is made once the run may start: made before
        // waiting out a transcode, which may last hours, it would look
        // abandoned.
        self.background.wait().await;
        let part = self.dir.join(format!("{id}.part"));
        let _ = tokio::fs::remove_dir_all(&part).await;
        tokio::fs::create_dir_all(&part).await?;
        let threads = threads(self.cpu.quota());
        let started = std::time::Instant::now();
        let picture = format!("{picture},tile={COLUMNS}x{ROWS}");
        let filter = previews_filter(interval, slots, &picture, &Input::Keyframes);
        let cmd = self.command(Input::Keyframes, &filter, placebo, threads.as_deref(), &part);
        let (log, through_cues) =
            match self.through_cues(path, &media, video.index, interval, slots, size, cmd, &part).await {
                Ok(Ok(log)) => (log, true),
                Err(err) => {
                    let _ = tokio::fs::remove_dir_all(&part).await;
                    return Err(self.failed(err, path, &key).await);
                }
                Ok(Err(why)) => {
                    tracing::debug!("seek previews for {} read the whole file: {why}", path.display());
                    let _ = tokio::fs::remove_dir_all(&part).await;
                    let open = why == OPEN_GOP;
                    let decoded = self.decoded(path, video, duration, open, threads.as_deref()).await;
                    // Decoding more may take longer than reading the file.
                    let longer = if decoded == KEYFRAMES { 0 } else { duration.unsigned_abs() };
                    let limit = run_limit(size) + Duration::from_millis(longer);
                    // Made only now: `decoded` may have waited out a transcode.
                    tokio::fs::create_dir_all(&part).await?;
                    let start = matroska_start(&media);
                    let input = Input::Stream { path, stream: video.index, interval, decoded, start };
                    let filter = previews_filter(interval, slots, &picture, &input);
                    let cmd = self.command(input, &filter, placebo, threads.as_deref(), &part);
                    // The run writes nothing while it is paused (a transcode may
                    // last hours): its folder is marked as being written meanwhile.
                    match kept_fresh(self.background.run(cmd, limit), KEEP_FRESH, || freshen(&part)).await {
                        Ok((_, log)) => (log, false),
                        Err(err) => {
                            let _ = tokio::fs::remove_dir_all(&part).await;
                            return Err(self.failed(err, path, &key).await);
                        }
                    }
                }
            };
        let sheets = count_sheets(&part);
        let cut_short = read_error(&log);
        if let Some(error) = cut_short
            && self.given_up(&key)
        {
            let _ = tokio::fs::remove_dir_all(&part).await;
            // The probe may have met the same trouble: ffprobe then takes an
            // MPEG-TS file, whose length is read off its end, for a shorter
            // one, and says nothing.
            self.prober.forget(&key);
            // Not the file's failure: the server asks again later.
            return Err(ApiError::Internal(anyhow::anyhow!("the file couldn't be read to its end: {error}")));
        }
        if sheets == 0 {
            let _ = tokio::fs::remove_dir_all(&part).await;
            return Err(ApiError::Failed("no thumbnails could be made".into()));
        }
        let per_sheet = COLUMNS * ROWS;
        let info = TrickplayInfo {
            id: id.clone(),
            interval_ms: interval,
            width,
            height,
            columns: COLUMNS,
            rows: ROWS,
            count: slots.min(sheets * per_sheet),
            sheets,
            version: VERSION,
        };
        tokio::fs::write(part.join("index.json"), serde_json::to_vec(&info).map_err(anyhow::Error::from)?).await?;
        let _ = tokio::fs::remove_dir_all(&dir).await;
        tokio::fs::rename(&part, &dir).await?;
        self.read_errors.lock().remove(&key);
        if let Some(error) = cut_short {
            tracing::warn!(
                "{} still can't be read to its end ({error}): its seek previews are kept as far as they go",
                path.display()
            );
        }
        tracing::info!(
            "seek previews for {} ({} thumbnails) made in {:.1}s{}",
            path.file_name().map(|n| n.to_string_lossy()).unwrap_or_default(),
            info.count,
            started.elapsed().as_secs_f32(),
            if through_cues { ", read through the cues" } else { "" }
        );
        Ok(info)
    }

    /// The set of the `slots` previews of the video stream `stream` of
    /// `path`, made by `cmd` from its keyframes read through its Cues
    /// ([`PreviewFrames`]) into `part`: FFmpeg's log, or why the whole file
    /// has to be read instead (FFmpeg's failure included: the full pass
    /// tells what of it is the file's). FFmpeg or the read running out of
    /// time is the set's error: the whole file would take longer still.
    #[allow(clippy::too_many_arguments)]
    async fn through_cues(
        &self,
        path: &Path,
        media: &MediaInfo,
        stream: i64,
        interval: i64,
        slots: u32,
        size: u64,
        cmd: Command,
        part: &Path,
    ) -> Result<Result<String, String>, ApiError> {
        let given_up = |why: String| if why == TOOK_TOO_LONG { Err(ApiError::Timeout(why)) } else { Ok(Err(why)) };
        let budget = Arc::new(Budget::new(KEYFRAME_READ_BYTES, run_limit(size)));
        let (file, media, read_budget) = (path.to_owned(), media.clone(), budget.clone());
        let any_keyframe = self.ff.caps.keyframes_alone;
        let frames = match tokio::task::spawn_blocking(move || {
            PreviewFrames::new(&file, &media, stream, interval, slots, any_keyframe, &read_budget)
        })
        .await
        {
            Ok(Ok(frames)) => frames,
            Ok(Err(why)) => return given_up(why),
            Err(e) => return Ok(Err(e.to_string())),
        };
        let keyframes = frames.keyframes();
        // Two pieces wait for FFmpeg at most: a paused one holds the readers up.
        let (pieces, input) = tokio::sync::mpsc::channel(2);
        let (background, runtime) = (self.background.clone(), tokio::runtime::Handle::current());
        let read = tokio::task::spawn_blocking(move || {
            let wait = || {
                let started = std::time::Instant::now();
                runtime.block_on(background.wait());
                started.elapsed()
            };
            let gate = Mutex::new(());
            let aside = |budget: &Budget| step_aside(&gate, || background.held(), wait, budget);
            frames.send(&budget, &aside, |piece| pieces.blocking_send(piece).is_ok())
        });
        let ran = kept_fresh(self.background.run_fed(cmd, run_limit(size), input), KEEP_FRESH, || freshen(part)).await;
        if let Err(ApiError::Timeout(why)) = ran {
            return Err(ApiError::Timeout(why));
        }
        match read.await {
            Err(e) => Ok(Err(e.to_string())),
            Ok(Err(why)) => given_up(why),
            Ok(Ok(())) => {
                Ok(ran.map(|(_, log)| log).map_err(|e| format!("ffmpeg failed on {keyframes} keyframes: {e:?}")))
            }
        }
    }

    /// The least FFmpeg has to decode of `video`, in the film of `duration`
    /// ms at `path`, to show each of its keyframes ([`DECODED`]). Those alone,
    /// but where it may lose an open GOP's
    /// ([`Capabilities::keyframes_alone`](pley_transcoder_api::Capabilities)):
    /// ffprobe, whose decoders are the same, then tries on parts of the film.
    /// Of a film with open GOPs, there or known to have some (`open`), more
    /// than keyframes in any case: those parts may show each while others
    /// wouldn't.
    async fn decoded(
        &self,
        path: &Path,
        video: &MediaStream,
        duration: i64,
        open: bool,
        threads: Option<&str>,
    ) -> &'static str {
        if self.ff.caps.keyframes_alone || !matches!(video.codec.as_str(), "h264" | "hevc") {
            return KEYFRAMES;
        }
        for decoded in DECODED.into_iter().skip(usize::from(open)) {
            let mut cmd = self.ff.probe_command();
            cmd.args(["-v", "error"]);
            if let Some(threads) = threads {
                cmd.args(["-threads", threads]);
            }
            cmd.args(["-skip_frame", decoded, "-select_streams", &video.index.to_string()]);
            cmd.args(["-read_intervals", &tried_parts(duration), "-of", "compact=nk=1"]);
            cmd.args(["-show_entries", "packet=pts,flags:frame=key_frame,pts"]);
            cmd.args(MEDIA_INPUT_OPTIONS).arg(input_arg(path));
            background_priority(&mut cmd);
            // The pass over the file says what is wrong with it.
            let Ok((listed, _)) = self.background.run_limited(cmd, TIMEOUT, LISTED_BYTES).await else { break };
            let listed = String::from_utf8_lossy(&listed);
            if every_keyframe_is_shown(&listed, decoded) {
                tracing::debug!("seek previews for {} skip {decoded} pictures", path.display());
                return decoded;
            }
        }
        // Not an open GOP's: more wouldn't help.
        KEYFRAMES
    }

    /// FFmpeg's command for a set: `filter` over `input`, its sheets written
    /// into `part`. Under a CPU limit, its decoder and filters take
    /// `threads`.
    fn command(&self, input: Input, filter: &str, placebo: bool, threads: Option<&str>, part: &Path) -> Command {
        let mut cmd = self.ff.command();
        cmd.args(["-loglevel", "error"]);
        if let Some(threads) = threads {
            cmd.args(["-filter_threads", threads]);
        }
        if placebo {
            cmd.args(["-init_hw_device", "vulkan=vk", "-filter_hw_device", "vk"]);
        }
        if let Some(threads) = threads {
            // Before the input: the decoder's.
            cmd.args(["-threads", threads]);
        }
        let stream = match input {
            Input::Stream { path, stream, interval, decoded, start } => {
                // Decoding keyframes only is what makes this cheap.
                cmd.args(["-skip_frame", decoded]).args(MEDIA_INPUT_OPTIONS);
                if start.is_some() {
                    cmd.arg("-copyts");
                }
                // Half a slot later, for `previews_filter`.
                cmd.args(["-itsoffset", &format!("{}ms", interval / 2 - start.unwrap_or(0))]);
                // Where a file only says when to decode its pictures (AVI), a
                // keyframe would be shown at the next one's time.
                cmd.args(["-fflags", "+genpts"]).arg("-i").arg(input_arg(path));
                stream
            }
            Input::Keyframes => {
                // Every frame is a keyframe: with the option, Pley's FFmpeg
                // resets its decoder at each (deploy/ffmpeg's patch 1012).
                cmd.args(["-skip_frame", KEYFRAMES]).args(MEDIA_INPUT_OPTIONS).args(["-f", "matroska", "-i", "pipe:0"]);
                0
            }
        };
        cmd.args(["-map", &format!("0:{stream}"), "-an", "-sn", "-dn", "-vf", filter]);
        cmd.args(["-fps_mode", "passthrough", "-c:v", "mjpeg", "-q:v", QUALITY, "-start_number", "0"]);
        cmd.arg(part.join("%d.jpg"));
        background_priority(&mut cmd);
        cmd
    }
}

/// The filter that makes `slots` previews `interval` ms apart with `picture`
/// of a video's keyframes read from `input`. Each slot shows the last keyframe
/// before the middle of its time and the next one's: over the whole file, the
/// keyframes come half a slot late, and `fps` rounds down. Were it to round to
/// the nearest instead, it would drop a last keyframe that comes before its
/// slot: all it knows of the video's end is that keyframe's own. Those read
/// through the Cues come at their slots' own times.
///
/// The last keyframe fills the slots after it: all of them when it was read
/// through the Cues, which list it as the last. A read of the whole file may
/// have been cut short, so it only fills those until the next keyframe would
/// have come ([`KEYFRAMES_APART`]).
fn previews_filter(interval: i64, slots: u32, picture: &str, input: &Input) -> String {
    let (keyframes, copies) = match input {
        Input::Keyframes => ("", -1),
        // The other pictures may lack those they are made from.
        Input::Stream { decoded, .. } if *decoded != KEYFRAMES => ("select=key,", KEYFRAMES_APART / interval + 1),
        Input::Stream { .. } => ("", KEYFRAMES_APART / interval + 1),
    };
    format!(
        "{keyframes}fps=1000/{interval}:start_time=0:round=down:eof_action=pass,\
         tpad=stop={copies}:stop_mode=clone,trim=end_frame={slots},{picture}"
    )
}

/// What a set's FFmpeg reads.
enum Input<'a> {
    /// Video stream `stream` of the file at `path`, whole, for previews
    /// `interval` ms apart, and of it what `decoded` says ([`DECODED`]).
    /// `start`: a Matroska file's ([`matroska_start`]).
    Stream { path: &'a Path, stream: i64, interval: i64, decoded: &'static str, start: Option<i64> },
    /// The keyframes read through its Cues, on its standard input.
    Keyframes,
}

/// When `media` starts (ms), if it is a Matroska file. Told to decode only
/// keyframes, FFmpeg can't always tell when a video in one starts, and takes
/// the sound's start, or 0, for the file's.
fn matroska_start(media: &MediaInfo) -> Option<i64> {
    is_matroska(media).then(|| media.start_ms.unwrap_or(0))
}

/// The parts of a film of `duration` ms that [`Trickplay::decoded`] tries, as
/// ffprobe takes them: 40 s from its start, from a third and from two thirds
/// in, or all of a short one.
fn tried_parts(duration: i64) -> String {
    match duration / 3_000 - 40 {
        apart @ 1.. => format!("%+40,+{apart}%+40,+{apart}%+40"),
        _ => "%+120".into(),
    }
}

/// Whether FFmpeg shows every keyframe when it decodes `decoded` ([`DECODED`]),
/// by what ffprobe then `listed` of a film's parts: each packet flagged as one
/// is among the keyframes shown, at its own time, and those are in order. They
/// may be more, as some files flag only their IDR pictures. Keyframes alone
/// don't do for such a file, or one with open GOPs: these parts may show each
/// while others wouldn't.
fn every_keyframe_is_shown(listed: &str, decoded: &str) -> bool {
    let (mut keyframes, mut shown, mut in_order) = (Vec::new(), Vec::new(), true);
    let (mut last_keyframe, mut last_shown) = (None, None);
    for line in listed.lines() {
        let mut fields = line.trim_end().split('|');
        match (fields.next(), fields.next(), fields.next()) {
            // `K_`: a keyframe that isn't to be dropped once decoded.
            (Some("packet"), Some(time), Some(flags)) if flags.starts_with("K_") => {
                let at = time.parse::<i64>().ok();
                // The next part, which starts there or before where the file
                // has few keyframes to start from.
                if at <= last_keyframe {
                    last_shown = None;
                }
                last_keyframe = at;
                keyframes.push(time);
            }
            (Some("frame"), Some("1"), Some(time)) => {
                let at = time.parse::<i64>().ok();
                in_order &= at > last_shown;
                last_shown = at;
                shown.push(time);
            }
            _ => {}
        }
    }
    // The same ones do in any order: AVI has no times, and MPEG-TS's may jump
    // back.
    let same = !keyframes.is_empty() && keyframes == shown;
    if decoded == KEYFRAMES {
        return same && !has_open_gops(listed);
    }
    same || !keyframes.is_empty() && in_order && keyframes.iter().all(|time| shown.contains(time))
}

/// Whether a picture among the packets that ffprobe `listed` is shown before
/// the keyframe it comes after, as an open GOP's first ones are.
fn has_open_gops(listed: &str) -> bool {
    let mut keyframe = i64::MIN;
    for line in listed.lines() {
        let mut fields = line.trim_end().split('|');
        if let (Some("packet"), Some(Ok(time)), Some(flags)) =
            (fields.next(), fields.next().map(str::parse::<i64>), fields.next())
        {
            if flags.starts_with('K') {
                keyframe = time;
            } else if time < keyframe {
                return true;
            }
        }
    }
    false
}

/// Set ids are file keys plus numbers: nothing that could leave the folder.
fn valid_id(id: &str) -> bool {
    !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

fn read_index(dir: &Path) -> Option<TrickplayInfo> {
    serde_json::from_slice(&std::fs::read(dir.join("index.json")).ok()?).ok()
}

fn count_sheets(dir: &Path) -> u32 {
    (0..).take_while(|n| dir.join(format!("{n}.jpg")).is_file()).count() as u32
}

#[cfg(test)]
mod tests {
    use pley_transcoder_api::{Capabilities, StreamKind};

    use super::*;
    use crate::readable::READ_ERROR;

    #[test]
    fn intervals_scale_with_length() {
        assert_eq!(default_interval_ms(2 * 3_600_000), 10_000);
        assert_eq!(default_interval_ms(45 * 60_000), 7_000);
        assert_eq!(default_interval_ms(20 * 60_000), 3_000);
        assert_eq!(default_interval_ms(60_000), 2_000);
    }

    /// Several sets at once only where a run can be paused: elsewhere a
    /// second would keep reading through every playback start.
    #[tokio::test]
    async fn runs_default_to_five_where_they_can_be_paused() {
        let mut cmd = if cfg!(windows) {
            let mut cmd = Command::new("ping");
            cmd.args(["-n", "30", "127.0.0.1"]);
            cmd
        } else {
            let mut cmd = Command::new("sleep");
            cmd.arg("30");
            cmd
        };
        let mut child = cmd.kill_on_drop(true).stdout(std::process::Stdio::null()).spawn().unwrap();
        let pauses = crate::background::pause(&child, true);
        if pauses {
            assert!(crate::background::pause(&child, false));
        }
        child.kill().await.unwrap();
        assert_eq!(default_runs(), if pauses { 5 } else { 1 });
    }

    #[test]
    fn the_time_limit_grows_with_the_file() {
        assert_eq!(run_limit(0), Duration::from_secs(3600));
        assert_eq!(run_limit(1_000_000_000), Duration::from_secs(3600), "1 GB: an hour");
        assert_eq!(run_limit(70_000_000_000), Duration::from_secs(7000), "a 70 GB remux: nearly 2 hours");
    }

    #[test]
    fn threads_follow_a_cpu_limit() {
        assert_eq!(threads(Some(2.0)).as_deref(), Some("2"));
        assert_eq!(threads(Some(2.5)).as_deref(), Some("3"));
        assert_eq!(threads(Some(0.5)).as_deref(), Some("1"));
        assert_eq!(threads(None), None, "FFmpeg's own counts");
        // Before the input, they are the decoder's; the filters' are global.
        let dir = tempfile::tempdir().unwrap();
        let (trickplay, _, _) = without_ffmpeg(dir.path());
        let args = |threads| {
            let cmd = trickplay.command(
                Input::Stream {
                    path: Path::new("movie.mkv"),
                    stream: 0,
                    interval: 2_000,
                    decoded: KEYFRAMES,
                    start: None,
                },
                "fps=1",
                false,
                threads,
                Path::new("set.part"),
            );
            cmd.as_std().get_args().map(|arg| arg.to_string_lossy().into_owned()).collect::<Vec<_>>().join(" ")
        };
        let limited = args(Some("2"));
        assert!(
            limited.starts_with("-hide_banner -nostdin -loglevel error -filter_threads 2 -threads 2 "),
            "{limited}"
        );
        assert!(limited.contains(" -threads 2 -skip_frame nokey -format_whitelist "), "{limited}");
        assert!(limited.contains(" -itsoffset 1000ms "), "half a slot later: {limited}");
        let free = args(None);
        assert!(!free.contains("threads"), "{free}");
    }

    #[tokio::test]
    async fn probe_failures_that_may_pass_are_not_failures() {
        let rejected = anyhow::Error::from(Rejected("ffprobe failed: Invalid data found".into()));
        assert!(matches!(probe_error(rejected), ApiError::Failed(_)));
        let elapsed = tokio::time::timeout(Duration::ZERO, std::future::pending::<()>()).await.unwrap_err();
        let timed_out = anyhow::Error::from(elapsed).context("ffprobe timed out");
        assert!(matches!(probe_error(timed_out), ApiError::Internal(_)), "a share whose disks sleep");
        // Nor is ffprobe that can't start the file's failure.
        let dir = tempfile::tempdir().unwrap();
        let (trickplay, _, _) = without_ffmpeg(dir.path());
        let unprobed = dir.path().join("unprobed.mkv");
        std::fs::write(&unprobed, b"not probed yet").unwrap();
        let req = TrickplayRequest { path: unprobed.to_string_lossy().into_owned(), ..Default::default() };
        assert!(matches!(trickplay.generate(&req).await, Err(ApiError::Internal(_))));
    }

    #[tokio::test(start_paused = true)]
    async fn kept_fresh_marks_its_folder_while_it_runs() {
        let dir = tempfile::tempdir().unwrap();
        let part = dir.path().join("set.part");
        std::fs::create_dir(&part).unwrap();
        let made = std::fs::metadata(&part).unwrap().modified().unwrap();
        std::thread::sleep(Duration::from_millis(50));
        // A run paused through a long transcode writes nothing...
        let mut marked = 0;
        let paused = kept_fresh(std::future::pending::<()>(), KEEP_FRESH, || {
            marked += 1;
            freshen(&part);
        });
        assert!(tokio::time::timeout(Duration::from_secs(25 * 60), paused).await.is_err());
        // ...but its folder is marked as being written as it starts and every
        // 10 minutes: its time changes, and nothing is left in it.
        assert_eq!(marked, 3);
        assert!(std::fs::metadata(&part).unwrap().modified().unwrap() > made);
        assert_eq!(std::fs::read_dir(&part).unwrap().count(), 0);
    }

    /// Previews without FFmpeg (it isn't there): see [`with_ffmpeg`].
    fn without_ffmpeg(dir: &Path) -> (Arc<Trickplay>, Arc<Background>, TrickplayRequest) {
        with_ffmpeg(dir, dir.join("no-ffmpeg"))
    }

    /// Previews made with `ffmpeg`, one at a time, and a film ffprobe would
    /// have read: the request for it, and the background work it waits for.
    fn with_ffmpeg(dir: &Path, ffmpeg: PathBuf) -> (Arc<Trickplay>, Arc<Background>, TrickplayRequest) {
        with_tools(dir, ffmpeg, dir.join("no-ffprobe"))
    }

    /// [`with_ffmpeg`], and `ffprobe` for files not probed yet.
    fn with_tools(
        dir: &Path,
        ffmpeg: PathBuf,
        ffprobe: PathBuf,
    ) -> (Arc<Trickplay>, Arc<Background>, TrickplayRequest) {
        with_caps(dir, ffmpeg, ffprobe, Capabilities::default())
    }

    /// [`with_tools`], where a start-up test found `caps`.
    fn with_caps(
        dir: &Path,
        ffmpeg: PathBuf,
        ffprobe: PathBuf,
        caps: Capabilities,
    ) -> (Arc<Trickplay>, Arc<Background>, TrickplayRequest) {
        let caps = Capabilities { ffprobe_available: ffprobe.is_file(), ..caps };
        let ff = Arc::new(Ffmpeg { ffmpeg, ffprobe, caps, segment_times_relative: true });
        let prober = Arc::new(Prober::new(ff.clone(), Arc::new(crate::metrics::Metrics::default()), 1));
        let background = Background::new();
        let trickplay =
            Trickplay::new(ff, prober.clone(), background.clone(), dir.join("trickplay"), 1, Arc::default());
        let movie = dir.join("movie.mkv");
        std::fs::write(&movie, b"not really a movie").unwrap();
        probed(&prober, &movie);
        let req = TrickplayRequest { path: movie.to_string_lossy().into_owned(), ..Default::default() };
        (Arc::new(trickplay), background, req)
    }

    /// Takes `movie` for a minute of video, as if ffprobe had read it.
    fn probed(prober: &Prober, movie: &Path) {
        probed_as(prober, movie, "mpeg4");
    }

    /// [`probed`], the video's codec being `codec`.
    fn probed_as(prober: &Prober, movie: &Path, codec: &str) {
        let video = crate::matroska::tests::stream(0, StreamKind::Video, codec);
        prober.remember(movie, MediaInfo { duration_ms: Some(60_000), streams: vec![video], ..Default::default() });
    }

    #[tokio::test(start_paused = true)]
    async fn a_file_is_waited_for_a_minute_at_most_its_turn_included() {
        let dir = tempfile::tempdir().unwrap();
        let (trickplay, _, req) = without_ffmpeg(dir.path());
        // Every look is taken by files that don't answer.
        let _taken = trickplay.looks.clone().acquire_many_owned(LOOKS_AT_ONCE as u32).await.unwrap();
        let asked = tokio::time::Instant::now();
        assert!(matches!(trickplay.generate(&req).await, Err(ApiError::NotFound(_))));
        assert!(asked.elapsed() >= FILE_LOOK);
    }

    #[tokio::test]
    async fn failed_generations_leave_no_lock_behind() {
        let dir = tempfile::tempdir().unwrap();
        let (trickplay, _, req) = without_ffmpeg(dir.path());
        // FFmpeg isn't there: the set isn't made, and its lock goes.
        assert!(trickplay.generate(&req).await.is_err());
        assert!(trickplay.locks.lock().is_empty());
    }

    #[tokio::test]
    async fn a_sets_folder_is_made_once_it_may_run() {
        let dir = tempfile::tempdir().unwrap();
        let (trickplay, background, req) = without_ffmpeg(dir.path());
        let folders = || std::fs::read_dir(dir.path().join("trickplay")).unwrap().count();
        // A playback starts: the set has its turn, but waits, and has no
        // folder yet that would look abandoned were the wait long.
        let starting = background.start();
        let run = tokio::spawn({
            let trickplay = trickplay.clone();
            async move { trickplay.generate(&req).await }
        });
        tokio::time::sleep(Duration::from_millis(200)).await;
        assert_eq!((trickplay.running(), folders()), (1, 0));
        // Then it runs: FFmpeg isn't there, so the set isn't made, and
        // neither its folder nor its lock stays.
        drop(starting);
        assert!(run.await.unwrap().is_err());
        assert_eq!((trickplay.running(), folders()), (0, 0));
        assert!(trickplay.locks.lock().is_empty());
    }

    /// A stand-in for FFmpeg in `dir`, for one set at a time: it writes a
    /// sheet, says that its input couldn't be read on, and exits as if all
    /// were well. Once there is a file `readable` in `dir`, it writes two and
    /// says nothing.
    fn cut_short(dir: &Path) -> PathBuf {
        let (sets, readable) = (dir.join("trickplay"), dir.join("readable"));
        let (sets, readable) = (sets.display(), readable.display());
        let log = "[in#0/matroska,webm @ 0x5580] Error during demuxing: Input/output error";
        crate::testing::program(
            dir,
            &format!(
                "for set in '{sets}'/*.part; do\n\
                 echo sheet > \"$set/0.jpg\"\n\
                 if [ -e '{readable}' ]; then echo sheet > \"$set/1.jpg\"; else echo '{log}' >&2; fi\n\
                 done"
            ),
            &format!(
                "for /d %%s in (\"{sets}\\*.part\") do (\n\
                 echo sheet> \"%%s\\0.jpg\"\n\
                 if exist \"{readable}\" (echo sheet> \"%%s\\1.jpg\") else (echo {log}>&2)\n\
                 )\n\
                 exit /b 0"
            ),
        )
    }

    /// Whether the set `req` asks for was given up for a read error, to be
    /// asked for again, with nothing of it left behind, its file's probe
    /// included (the file is probed again for the next time).
    async fn given_up(trickplay: &Trickplay, req: &TrickplayRequest) -> bool {
        let made = trickplay.generate(req).await;
        let folders = std::fs::read_dir(&trickplay.dir).unwrap().count();
        let movie = Path::new(&req.path);
        let clean = (trickplay.running(), folders) == (0, 0)
            && trickplay.locks.lock().is_empty()
            && trickplay.prober.probe(movie).await.is_err();
        probed(&trickplay.prober, movie);
        matches!(&made, Err(ApiError::Internal(err)) if err.to_string().contains(READ_ERROR)) && clean
    }

    /// Time goes on by [`READ_ERRORS_APART`].
    async fn later() {
        tokio::time::pause();
        tokio::time::advance(READ_ERRORS_APART).await;
        tokio::time::resume();
    }

    #[tokio::test]
    async fn a_set_a_read_error_cuts_short_is_kept_only_the_third_time() {
        let dir = crate::testing::tempdir();
        let (trickplay, _, req) = with_ffmpeg(dir.path(), cut_short(dir.path()));
        assert!(given_up(&trickplay, &req).await);
        later().await;
        assert!(given_up(&trickplay, &req).await);
        // The file can't be read, now as then: what was made of it is kept.
        later().await;
        let info = trickplay.generate(&req).await.unwrap();
        assert_eq!((info.sheets, info.count), (1, 30));
        assert!(trickplay.sheet_path(&info.id, 0).is_some());
        assert_eq!(std::fs::read_dir(&trickplay.dir).unwrap().count(), 1);
        assert!(trickplay.read_errors.lock().is_empty());
    }

    #[tokio::test]
    async fn a_set_is_made_whole_once_its_file_can_be_read() {
        let dir = crate::testing::tempdir();
        let (trickplay, _, req) = with_ffmpeg(dir.path(), cut_short(dir.path()));
        assert!(given_up(&trickplay, &req).await);
        std::fs::write(dir.path().join("readable"), b"").unwrap();
        // Not read again at once, however often it is asked for.
        for _ in 0..3 {
            assert!(matches!(trickplay.generate(&req).await, Err(ApiError::Internal(_))));
            assert_eq!(std::fs::read_dir(&trickplay.dir).unwrap().count(), 0);
        }
        later().await;
        assert_eq!(trickplay.generate(&req).await.unwrap().sheets, 2);
        assert!(trickplay.read_errors.lock().is_empty(), "the next read error is a first one");
    }

    /// A stand-in for FFmpeg and ffprobe in `dir` that fails on the film
    /// there. Once there is a file `drops` in `dir`, the film goes away
    /// (`away.mkv`) while it is read.
    fn failing(dir: &Path) -> PathBuf {
        let [drops, movie, away] = ["drops", "movie.mkv", "away.mkv"].map(|name| dir.join(name).display().to_string());
        let log = "Error opening input files: Input/output error";
        crate::testing::program(
            dir,
            &format!("if [ -e '{drops}' ]; then mv '{movie}' '{away}'; fi\necho '{log}' >&2\nexit 1"),
            &format!("if exist \"{drops}\" move \"{movie}\" \"{away}\">nul\necho {log}>&2\nexit /b 1"),
        )
    }

    /// FFmpeg and ffprobe fail alike on a damaged file and on one whose share
    /// drops: only the first is the file's failure.
    #[tokio::test]
    async fn a_failure_is_the_files_own_only_if_it_can_be_read() {
        let dir = crate::testing::tempdir();
        let tool = failing(dir.path());
        let (trickplay, _, req) = with_tools(dir.path(), tool.clone(), tool);
        let [drops, movie, away] = ["drops", "movie.mkv", "away.mkv"].map(|name| dir.path().join(name));
        let key = file_key(&movie).unwrap();
        for failing in ["ffmpeg", "ffprobe"] {
            if failing == "ffprobe" {
                trickplay.prober.forget(&key);
            }
            let damaged = trickplay.generate(&req).await;
            assert!(matches!(damaged, Err(ApiError::Failed(_))), "{failing}: {damaged:?}");
            // Asked for again, it is read again at once: nothing kept it from
            // being read.
            std::fs::write(&drops, b"").unwrap();
            let dropped = trickplay.generate(&req).await;
            let unread =
                matches!(&dropped, Err(ApiError::Internal(err)) if err.to_string().contains("couldn't be read"));
            assert!(unread, "{failing}: {dropped:?}");
            assert_eq!(std::fs::read_dir(&trickplay.dir).unwrap().count(), 0);
            // The share is back. The film isn't read again at once, and is
            // probed again when it is.
            std::fs::remove_file(&drops).unwrap();
            std::fs::rename(&away, &movie).unwrap();
            assert_eq!(file_key(&movie).unwrap(), key);
            assert!(matches!(trickplay.generate(&req).await, Err(ApiError::Internal(_))), "{failing}");
            assert!(trickplay.prober.probe(&movie).await.is_err(), "{failing}");
            // No set was cut short: none is kept for it sooner.
            assert_eq!(trickplay.read_errors.lock()[&key].count, 0);
            probed(&trickplay.prober, &movie);
            later().await;
        }
    }

    /// Serves `served` as a file of `len` bytes, once: its address. With
    /// less than `len`, the connection is cut there.
    async fn serve_once(served: Vec<u8>, len: usize) -> String {
        use tokio::io::{AsyncReadExt, AsyncWriteExt};
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let address = format!("http://{}/movie.mkv", listener.local_addr().unwrap());
        tokio::spawn(async move {
            let (mut stream, _) = listener.accept().await.unwrap();
            drop(listener);
            let mut asked = Vec::new();
            while !asked.ends_with(b"\r\n\r\n") {
                asked.push(stream.read_u8().await.unwrap());
            }
            let head = format!("HTTP/1.1 200 OK\r\nContent-Length: {len}\r\nConnection: close\r\n\r\n");
            stream.write_all(head.as_bytes()).await.unwrap();
            let _ = stream.write_all(&served).await;
            let _ = stream.shutdown().await;
        });
        address
    }

    /// A minute of film FFmpeg writes in Matroska at `dir/name`, a keyframe
    /// every `keyframes` frames (10 a second).
    fn film(dir: &Path, name: &str, keyframes: u32) -> PathBuf {
        let movie = dir.join(name);
        let made = std::process::Command::new("ffmpeg")
            .args(["-v", "error", "-f", "lavfi", "-i", "testsrc2=duration=60:size=320x180:rate=10"])
            .args(["-c:v", "mpeg4", "-g", &keyframes.to_string(), "-q:v", "2"])
            .arg(&movie)
            .status()
            .unwrap();
        assert!(made.success());
        movie
    }

    /// The 30 previews, one every 2 s, of the film at `movie`, made by
    /// `trickplay` through its Cues, or why they weren't.
    async fn through_cues(trickplay: &Trickplay, movie: &Path) -> Result<Vec<Vec<u8>>, String> {
        let part = tempfile::tempdir().unwrap();
        let filter = previews_filter(2_000, 30, "scale=96:54", &Input::Keyframes);
        let cmd = trickplay.command(Input::Keyframes, &filter, false, Some("1"), part.path());
        let media = trickplay.prober.probe(movie).await.unwrap();
        trickplay.through_cues(movie, &media, 0, 2_000, 30, 0, cmd, part.path()).await.unwrap()?;
        Ok(pictures(part.path()))
    }

    /// The same made from the whole file.
    async fn over_the_file(trickplay: &Trickplay, background: &Background, movie: &Path) -> Vec<Vec<u8>> {
        let part = tempfile::tempdir().unwrap();
        let media = trickplay.prober.probe(movie).await.unwrap();
        let decoded = trickplay.decoded(movie, media.video().unwrap(), 60_000, false, Some("1")).await;
        let input = Input::Stream { path: movie, stream: 0, interval: 2_000, decoded, start: matroska_start(&media) };
        let filter = previews_filter(2_000, 30, "scale=96:54", &input);
        let cmd = trickplay.command(input, &filter, false, Some("1"), part.path());
        background.run(cmd, TIMEOUT).await.unwrap();
        pictures(part.path())
    }

    /// What they should be of a film whose keyframes are `apart` ms apart:
    /// each the last keyframe before its middle, every frame decoded.
    async fn expected(trickplay: &Trickplay, background: &Background, movie: &Path, apart: i64) -> Vec<Vec<u8>> {
        let part = tempfile::tempdir().unwrap();
        let mut cmd = trickplay.ff.command();
        cmd.args(["-loglevel", "error", "-i"]).arg(movie).args(["-vf", "select=key,scale=96:54"]);
        cmd.args(["-fps_mode", "passthrough", "-c:v", "mjpeg", "-q:v", QUALITY, "-start_number", "0"]);
        cmd.arg(part.path().join("%d.jpg"));
        background.run(cmd, TIMEOUT).await.unwrap();
        let keyframes = pictures(part.path());
        assert_eq!(keyframes.len() as i64, (60_000 + apart - 1) / apart);
        (0..30).map(|slot| keyframes[((slot * 2_000 + 999) / apart) as usize].clone()).collect()
    }

    /// The pictures `0.jpg`, `1.jpg`... of `dir`.
    fn pictures(dir: &Path) -> Vec<Vec<u8>> {
        (0..count_sheets(dir)).map(|n| std::fs::read(dir.join(format!("{n}.jpg"))).unwrap()).collect()
    }

    /// Which of the `made` previews aren't the `right` ones.
    fn wrong(made: &[Vec<u8>], right: &[Vec<u8>]) -> Vec<usize> {
        assert_eq!(made.len(), right.len());
        (0..made.len()).filter(|&n| made[n] != right[n]).collect()
    }

    /// Read through the Cues, a film's previews are those a pass over the
    /// whole file makes: the same keyframes, in the same slots.
    #[tokio::test]
    async fn a_matroska_films_previews_are_read_through_its_cues() {
        if !crate::testing::has_ffmpeg() {
            return;
        }
        let dir = crate::testing::tempdir();
        let (trickplay, background, _) = with_ffmpeg(dir.path(), "ffmpeg".into());
        // A keyframe every 2 s, as the slots are.
        let movie = film(dir.path(), "cued.mkv", 20);
        probed(&trickplay.prober, &movie);
        let right = expected(&trickplay, &background, &movie, 2_000).await;
        assert_eq!(wrong(&through_cues(&trickplay, &movie).await.unwrap(), &right), [0; 0]);
        assert_eq!(wrong(&over_the_file(&trickplay, &background, &movie).await, &right), [0; 0]);
    }

    /// The previews after a film's last keyframe show it: 57.5 s in, nearer
    /// the last preview's time than the one before, though the film's
    /// keyframes end before that time, and 50 s in, for the last five.
    #[tokio::test]
    async fn the_last_keyframe_is_shown_to_the_end() {
        if !crate::testing::has_ffmpeg() {
            return;
        }
        let dir = crate::testing::tempdir();
        let (trickplay, background, _) = with_ffmpeg(dir.path(), "ffmpeg".into());
        for (keyframes, cued) in [(25, true), (100, false)] {
            let movie = film(dir.path(), &format!("{keyframes}.mkv"), keyframes);
            probed(&trickplay.prober, &movie);
            let right = expected(&trickplay, &background, &movie, i64::from(keyframes) * 100).await;
            assert_eq!(wrong(&over_the_file(&trickplay, &background, &movie).await, &right), [0; 0], "{keyframes}");
            if cued {
                assert_eq!(wrong(&through_cues(&trickplay, &movie).await.unwrap(), &right), [0; 0], "{keyframes}");
            }
        }
    }

    /// Over a whole file, each keyframe is shown at its own time where FFmpeg
    /// can't tell when the film starts (H.264 without B pictures in Matroska,
    /// 30 s in), and where the file only says when to decode it (AVI).
    #[tokio::test]
    async fn a_pass_over_the_file_shows_keyframes_at_their_times() {
        let films = [
            ("late.mkv", "libx264", "matroska,webm", 30_000, ["-bf", "0", "-output_ts_offset", "30"]),
            ("decoding.avi", "mpeg4", "avi", 0, ["-bf", "2", "-q:v", "2"]),
        ];
        for (name, encoder, format, start, more) in films {
            if !crate::testing::has_encoder(encoder) {
                continue;
            }
            let dir = crate::testing::tempdir();
            let (trickplay, background, _) = with_ffmpeg(dir.path(), "ffmpeg".into());
            let movie = dir.path().join(name);
            let made = std::process::Command::new("ffmpeg")
                .args(["-v", "error", "-f", "lavfi", "-i", "testsrc2=duration=60:size=320x180:rate=10"])
                .args(["-c:v", encoder, "-g", "600", "-force_key_frames", "expr:gte(t,n_forced*2.4)"])
                .args(more)
                .arg(&movie)
                .status()
                .unwrap();
            assert!(made.success());
            let media = MediaInfo {
                format_name: Some(format.into()),
                start_ms: Some(start),
                duration_ms: Some(60_000),
                streams: vec![crate::matroska::tests::stream(0, StreamKind::Video, "h264")],
                ..Default::default()
            };
            trickplay.prober.remember(&movie, media);
            let right = expected(&trickplay, &background, &movie, 2_400).await;
            assert_eq!(wrong(&over_the_file(&trickplay, &background, &movie).await, &right), [0; 0], "{name}");
        }
    }

    /// Every keyframe of an open-GOP film makes its previews. 63 frames
    /// apart, with 6-bit orders (POC), a decoder that doesn't reset at each
    /// loses some: where FFmpeg's doesn't (without Pley's patch 1012,
    /// deploy/ffmpeg), as the start-up test finds, such a film is left to a
    /// pass over the whole file, which decodes more than its keyframes, and
    /// one with closed GOPs still isn't.
    #[tokio::test]
    async fn open_gop_keyframes_each_make_their_previews() {
        let encoders = [
            ("libx264", "-x264-params", "keyint=63:min-keyint=63:scenecut=0:open-gop=1:bframes=3"),
            (
                "libx265",
                "-x265-params",
                "log-level=error:keyint=63:min-keyint=63:scenecut=0:open-gop=1:bframes=3:log2-max-poc-lsb=6",
            ),
        ];
        for (encoder, params, open_gop) in encoders {
            if !crate::testing::has_encoder(encoder) {
                continue;
            }
            let codec = if encoder == "libx264" { "h264" } else { "hevc" };
            let dir = crate::testing::tempdir();
            let film = |name: &str, params_of: &str| {
                let movie = dir.path().join(name);
                let made = std::process::Command::new("ffmpeg")
                    .args(["-v", "error", "-f", "lavfi", "-i", "testsrc2=duration=60:size=320x180:rate=30"])
                    .args(["-c:v", encoder, params, params_of])
                    .arg(&movie)
                    .status()
                    .unwrap();
                assert!(made.success());
                movie
            };
            let (open, closed) = (film("open.mkv", open_gop), film("closed.mkv", &open_gop.replace("gop=1", "gop=0")));
            let keyframes_alone = crate::ffmpeg::test_keyframes_alone(Path::new("ffmpeg")).await;
            assert_eq!(keyframes_alone, decodes_keyframes_alone(&open), "{encoder}: the start-up test");

            let films = [(&open, keyframes_alone), (&open, false), (&closed, keyframes_alone), (&closed, false)];
            for (movie, keyframes_alone) in films {
                let caps = Capabilities { keyframes_alone, ..Default::default() };
                let (trickplay, background, _) = with_caps(dir.path(), "ffmpeg".into(), "ffprobe".into(), caps);
                probed_as(&trickplay.prober, movie, codec);
                let right = expected(&trickplay, &background, movie, 2_100).await;
                let whole = over_the_file(&trickplay, &background, movie).await;
                assert_eq!(wrong(&whole, &right), [0; 0], "{encoder}, {}", movie.display());
                let media = trickplay.prober.probe(movie).await.unwrap();
                let video = media.video().unwrap();
                let decoded = trickplay.decoded(movie, video, 60_000, false, Some("1")).await;
                let cued = through_cues(&trickplay, movie).await;
                let alone = keyframes_alone || movie == &closed;
                assert_eq!(decoded == KEYFRAMES, alone, "{encoder}, {}: {decoded}", movie.display());
                if !keyframes_alone {
                    let decoded = trickplay.decoded(movie, video, 60_000, true, Some("1")).await;
                    assert_ne!(decoded, KEYFRAMES, "{encoder}, {}: known to have open GOPs", movie.display());
                }
                if alone {
                    assert_eq!(wrong(&cued.unwrap(), &right), [0; 0], "{encoder}, {}", movie.display());
                } else {
                    assert_eq!(cued.unwrap_err(), OPEN_GOP, "{encoder}");
                }
            }
        }
    }

    /// More than a film's keyframes is decoded only where that shows more of
    /// them.
    #[test]
    fn keyframes_not_shown_are_told_from_ffprobes_list() {
        let list = |frames: &str| format!("packet|0|K__\npacket|40|___\npacket|2000|K__\r\npacket|4000|K_C\n{frames}");
        for decoded in DECODED {
            let shown = |listed: &str| every_keyframe_is_shown(listed, decoded);
            assert!(shown(&list("frame|1|0\nframe|1|2000\nframe|0|2040\nframe|1|4000\n")));
            assert!(!shown(&list("frame|1|0\nframe|1|4000\n")), "one lost");
            assert!(!shown(&list("frame|1|0\nframe|1|4000\nframe|1|2000\n")), "two swapped");
            assert!(!shown(&list("frame|1|0\nframe|1|0\nframe|1|4000\n")), "one shown twice");
            assert!(!shown(""), "nothing listed");
            // One before the film's start (an MP4's edit list) isn't shown.
            assert!(shown("packet|-2000|KD_\npacket|0|K__\nframe|1|0\n"));
            assert!(shown("packet|N/A|K__\nframe|1|N/A\n"), "without times");
            assert!(!shown("packet|N/A|K__\npacket|N/A|K__\nframe|1|N/A\n"), "one lost, without times");
            assert!(shown("packet|9000|K__\npacket|0|K__\nframe|1|9000\nframe|1|0\n"), "a jump back");

            // Of a file that flags one keyframe, each part starts there. More
            // are shown, but where only keyframes are decoded, others may not.
            let part = "packet|0|K__\npacket|2000|___\nframe|1|0\nframe|1|2000\n";
            assert_eq!(shown(&part.repeat(3)), decoded != KEYFRAMES);
            assert!(!shown("packet|0|K__\nframe|1|0\nframe|1|4000\nframe|1|2000\n"), "not in order");
            let open = "packet|0|K__\npacket|2000|K__\npacket|1960|___\nframe|1|0\nframe|1|2000\n";
            assert_eq!(shown(open), decoded != KEYFRAMES, "open GOPs");
        }

        // An open GOP's first pictures come after its keyframe, to be shown
        // before it; a closed one's don't.
        assert!(has_open_gops("packet|0|K__\npacket|40|___\npacket|2000|K__\npacket|1960|___\r\n"));
        assert!(!has_open_gops("packet|0|K__\npacket|80|___\npacket|40|___\npacket|2000|K__\nframe|1|0\n"));
        assert!(!has_open_gops("packet|N/A|K__\npacket|N/A|___\n") && !has_open_gops(""));

        assert_eq!(tried_parts(90_000), "%+120");
        assert_eq!(tried_parts(7_200_000), "%+40,+2360%+40,+2360%+40");
    }

    /// Whether FFmpeg, given only `movie`'s keyframes (`-skip_frame nokey`),
    /// decodes each of them.
    fn decodes_keyframes_alone(movie: &Path) -> bool {
        let shown = |args: &[&str]| {
            let out = std::process::Command::new("ffprobe").args(["-v", "error"]).args(args).arg(movie).output();
            String::from_utf8_lossy(&out.unwrap().stdout).into_owned()
        };
        let packets = shown(&["-show_entries", "packet=flags", "-of", "csv=p=0"]);
        let keyframes = packets.lines().filter(|flags| flags.starts_with('K')).count();
        let decoded = shown(&["-skip_frame", "nokey", "-show_entries", "frame=pts", "-of", "csv=p=0"]).lines().count();
        keyframes > 0 && decoded == keyframes
    }

    /// Keyframes 10 s apart, for previews every 2 s: the whole file is read,
    /// as reading only those would make previews repeat.
    #[tokio::test]
    async fn too_few_keyframes_are_left_to_a_pass_over_the_file() {
        if !crate::testing::has_ffmpeg() {
            return;
        }
        let dir = crate::testing::tempdir();
        let (trickplay, _, _) = with_ffmpeg(dir.path(), "ffmpeg".into());
        let movie = film(dir.path(), "sparse.mkv", 100);
        probed(&trickplay.prober, &movie);
        let why = through_cues(&trickplay, &movie).await.unwrap_err();
        assert_eq!(why, "the cues list 6 keyframes for 30 previews");
    }

    /// How long a local Matroska file's previews take through its Cues and
    /// over the whole file, each read from the disk rather than the page
    /// cache, and how many sheets come out the same:
    /// `PLEY_TEST_MKV=<file> cargo test -p pley-transcoder cue_previews_match_ffmpeg -- --ignored --nocapture`
    #[tokio::test]
    #[ignore]
    async fn cue_previews_match_ffmpeg() {
        let path = PathBuf::from(std::env::var("PLEY_TEST_MKV").expect("set PLEY_TEST_MKV"));
        let dir = tempfile::tempdir().unwrap();
        let keyframes_alone = crate::ffmpeg::test_keyframes_alone(Path::new("ffmpeg")).await;
        let caps =
            Capabilities { ffmpeg_available: true, ffprobe_available: true, keyframes_alone, ..Default::default() };
        let ff =
            Arc::new(Ffmpeg { ffmpeg: "ffmpeg".into(), ffprobe: "ffprobe".into(), caps, segment_times_relative: true });
        let prober = Arc::new(Prober::new(ff.clone(), Arc::new(crate::metrics::Metrics::default()), 1));
        let background = Background::new();
        let trickplay = Trickplay::new(ff, prober.clone(), background.clone(), dir.path().into(), 1, Arc::default());
        let media = prober.probe(&path).await.expect("ffprobe reads it");
        let video = media.video().expect("it has video");
        let duration = media.duration_ms.expect("its length is known");
        let interval = default_interval_ms(duration);
        let slots = ((duration + interval - 1) / interval) as u32;
        let size = std::fs::metadata(&path).unwrap().len();
        let picture = format!("scale=320:-2:flags=bilinear,tile={COLUMNS}x{ROWS}");
        let (cued, whole) = (dir.path().join("cues.part"), dir.path().join("whole.part"));
        std::fs::create_dir(&cued).unwrap();
        std::fs::create_dir(&whole).unwrap();

        evict(&path);
        let started = std::time::Instant::now();
        let filter = previews_filter(interval, slots, &picture, &Input::Keyframes);
        let cmd = trickplay.command(Input::Keyframes, &filter, false, None, &cued);
        let read = trickplay.through_cues(&path, &media, video.index, interval, slots, size, cmd, &cued).await;
        read.unwrap().expect("the cues list the keyframes");
        println!("{slots} previews through the cues in {:?}", started.elapsed());
        evict(&path);
        let started = std::time::Instant::now();
        let decoded = trickplay.decoded(&path, video, duration, false, None).await;
        let start = matroska_start(&media);
        let input = Input::Stream { path: &path, stream: video.index, interval, decoded, start };
        let filter = previews_filter(interval, slots, &picture, &input);
        let cmd = trickplay.command(input, &filter, false, None, &whole);
        background.run(cmd, run_limit(size)).await.expect("ffmpeg makes them");
        println!("{slots} previews over the whole file in {:?}", started.elapsed());
        let sheets = count_sheets(&whole);
        let same = (0..sheets).filter(|n| {
            std::fs::read(cued.join(format!("{n}.jpg"))).ok() == std::fs::read(whole.join(format!("{n}.jpg"))).ok()
        });
        println!("{} of {sheets} sheets the same ({} through the cues)", same.count(), count_sheets(&cued));
    }

    /// Drops `path` from the page cache (GNU dd), so that it is read from its
    /// disk. Through a FUSE mount such as mergerfs it may not: give the file's
    /// own path.
    fn evict(path: &Path) {
        let dropped = std::process::Command::new("dd")
            .arg(format!("if={}", path.display()))
            .args(["iflag=nocache", "count=0", "status=none"])
            .status();
        assert!(dropped.is_ok_and(|status| status.success()), "dd couldn't drop {} from the cache", path.display());
    }

    /// FFmpeg's own words, for a file whose reading fails part way (served
    /// over a connection that is cut, the same on every system) and for one
    /// that ends there: it exits as if all were well either way.
    #[tokio::test]
    async fn ffmpeg_says_when_it_could_not_read_a_file_on() {
        if !crate::testing::has_ffmpeg() {
            return;
        }
        let dir = crate::testing::tempdir();
        let movie = dir.path().join("whole.mkv");
        let made = std::process::Command::new("ffmpeg")
            .args(["-v", "error", "-f", "lavfi", "-i", "testsrc2=duration=60:size=320x180:rate=10"])
            .args(["-c:v", "mpeg4", "-g", "10", "-q:v", "2"])
            .arg(&movie)
            .status()
            .unwrap();
        assert!(made.success());
        let movie = std::fs::read(&movie).unwrap();
        let (start, len) = (movie[..movie.len() * 4 / 10].to_vec(), movie.len());
        let ended = dir.path().join("ended.mkv");
        std::fs::write(&ended, &start).unwrap();
        let (unread, served) = (serve_once(start, len).await, serve_once(movie, len).await);

        let (trickplay, background, _) = with_ffmpeg(dir.path(), "ffmpeg".into());
        let set = dir.path().join("set.part");
        // Which has all its sheets, and which is said to be cut short.
        let runs = [(Path::new(&unread), false, true), (Path::new(&served), true, false), (&ended, false, false)];
        for (path, whole, cut_short) in runs {
            std::fs::create_dir(&set).unwrap();
            let input = Input::Stream { path, stream: 0, interval: 2_000, decoded: KEYFRAMES, start: None };
            let cmd = trickplay.command(input, "fps=1/2,scale=96:54,tile=2x2", false, Some("1"), &set);
            let (_, log) = background.run(cmd, TIMEOUT).await.unwrap();
            assert_eq!(read_error(&log).is_some(), cut_short, "{}: {log}", path.display());
            let sheets = count_sheets(&set);
            assert!(if whole { sheets == 8 } else { (1..8).contains(&sheets) }, "{}: {sheets}, {log}", path.display());
            std::fs::remove_dir_all(&set).unwrap();
        }
    }
}
