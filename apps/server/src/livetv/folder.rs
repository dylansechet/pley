//! Whether a folder takes recordings ([`check`]): the recordings folder an
//! administrator picks in Settings → Live TV → Recording, or the one Pley
//! uses when none is picked (`recordings` in its data folder).
//!
//! What is refused is refused before anything is written: a relative path,
//! a system folder, Pley's own data folder (or one inside or above it, told
//! by identity on Unix so that a link, another case or the same folder bound
//! twice into a container doesn't hide it) other than the recordings folder
//! it has there, any other path in a container that is on no mount (it would
//! be lost with the container), and a folder inside or above a library's folder
//! (the library would show recordings that only Live TV is to show). Then a
//! small file is written, made safe on disk and deleted, in the work folder
//! recordings use, or in a hidden folder of the check's own before there is
//! one. A folder that doesn't exist yet isn't made: one whose parent takes
//! files is said to be made when it is saved.

use std::fs::OpenOptions;
use std::io::{self, Write};
use std::path::{Component, Path, PathBuf};

use serde::Serialize;

use super::paths::{self, TEMP_DIR};

/// The longest path taken, in bytes.
const MAX_PATH: usize = 1024;
/// What the probe writes: enough to meet a quota.
const PROBE_BYTES: usize = 4096;

/// What [`check`] found.
#[derive(Debug, Clone, Default, Serialize, PartialEq)]
pub struct FolderCheck {
    pub path: String,
    pub exists: bool,
    /// It doesn't exist, and is made when saved: its parent takes files.
    pub will_create: bool,
    pub writable: bool,
    pub free_bytes: Option<u64>,
    pub total_bytes: Option<u64>,
    /// It's in Pley's data folder (Pley's own recordings folder, unless the
    /// configuration puts that elsewhere): backups of the data folder take it.
    pub in_data_folder: bool,
    /// Why it doesn't take recordings: `not_absolute`, `too_long`,
    /// `missing`, `not_a_folder`, `system_folder`, `in_data_folder`,
    /// `not_mounted`, `library_folder`, `read_only`, `denied`, `no_space` or
    /// `write_failed`.
    pub problem: Option<&'static str>,
    /// How this server runs, when the problem is one its setup decides:
    /// `docker`, `unraid`, `systemd`, `synology` or `windows`.
    pub hint: Option<&'static str>,
}

/// What a check looks at besides the folder.
pub struct Context<'a> {
    /// Pley's own folders: its data folder and its transcoder's.
    pub protected: &'a [PathBuf],
    /// The folder recordings go in when none is picked, taken though it is
    /// in Pley's data folder.
    pub own: Option<&'a Path>,
    /// Every library's folders: recordings stay out of them.
    pub libraries: &'a [PathBuf],
    /// In a container: the folders mounted into it, but for Pley's data
    /// folder ([`crate::folders::mounts`]).
    pub mounts: Option<&'a [String]>,
}

