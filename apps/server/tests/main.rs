//! The server's integration tests, in one binary: a binary of its own for each
//! file of `tests/` would link the whole server again, about 120 MB of disk
//! and a link step each. `lifecycle.rs`, `logging.rs` and `shutdown.rs` keep
//! binaries of their own, as they change what the whole process shares: the
//! servers `lifecycle.rs` starts take Ctrl+C and SIGTERM for as long as the
//! process lives, `logging.rs` sets its panic hook, and `shutdown.rs` sends
//! the shutdown signal every server in it waits on.
//!
//! A file of tests added to `tests/` goes in the list below, or it never
//! runs: `every_test_file_is_a_module` fails until it is.

mod common;

mod access;
mod accounts;
mod added_subtitles;
mod api;
mod app_profiles;
mod app_routes;
mod app_sign_out;
mod app_tokens;
mod audiobooks;
mod audiobooks_apps;
mod cast_devices;
mod collection_artwork;
mod collection_rows;
mod compatibility_tokens;
mod device;
mod discovery;
mod editions;
mod introdb;
mod jellyfin;
mod language;
mod library;
mod library_cover;
mod lists;
mod live_recordings;
mod live_tv;
mod markers;
mod metadata_edits;
mod missing_drives;
mod moved_files;
mod my_list;
mod network;
mod next_up;
mod nfo;
mod oauth;
mod openapi;
mod playback_apple;
mod playback_caps;
mod playback_dv;
mod playback_network;
mod plex;
mod plex_api;
mod plex_collections;
mod plex_edit;
mod plex_import;
mod plex_notifications;
mod plex_on_web;
mod plex_paging;
mod plex_queues;
mod providers;
mod remote_control;
mod requests;
mod scan_changes;
mod settings_caps;
mod shared_folders;
mod smart_collections;
mod stop_session;
mod strm;
mod tmdb;
mod transcoding;
mod troubleshooting;
mod tv_apps;
mod two_step;
mod two_step_required;
mod user_state;

/// Files of `tests/` that are binaries of their own, each a `[[test]]` of
/// Cargo.toml, not modules of this one.
const OWN_BINARIES: [&str; 4] = ["main.rs", "lifecycle.rs", "logging.rs", "shutdown.rs"];

#[test]
fn every_test_file_is_a_module() {
    let dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests");
    let main = include_str!("main.rs");
    let mut missing = Vec::new();
    for entry in std::fs::read_dir(&dir).unwrap() {
        let name = entry.unwrap().file_name().into_string().unwrap();
        let Some(module) = name.strip_suffix(".rs") else { continue };
        if !OWN_BINARIES.contains(&name.as_str()) && !main.lines().any(|line| line == format!("mod {module};")) {
            missing.push(name);
        }
    }
    assert!(missing.is_empty(), "add `mod <file>;` to tests/main.rs for {missing:?}");
}

#[test]
fn every_test_of_its_own_is_a_cargo_target() {
    let manifest = include_str!("../Cargo.toml");
    for name in OWN_BINARIES {
        let target = format!("path = \"tests/{name}\"");
        assert!(manifest.lines().any(|line| line == target), "add a [[test]] for tests/{name} to Cargo.toml");
    }
}