/// Whether `raw` takes recordings: see the module.
pub fn check(raw: &str, cx: &Context<'_>) -> FolderCheck {
    let raw = raw.trim();
    let mut out = FolderCheck { path: raw.to_owned(), ..FolderCheck::default() };
    // A folder refused says no more than why.
    let refuse = |mut out: FolderCheck, problem| {
        out.problem = Some(problem);
        out.exists = false;
        out
    };
    let path = Path::new(raw);
    if raw.is_empty() || !path.is_absolute() || path.components().any(|c| matches!(c, Component::ParentDir)) {
        return refuse(out, "not_absolute");
    }
    if raw.len() > MAX_PATH {
        return refuse(out, "too_long");
    }
    // The nearest folder there, and what is to be made below it.
    let mut there = path.to_path_buf();
    let mut below: Vec<std::ffi::OsString> = Vec::new();
    while std::fs::symlink_metadata(&there).is_err() {
        let Some(name) = there.file_name().map(ToOwned::to_owned) else { break };
        below.push(name);
        if !there.pop() {
            break;
        }
    }
    let Ok(real_there) = there.canonicalize() else {
        return refuse(out, "missing");
    };
    let real = below.iter().rev().fold(real_there.clone(), |p, name| p.join(name));
    out.exists = below.is_empty();
    // As given and as it really is (`/etc` is `/private/etc` on macOS).
    if system_folder(path) || system_folder(&real) {
        return refuse(out, "system_folder");
    }
    // Pley's own recordings folder, or a folder in it; never one that holds
    // the rest of the data folder.
    let own = cx.own.map(real_path).filter(|own| !cx.protected.iter().any(|p| real_path(p).starts_with(own)));
    let own = own.is_some_and(|own| real.starts_with(own));
    if !own && cx.protected.iter().any(|p| overlaps(&real_there, below.is_empty(), p)) {
        return refuse(out, "in_data_folder");
    }
    // The mounts leave the data folder's out: a folder in it is as safe as
    // Pley's database.
    let in_data_folder = own && cx.protected.iter().any(|p| real.starts_with(real_path(p)));
    if let Some(mounts) = cx.mounts.filter(|_| !in_data_folder)
        && !mounts.iter().any(|m| real.starts_with(Path::new(m).canonicalize().unwrap_or_else(|_| m.into())))
    {
        return refuse(out, "not_mounted");
    }
    if cx.libraries.iter().any(|f| {
        let f = real_path(f);
        real.starts_with(&f) || f.starts_with(&real)
    }) {
        return refuse(out, "library_folder");
    }
    if out.exists && !real.is_dir() {
        return refuse(out, "not_a_folder");
    }
    if !real_there.is_dir() {
        return refuse(out, "missing");
    }
    // One that can't be made says so now, not once it is saved.
    if !below.iter().all(|name| name_allowed(name)) {
        return refuse(out, "write_failed");
    }
    // Only the folder itself, or its parent when it is to be made, is
    // written in: the work folder of recordings, or a hidden probe.
    let probed = if out.exists { probe_in_work_folder(&real) } else { probe(&real_there) };
    if let Ok((free, total)) = paths::disk_space(&real_there) {
        out.free_bytes = Some(free);
        out.total_bytes = (total > 0).then_some(total);
    }
    match probed {
        Ok(()) => {
            out.writable = true;
            out.will_create = !out.exists;
            out
        }
        Err(err) => refuse(out, problem_of(&err)),
    }
}

/// `path` as it really is: its nearest folder there resolved (links, case,
/// `/private` on macOS), and what isn't there yet below it as named.
pub fn real_path(path: &Path) -> PathBuf {
    let mut there = path.to_path_buf();
    let mut below: Vec<std::ffi::OsString> = Vec::new();
    loop {
        if let Ok(real) = there.canonicalize() {
            return below.iter().rev().fold(real, |p, name| p.join(name));
        }
        let Some(name) = there.file_name().map(ToOwned::to_owned) else { return path.to_path_buf() };
        below.push(name);
        if !there.pop() {
            return path.to_path_buf();
        }
    }
}

/// Whether folders `a` and `b` are one, or one is inside the other, as
/// they really are ([`real_path`]).
pub fn overlap(a: &Path, b: &Path) -> bool {
    let (a, b) = (real_path(a), real_path(b));
    a.starts_with(&b) || b.starts_with(&a)
}

/// Whether the system takes `name` for a folder: Windows refuses some
/// characters.
fn name_allowed(name: &std::ffi::OsStr) -> bool {
    !cfg!(windows) || !name.to_string_lossy().contains(|c: char| c.is_control() || r#"<>:"|?*"#.contains(c))
}

/// What an error writing says of the folder.
fn problem_of(err: &io::Error) -> &'static str {
    match err.kind() {
        io::ErrorKind::ReadOnlyFilesystem => "read_only",
        io::ErrorKind::PermissionDenied => "denied",
        io::ErrorKind::StorageFull | io::ErrorKind::QuotaExceeded => "no_space",
        _ => "write_failed",
    }
}

/// Writes a hidden file in `dir`, makes it safe on disk and deletes it.
fn probe(dir: &Path) -> io::Result<()> {
    let file = dir.join(probe_name());
    let written = (|| {
        let mut f = OpenOptions::new().write(true).create_new(true).open(&file)?;
        f.write_all(&[0u8; PROBE_BYTES])?;
        f.sync_all()
    })();
    let removed = std::fs::remove_file(&file);
    written?;
    removed
}

fn probe_name() -> String {
    format!(".pley-probe-{}", uuid::Uuid::new_v4().simple())
}

/// [`probe`] in the work folder below `dir`, or in a folder made for it when
/// there is none: under a name of its own, as a recording starting meanwhile
/// makes the work folder and would lose it as this one goes.
fn probe_in_work_folder(dir: &Path) -> io::Result<()> {
    let work = dir.join(TEMP_DIR);
    match std::fs::symlink_metadata(&work) {
        Ok(meta) if meta.is_dir() && !meta.file_type().is_symlink() => probe(&work),
        Ok(_) => Err(io::Error::new(io::ErrorKind::PermissionDenied, "the work folder is a link or a file")),
        Err(_) => {
            let own = dir.join(probe_name());
            std::fs::create_dir(&own)?;
            let probed = probe(&own);
            let _ = std::fs::remove_dir(&own);
            probed
        }
    }
}

/// Whether `folder` (its nearest folder there `there`, itself when
/// `exists`) is Pley's folder `protected`, inside it, or above it.
fn overlaps(there: &Path, exists: bool, protected: &Path) -> bool {
    let Ok(real) = protected.canonicalize() else { return false };
    if same_path(there, &real) || below(there, &real) {
        // `there` is it or inside it: so is the folder below `there`.
        return true;
    }
    // Above it: only a folder there can hold it.
    exists && below(&real, there)
}

/// Whether `inner` is inside `outer` (not it): by identity on Unix, each of
/// `inner`'s parents looked at, else by path, case aside on Windows.
fn below(inner: &Path, outer: &Path) -> bool {
    inner.ancestors().skip(1).any(|a| same_path(a, outer))
}

#[cfg(unix)]
fn same_path(a: &Path, b: &Path) -> bool {
    use std::os::unix::fs::MetadataExt;
    match (std::fs::metadata(a), std::fs::metadata(b)) {
        (Ok(a), Ok(b)) => a.dev() == b.dev() && a.ino() == b.ino(),
        _ => a == b,
    }
}

#[cfg(not(unix))]
fn same_path(a: &Path, b: &Path) -> bool {
    a.to_string_lossy().to_lowercase() == b.to_string_lossy().to_lowercase()
}

/// A file system's root, or a folder of the system's own.
fn system_folder(path: &Path) -> bool {
    if path.parent().is_none() {
        return true;
    }
    #[cfg(windows)]
    {
        let lower = path.to_string_lossy().to_lowercase();
        let lower = lower.trim_start_matches(r"\\?\");
        // A drive's root, `C:\`.
        if lower.len() <= 3 && lower.ends_with(['\\', ':']) {
            return true;
        }
        let system = [r"\windows", r"\program files", r"\program files (x86)", r"\programdata"];
        lower.get(2..).is_some_and(|rest| system.iter().any(|s| rest == *s || rest.starts_with(&format!("{s}\\"))))
    }
    #[cfg(not(windows))]
    {
        const SYSTEM: &[&str] = &[
            "/bin",
            "/boot",
            "/dev",
            "/etc",
            "/lib",
            "/lib64",
            "/proc",
            "/sbin",
            "/sys",
            "/usr",
            "/System",
            "/private/etc",
        ];
        SYSTEM.iter().any(|s| path.starts_with(s))
    }
}

/// How this server runs, for a folder it can't write in: what to change
/// is said for each. `path` is the folder, for Unraid's shares.
pub fn hint(path: &Path) -> Option<&'static str> {
    if cfg!(windows) {
        return Some("windows");
    }
    if crate::network::on_synology() {
        return Some("synology");
    }
    if crate::network::in_container() {
        let unraid = std::fs::read_to_string("/proc/self/mountinfo")
            .ok()
            .and_then(|text| mount_type(&text, path))
            .is_some_and(|kind| kind == "fuse.shfs");
        return Some(if unraid { "unraid" } else { "docker" });
    }
    if std::env::var_os("INVOCATION_ID").is_some() {
        return Some("systemd");
    }
    None
}

/// The type of the file system `path` is on, from `/proc/self/mountinfo`'s
/// `text`: the mount with the longest mount point above it.
fn mount_type(text: &str, path: &Path) -> Option<String> {
    text.lines()
        .filter_map(|line| {
            let fields: Vec<&str> = line.split(' ').collect();
            let point = fields.get(4)?;
            let dash = fields.iter().position(|f| *f == "-")?;
            let kind = fields.get(dash + 1)?;
            let point = point.replace("\\040", " ");
            path.starts_with(&point).then(|| (point.len(), (*kind).to_owned()))
        })
        .max_by_key(|(len, _)| *len)
        .map(|(_, kind)| kind)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cx<'a>(protected: &'a [PathBuf], libraries: &'a [PathBuf], own: Option<&'a Path>) -> Context<'a> {
        Context { protected, own, libraries, mounts: None }
    }

    #[test]
    fn a_folder_that_takes_files_is_written_in_and_left_as_it_was() {
        let dir = crate::testing::tempdir();
        let rec = dir.path().join("rec");
        std::fs::create_dir(&rec).unwrap();
        let found = check(rec.to_str().unwrap(), &cx(&[], &[], None));
        assert_eq!((found.problem, found.writable, found.exists), (None, true, true), "{found:?}");
        assert!(found.free_bytes.is_some_and(|f| f > 0));
        assert_eq!(std::fs::read_dir(&rec).unwrap().count(), 0, "no work folder nor probe left");
        // Not there yet, its parent takes files: made when saved.
        let later = check(dir.path().join("new").to_str().unwrap(), &cx(&[], &[], None));
        assert_eq!((later.problem, later.will_create, later.exists), (None, true, false), "{later:?}");
        assert!(!dir.path().join("new").exists());
    }

    #[test]
    fn a_check_leaves_a_recording_that_starts_meanwhile_its_work_folder() {
        let dir = crate::testing::tempdir();
        for n in 0..150u32 {
            let rec = dir.path().join(n.to_string());
            std::fs::create_dir(&rec).unwrap();
            let both = std::sync::Barrier::new(2);
            std::thread::scope(|s| {
                s.spawn(|| {
                    both.wait();
                    assert_eq!(check(rec.to_str().unwrap(), &cx(&[], &[], None)).problem, None, "check {n}");
                });
                both.wait();
                // At another moment of the check each time.
                std::thread::sleep(std::time::Duration::from_micros(u64::from(n) * 40));
                let opened = paths::open_temp(&rec, 1, Some("a"), false);
                assert!(opened.is_ok(), "recording {n}: {opened:?}");
            });
        }
    }

    #[test]
    fn what_is_refused_is_refused_before_anything_is_written() {
        let dir = crate::testing::tempdir();
        let data = dir.path().join("data");
        std::fs::create_dir_all(data.join("inside")).unwrap();
        let protected = [data.clone()];
        let problem = |p: &Path| check(p.to_str().unwrap(), &cx(&protected, &[], None)).problem;
        assert_eq!(check("relative/path", &cx(&[], &[], None)).problem, Some("not_absolute"));
        assert_eq!(problem(&dir.path().join("a/../b")), Some("not_absolute"));
        assert_eq!(problem(&data), Some("in_data_folder"));
        assert_eq!(problem(&data.join("inside")), Some("in_data_folder"));
        assert_eq!(problem(&data.join("not yet")), Some("in_data_folder"));
        assert_eq!(problem(dir.path()), Some("in_data_folder"), "above it");
        assert!(!data.join("inside").join(TEMP_DIR).exists());
        #[cfg(unix)]
        {
            assert_eq!(problem(Path::new("/")), Some("system_folder"));
            // A link to it is it.
            let link = dir.path().join("link");
            std::os::unix::fs::symlink(&data, &link).unwrap();
            assert_eq!(problem(&link.join("inside")), Some("in_data_folder"));
            assert_eq!(problem(Path::new("/etc/pley")), Some("system_folder"));
        }
        let file = dir.path().join("file");
        std::fs::write(&file, b"").unwrap();
        assert_eq!(check(file.to_str().unwrap(), &cx(&[], &[], None)).problem, Some("not_a_folder"));
    }

    #[test]
    fn pleys_own_recordings_folder_is_taken_in_its_data_folder() {
        let dir = crate::testing::tempdir();
        let data = dir.path().join("data");
        std::fs::create_dir_all(data.join("transcode")).unwrap();
        let (protected, own) = ([data.clone()], data.join("recordings"));
        let problem = |p: &Path| check(p.to_str().unwrap(), &cx(&protected, &[], Some(&own))).problem;
        // Not there yet: made when recording is turned on.
        let found = check(own.to_str().unwrap(), &cx(&protected, &[], Some(&own)));
        assert_eq!((found.problem, found.will_create), (None, true), "{found:?}");
        std::fs::create_dir_all(own.join("Show")).unwrap();
        assert_eq!(problem(&own), None);
        assert_eq!(problem(&own.join("Show")), None);
        // The rest of the data folder isn't.
        assert_eq!(problem(&data), Some("in_data_folder"));
        assert_eq!(problem(&data.join("transcode")), Some("in_data_folder"));
    }

    #[test]
    fn recordings_stay_out_of_libraries_folders() {
        let dir = crate::testing::tempdir();
        let media = dir.path().join("media");
        std::fs::create_dir_all(media.join("Films")).unwrap();
        std::fs::create_dir_all(dir.path().join("rec")).unwrap();
        let libraries = [media.join("Films")];
        let problem = |p: &Path| check(p.to_str().unwrap(), &cx(&[], &libraries, None)).problem;
        // In a library's folder, it, or holding one: the library would show them.
        assert_eq!(problem(&media.join("Films/Recordings")), Some("library_folder"));
        assert_eq!(problem(&media.join("Films")), Some("library_folder"));
        assert_eq!(problem(&media), Some("library_folder"));
        assert_eq!(problem(&dir.path().join("rec")), None);
        assert!(overlap(&media, &media.join("Films/x")) && !overlap(&media.join("TV"), &media.join("Films")));
    }

    #[test]
    fn a_container_takes_recordings_only_on_a_mount() {
        let dir = crate::testing::tempdir();
        let mounted = [dir.path().join("media").to_string_lossy().into_owned()];
        std::fs::create_dir_all(dir.path().join("media")).unwrap();
        std::fs::create_dir_all(dir.path().join("layer")).unwrap();
        let in_container = |p: &Path| {
            check(p.to_str().unwrap(), &Context { protected: &[], own: None, libraries: &[], mounts: Some(&mounted) })
                .problem
        };
        assert_eq!(in_container(&dir.path().join("media/rec")), None);
        assert_eq!(in_container(&dir.path().join("layer")), Some("not_mounted"));
    }

    #[test]
    fn a_container_takes_recordings_in_pleys_data_folder() {
        let dir = crate::testing::tempdir();
        let (config, layer) = (dir.path().join("config"), dir.path().join("layer"));
        std::fs::create_dir_all(&config).unwrap();
        std::fs::create_dir_all(&layer).unwrap();
        // As a container has it: the media's folders, not the data folder's.
        let mounted = [dir.path().join("media").to_string_lossy().into_owned()];
        let protected = [config.clone()];
        let problem = |own: &Path| {
            let cx = Context { protected: &protected, own: Some(own), libraries: &[], mounts: Some(&mounted) };
            check(own.to_str().unwrap(), &cx).problem
        };
        assert_eq!(problem(&config.join("recordings")), None);
        // Put elsewhere by the configuration, it needs a mount as any other.
        assert_eq!(problem(&layer.join("recordings")), Some("not_mounted"));
    }

    #[test]
    fn a_name_the_system_refuses_is_refused_before_it_is_made() {
        let dir = crate::testing::tempdir();
        let cx = Context { protected: &[], own: None, libraries: &[], mounts: None };
        let problem = |name: &str| check(dir.path().join(name).to_str().unwrap(), &cx).problem;
        assert_eq!(problem("Recorded – 録画"), None);
        let refused = if cfg!(windows) { Some("write_failed") } else { None };
        assert_eq!((problem("bad|name"), problem("what?/below")), (refused, refused));
    }

    #[test]
    fn unraids_shares_are_told_by_their_file_system() {
        let text = "22 1 0:21 / / rw - overlay overlay rw\n\
                    40 22 0:45 /media /media rw - fuse.shfs shfs rw\n\
                    41 22 8:1 /appdata/pley /config rw - xfs /dev/md1 rw\n";
        assert_eq!(mount_type(text, Path::new("/media/TV")).as_deref(), Some("fuse.shfs"));
        assert_eq!(mount_type(text, Path::new("/config/x")).as_deref(), Some("xfs"));
        assert_eq!(mount_type(text, Path::new("/recordings")).as_deref(), Some("overlay"));
    }

    #[cfg(unix)]
    #[test]
    fn a_folder_that_doesnt_take_files_says_why() {
        use std::os::unix::fs::PermissionsExt;
        // Root writes anywhere: nothing to see then.
        if unsafe { libc::geteuid() } == 0 {
            return;
        }
        let dir = crate::testing::tempdir();
        let locked = dir.path().join("locked");
        std::fs::create_dir(&locked).unwrap();
        std::fs::set_permissions(&locked, std::fs::Permissions::from_mode(0o555)).unwrap();
        let found = check(locked.to_str().unwrap(), &cx(&[], &[], None));
        std::fs::set_permissions(&locked, std::fs::Permissions::from_mode(0o755)).unwrap();
        assert_eq!((found.problem, found.writable), (Some("denied"), false), "{found:?}");
    }
}
