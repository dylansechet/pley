//! Drives within a library folder, beside other media (docs/API.md, Drives
//! in a library folder): the titles of one that is away stay, until it is back or an
//! administrator has it forgotten.

use crate::common;

use std::path::{Path, PathBuf};
use std::time::Duration;

use axum::http::{Method, StatusCode};
use serde_json::{Value, json};

use common::{TestApp, titles};

/// A Pley that scans only when told.
async fn app() -> (TestApp, String) {
    let app = TestApp::new().await;
    let admin = app.setup_admin().await;
    let reply = app.put("/api/settings", &admin, json!({"watch_libraries": false})).await;
    assert_eq!(reply.status, StatusCode::OK, "{:?}", reply.body);
    (app, admin)
}

/// A library of the media folder `movies` with a film of its own and one in
/// `movies/usb`.
async fn library(app: &TestApp, admin: &str) -> i64 {
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("movies/usb/Film Two (2002)/Film Two (2002).mkv", 2048);
    let lib = app.library(admin, "Movies", "movies", "movies").await;
    settle(app).await;
    lib
}

/// The path of `rel` in the media folder, as scans write it.
fn path(app: &TestApp, rel: &str) -> String {
    let path: PathBuf = app.media.path().components().chain(Path::new(rel).components()).collect();
    path.to_string_lossy().into_owned()
}

/// Files probed and fingerprinted, as they are in the background: rescans
/// find them unchanged, and wherever they are moved.
async fn settle(app: &TestApp) {
    sqlx::query("UPDATE media_files SET probed = 1").execute(&app.state.db.write).await.unwrap();
    app.state.store.fingerprint_pending().await;
}

/// Records the folder `rel` as a drive that media was found on, as a scan
/// does where one is mounted there: another folder than any on this disk.
async fn on_a_drive(app: &TestApp, lib: i64, rel: &str, link: bool) {
    sqlx::query("INSERT INTO library_folders (library_id, path, device, inode, link) VALUES (?, ?, -1, 2, ?)")
        .bind(lib)
        .bind(path(app, rel))
        .bind(link)
        .execute(&app.state.db.write)
        .await
        .unwrap();
}

async fn drives(app: &TestApp) -> Vec<(String, bool)> {
    let rows: Vec<(String, bool)> = sqlx::query_as("SELECT path, link FROM library_folders ORDER BY path")
        .fetch_all(&app.state.db.read)
        .await
        .unwrap();
    // The library folder has a row of its own where the system tells folders
    // apart.
    let library = path(app, "movies");
    rows.into_iter().filter(|(path, _)| path != &library).collect()
}

/// Moves a folder of the media folder, once nothing reads its files.
async fn rename(app: &TestApp, from: &str, to: &str) {
    let (from, to) = (app.media.path().join(from), app.media.path().join(to));
    for _ in 0..100 {
        if std::fs::rename(&from, &to).is_ok() {
            return;
        }
        tokio::time::sleep(Duration::from_millis(50)).await;
    }
    std::fs::rename(from, to).unwrap();
}

fn make(app: &TestApp, rel: &str) {
    std::fs::create_dir_all(app.media.path().join(rel)).unwrap();
}

fn delete(app: &TestApp, rel: &str) {
    std::fs::remove_dir_all(app.media.path().join(rel)).unwrap();
}

async fn rescan(app: &TestApp, admin: &str, lib: i64) {
    let reply = app.post(&format!("/api/libraries/{lib}/scan"), admin, json!({})).await;
    assert_eq!(reply.status, StatusCode::ACCEPTED);
    app.wait_for_scans().await;
}

async fn listed(app: &TestApp, admin: &str, lib: i64) -> Vec<String> {
    titles(&app.get(&format!("/api/libraries/{lib}/items"), admin).await.body["items"])
}

async fn add_to_my_list(app: &TestApp, admin: &str, item: i64) {
    let reply = app.put(&format!("/api/watchlist/{item}"), admin, json!({})).await;
    assert!(reply.status.is_success(), "{}", reply.text());
}

async fn my_list(app: &TestApp, admin: &str) -> Vec<String> {
    titles(&app.get("/api/watchlist", admin).await.body["items"])
}

/// The paths of an item's files.
async fn files(app: &TestApp, item: i64) -> Vec<String> {
    sqlx::query_scalar("SELECT path FROM media_files WHERE item_id = ? ORDER BY path")
        .bind(item)
        .fetch_all(&app.state.db.read)
        .await
        .unwrap()
}

async fn forget(app: &TestApp, token: &str, lib: i64, path: &str) -> StatusCode {
    app.post(&format!("/api/libraries/{lib}/drives/forget"), token, json!({ "path": path })).await.status
}

#[tokio::test]
async fn titles_on_a_drive_that_is_away_stay() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    let ids = app.ids(lib, &admin).await;
    add_to_my_list(&app, &admin, ids["Film Two"]).await;
    on_a_drive(&app, lib, "movies/usb", false).await;

    // The mount point went with the drive, or is there without it.
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    make(&app, "movies/usb/left behind");
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    assert_eq!(my_list(&app, &admin).await, ["Film Two"]);

    delete(&app, "movies/usb");
    rename(&app, "unmounted", "movies/usb").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    // Its media is on the library folder's own disk now: no drive's any
    // more, and the last title deleted there goes.
    assert_eq!(drives(&app).await, []);
    delete(&app, "movies/usb/Film Two (2002)");
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
}

#[tokio::test]
async fn an_episode_on_a_drive_that_is_away_stays() {
    let (app, admin) = app().await;
    app.media_file("tv/Show One (2015)/Season 01/Show One - S01E01.mkv", 1024);
    app.media_file("tv/Show One (2015)/Season 02/Show One - S02E01.mkv", 2048);
    app.media_file("tv/usb/Show Two (2016)/Season 01/Show Two - S01E01.mkv", 3072);
    let lib = app.library(&admin, "Shows", "shows", "tv").await;
    settle(&app).await;
    let ids = app.ids(lib, &admin).await;
    let seasons = app.children(ids["Show One"], &admin).await;
    assert_eq!(seasons.len(), 2);
    on_a_drive(&app, lib, "tv/Show One (2015)/Season 02", false).await;
    on_a_drive(&app, lib, "tv/usb", false).await;
    rename(&app, "tv/Show One (2015)/Season 02", "season").await;
    rename(&app, "tv/usb", "unmounted").await;
    make(&app, "tv/usb");
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    assert_eq!(app.children(ids["Show One"], &admin).await, seasons);
}

#[tokio::test]
async fn what_an_nfo_file_on_a_drive_that_is_away_said_stays() {
    let (app, admin) = app().await;
    let nfo = "movies/usb/Film Two (2002)/Film Two (2002).nfo";
    app.media_file(nfo, 0);
    std::fs::write(app.media.path().join(nfo), "<movie><title>Film Two</title><plot>What happens.</plot></movie>")
        .unwrap();
    let lib = library(&app, &admin).await;
    let film = app.ids(lib, &admin).await["Film Two"];
    let summary = async || app.get(&format!("/api/items/{film}"), &admin).await.body["summary"].clone();
    assert_eq!(summary().await, "What happens.");
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(summary().await, "What happens.");
}

#[tokio::test]
async fn titles_go_with_the_link_that_led_to_them() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    on_a_drive(&app, lib, "movies/usb", true).await;
    rename(&app, "movies/usb", "unlinked").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
    // With none of the library's files on it, it is no longer known.
    rescan(&app, &admin, lib).await;
    assert_eq!(drives(&app).await, []);
}

#[tokio::test]
async fn other_media_in_the_folder_of_a_drive_replaces_its_titles() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    app.media_file("movies/usb/Film Three (2003)/Film Three (2003).mkv", 3072);
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three"]);
}

#[tokio::test]
async fn a_title_with_another_copy_loses_the_one_on_a_drive_that_is_away() {
    let (app, admin) = app().await;
    // The better copy, which plays first, is on the drive.
    app.media_file("movies/Film Two (2002)/Film Two (2002) 720p.mkv", 1024);
    app.media_file("movies/usb/Film Two (2002)/Film Two (2002) 2160p.mkv", 2048);
    app.media_file("movies/usb/Film Three (2003)/Film Three (2003).mkv", 3072);
    let lib = app.library(&admin, "Movies", "movies", "movies").await;
    settle(&app).await;
    let ids = app.ids(lib, &admin).await;
    assert_eq!(files(&app, ids["Film Two"]).await.len(), 2, "one film");
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    let local = path(&app, "movies/Film Two (2002)/Film Two (2002) 720p.mkv");
    assert_eq!(files(&app, ids["Film Two"]).await, [local]);
    let shown = app.get(&format!("/api/items/{}", ids["Film Two"]), &admin).await.body;
    assert_eq!(shown["files"].as_array().unwrap().len(), 1);

    // One that gets another copy while the drive is away plays from it too.
    app.media_file("movies/Film Three (2003)/Film Three (2003) 720p.mkv", 512);
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    let local = path(&app, "movies/Film Three (2003)/Film Three (2003) 720p.mkv");
    assert_eq!(files(&app, ids["Film Three"]).await, [local]);
}

#[tokio::test]
async fn a_drive_mounted_elsewhere_keeps_what_was_done_with_its_titles() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    let ids = app.ids(lib, &admin).await;
    let file = app.file_of(ids["Film Two"]).await;
    add_to_my_list(&app, &admin, ids["Film Two"]).await;
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    rename(&app, "unmounted", "movies/usb 1").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(app.ids(lib, &admin).await, ids);
    assert_eq!(my_list(&app, &admin).await, ["Film Two"]);
    let moved = path(&app, "movies/usb 1/Film Two (2002)/Film Two (2002).mkv");
    assert_eq!(files(&app, ids["Film Two"]).await, [moved]);
    assert_eq!(app.file_of(ids["Film Two"]).await, file, "the same file, moved");
}

#[tokio::test]
async fn a_change_elsewhere_scans_no_more_for_a_drive_that_is_away() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    sqlx::query("UPDATE libraries SET walked_at = 1").execute(&app.state.db.write).await.unwrap();
    // The drive's own folder too, whose going is a change.
    for changed in ["movies/Film One (2001)", "movies/usb", "movies/usb/Film Two (2002)"] {
        app.media_file("movies/Film One (2001)/poster.jpg", changed.len());
        app.state.scanner.enqueue_changes(lib, vec![app.media.path().join(changed)]);
        app.wait_for_scans().await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"], "{changed}");
        let walked: i64 =
            sqlx::query_scalar("SELECT walked_at FROM libraries").fetch_one(&app.state.db.read).await.unwrap();
        assert_eq!(walked, 1, "{changed}: the library is not scanned whole");
    }
}

#[tokio::test]
async fn a_drive_that_will_not_come_back_is_forgotten_with_its_titles() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    let other = app.library(&admin, "Others", "movies", "others").await;
    let usb = path(&app, "movies/usb");
    on_a_drive(&app, lib, "movies/usb", false).await;
    on_a_drive(&app, lib, "movies/usb/inner", false).await;

    // An administrator's, in Pley's web app.
    let (someone, _) = app.user(&admin, "sam", json!({})).await;
    assert_eq!(forget(&app, &someone, lib, &usb).await, StatusCode::FORBIDDEN);
    let (token, _) = app.app_token(1, "library play server").await;
    let uri = format!("/api/libraries/{lib}/drives/forget");
    let reply = app.app_call(Method::POST, &uri, &token, Some(json!({ "path": usb }))).await;
    assert_eq!(reply.status, StatusCode::FORBIDDEN);
    // Only a drive of that library.
    assert_eq!(forget(&app, &admin, lib + 100, &usb).await, StatusCode::NOT_FOUND);
    assert_eq!(forget(&app, &admin, other, &usb).await, StatusCode::NOT_FOUND);
    for other in ["movies", "movies/Film One (2001)", "movies/usb/Film Two (2002)", "elsewhere"] {
        assert_eq!(forget(&app, &admin, lib, &path(&app, other)).await, StatusCode::NOT_FOUND, "{other}");
    }
    assert_eq!(forget(&app, &admin, lib, "").await, StatusCode::NOT_FOUND);
    // Not while media is there.
    assert_eq!(forget(&app, &admin, lib, &usb).await, StatusCode::CONFLICT);
    app.wait_for_scans().await;
    assert_eq!(drives(&app).await.len(), 2);

    rename(&app, "movies/usb", "unmounted").await;
    make(&app, "movies/usb");
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    assert_eq!(forget(&app, &admin, lib, &usb).await, StatusCode::ACCEPTED);
    app.wait_for_scans().await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
    assert_eq!(drives(&app).await, []);
    assert_eq!(forget(&app, &admin, lib, &usb).await, StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn troubleshooting_names_a_drive_that_is_away() {
    let (app, admin) = app().await;
    let lib = library(&app, &admin).await;
    let usb = path(&app, "movies/usb");
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    let problems = |found: Value| -> Vec<Value> {
        let checks = found["checks"].as_array().unwrap().iter();
        checks.filter(|check| check["id"] == "libraries" && check["status"] != "ok").cloned().collect()
    };
    let shown = async || problems(app.get("/api/system/diagnostics", &admin).await.body);
    let look = async || problems(app.post("/api/system/diagnostics", &admin, json!({})).await.body);

    let found = shown().await;
    assert_eq!(found.len(), 1, "{found:?}");
    assert_eq!((&found[0]["status"], &found[0]["reason"]), (&json!("error"), &json!("offline")));
    let values = &found[0]["values"];
    assert_eq!((&values["library"], &values["folder"]), (&json!("Movies"), &json!(usb)));
    assert_eq!(values["library_id"], lib);
    assert!(values["at"].is_i64());
    // Looked into as the library folders are.
    let named = json!({ "library": "Movies", "folder": usb, "library_id": lib });
    let found = look().await;
    assert_eq!((found.len(), &found[0]["reason"], &found[0]["values"]), (1, &json!("missing"), &named));
    make(&app, "movies/usb");
    let found = look().await;
    assert_eq!((found.len(), &found[0]["reason"], &found[0]["values"]), (1, &json!("empty"), &named));
    // Something else in the mount point, such as a new disk's `lost+found`,
    // isn't the drive.
    make(&app, "movies/usb/lost+found");
    let found = look().await;
    assert_eq!((found.len(), &found[0]["reason"]), (1, &json!("offline")));
    assert_eq!((&found[0]["values"]["folder"], &found[0]["values"]["library_id"]), (&json!(usb), &json!(lib)));
    delete(&app, "movies/usb");
    rename(&app, "unmounted", "movies/usb").await;
    assert_eq!(look().await, Vec::<Value>::new(), "it is back");

    // Forgotten, it isn't shown, however lately it was looked for.
    rename(&app, "movies/usb", "unmounted").await;
    assert_eq!(look().await.len(), 1);
    assert_eq!(forget(&app, &admin, lib, &usb).await, StatusCode::ACCEPTED);
    assert_eq!(shown().await, Vec::<Value>::new());
}

#[tokio::test]
async fn a_library_folder_with_nothing_but_drives_that_are_away_is_away_itself() {
    let (app, admin) = app().await;
    app.media_file("movies/usb/Film Two (2002)/Film Two (2002).mkv", 2048);
    let lib = app.library(&admin, "Movies", "movies", "movies").await;
    settle(&app).await;
    // A library folder with all its media on another drive isn't recorded.
    sqlx::query("DELETE FROM library_folders").execute(&app.state.db.write).await.unwrap();
    on_a_drive(&app, lib, "movies/usb", false).await;
    rename(&app, "movies/usb", "unmounted").await;
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film Two"]);
    // Told once, and with no drive to forget: its titles would stay.
    let found = app.get("/api/system/diagnostics", &admin).await.body;
    let checks = found["checks"].as_array().unwrap().iter();
    let offline: Vec<&Value> =
        checks.filter(|check| check["reason"] == "offline").map(|check| &check["values"]).collect();
    assert_eq!(offline.len(), 1, "{offline:?}");
    assert_eq!((&offline[0]["folder"], &offline[0]["library_id"]), (&json!(app.media_path("movies")), &Value::Null));
}

/// A drive as Linux and macOS tell it: a folder on another device than the
/// library's, which a link leads to (mounting one takes privileges).
#[cfg(unix)]
mod on_another_device {
    use super::*;
    use crate::library::folder_on_another_device;

    fn link(app: &TestApp, to: &Path) {
        let usb = app.media.path().join("movies/usb");
        let _ = std::fs::remove_file(&usb);
        std::os::unix::fs::symlink(to, usb).unwrap();
    }

    /// The library, with a film on the drive, on the profile's My List.
    async fn library(app: &TestApp, admin: &str, drive: &Path) -> i64 {
        app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
        std::fs::create_dir(drive.join("Film Two (2002)")).unwrap();
        std::fs::write(drive.join("Film Two (2002)/Film Two (2002).mkv"), vec![7u8; 2048]).unwrap();
        link(app, drive);
        let lib = app.library(admin, "Movies", "movies", "movies").await;
        settle(app).await;
        add_to_my_list(app, admin, app.ids(lib, admin).await["Film Two"]).await;
        lib
    }

    #[tokio::test]
    async fn is_known_once_media_is_found_on_it() {
        let (app, admin) = app().await;
        let Some(drive) = folder_on_another_device(&app) else {
            eprintln!("no folder on another device to link to: skipped");
            return;
        };
        let usb = path(&app, "movies/usb");
        let lib = library(&app, &admin, drive.path()).await;
        assert_eq!(drives(&app).await, [(usb.clone(), true)]);
        let ids = app.ids(lib, &admin).await;

        // Another folder at its place, empty.
        let empty = app.media.path().join("empty");
        std::fs::create_dir(&empty).unwrap();
        link(&app, &empty);
        rescan(&app, &admin, lib).await;
        assert_eq!(app.ids(lib, &admin).await, ids);
        assert_eq!(my_list(&app, &admin).await, ["Film Two"]);
        // Back.
        link(&app, drive.path());
        rescan(&app, &admin, lib).await;
        assert_eq!(app.ids(lib, &admin).await, ids);
        assert_eq!(drives(&app).await, [(usb.clone(), true)]);

        // There, and its last film deleted: not to be forgotten, but emptied.
        std::fs::remove_dir_all(drive.path().join("Film Two (2002)")).unwrap();
        assert_eq!(forget(&app, &admin, lib, &usb).await, StatusCode::CONFLICT);
        rescan(&app, &admin, lib).await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
    }

    #[tokio::test]
    async fn stays_where_the_drive_around_it_went() {
        let (app, admin) = app().await;
        let Some(drive) = folder_on_another_device(&app) else {
            eprintln!("no folder on another device to link to: skipped");
            return;
        };
        app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
        app.media_file("movies/nas/Film Two (2002)/Film Two (2002).mkv", 2048);
        for (film, size) in [("Film Three (2003)", 3072), ("Film Four (2004)", 4096)] {
            std::fs::create_dir(drive.path().join(film)).unwrap();
            std::fs::write(drive.path().join(film).join(format!("{film}.mkv")), vec![7u8; size]).unwrap();
        }
        let link = || {
            std::os::unix::fs::symlink(drive.path(), app.media.path().join("movies/nas/more")).unwrap();
        };
        link();
        let lib = app.library(&admin, "Movies", "movies", "movies").await;
        settle(&app).await;
        let (nas, more) = (path(&app, "movies/nas"), path(&app, "movies/nas/more"));
        assert_eq!(drives(&app).await, [(more.clone(), true)]);
        on_a_drive(&app, lib, "movies/nas", false).await;

        // The mount point of the outer one holds only the inner one, from
        // which a film was deleted.
        rename(&app, "movies/nas", "unmounted").await;
        make(&app, "movies/nas");
        link();
        std::fs::remove_dir_all(drive.path().join("Film Four (2004)")).unwrap();
        for _ in 0..2 {
            rescan(&app, &admin, lib).await;
            assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three", "Film Two"]);
            assert_eq!(drives(&app).await, [(nas.clone(), false), (more.clone(), true)]);
        }

        // Forgotten, it takes only its own along.
        assert_eq!(forget(&app, &admin, lib, &nas).await, StatusCode::ACCEPTED);
        app.wait_for_scans().await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three"]);
        assert_eq!(drives(&app).await, [(more, true)]);
    }

    #[tokio::test]
    async fn takes_its_titles_along_when_its_link_is_deleted() {
        let (app, admin) = app().await;
        let Some(drive) = folder_on_another_device(&app) else {
            eprintln!("no folder on another device to link to: skipped");
            return;
        };
        let lib = library(&app, &admin, drive.path()).await;
        std::fs::remove_file(app.media.path().join("movies/usb")).unwrap();
        rescan(&app, &admin, lib).await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
    }

    #[tokio::test]
    async fn is_found_by_a_scan_of_what_changed() {
        let (app, admin) = app().await;
        let Some(drive) = folder_on_another_device(&app) else {
            eprintln!("no folder on another device to link to: skipped");
            return;
        };
        app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
        let lib = app.library(&admin, "Movies", "movies", "movies").await;
        settle(&app).await;
        std::fs::write(drive.path().join("Film Two (2002).mkv"), vec![7u8; 2048]).unwrap();
        link(&app, drive.path());
        app.state.scanner.enqueue_changes(lib, vec![app.media.path().join("movies/usb")]);
        app.wait_for_scans().await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
        assert_eq!(drives(&app).await, [(path(&app, "movies/usb"), true)]);
    }

    #[tokio::test]
    async fn mounted_elsewhere_keeps_what_was_done_with_its_titles() {
        let (app, admin) = app().await;
        let Some(drive) = folder_on_another_device(&app) else {
            eprintln!("no folder on another device to link to: skipped");
            return;
        };
        let lib = library(&app, &admin, drive.path()).await;
        let ids = app.ids(lib, &admin).await;
        let empty = app.media.path().join("empty");
        std::fs::create_dir(&empty).unwrap();
        link(&app, &empty);
        rescan(&app, &admin, lib).await;
        std::os::unix::fs::symlink(drive.path(), app.media.path().join("movies/usb 1")).unwrap();
        rescan(&app, &admin, lib).await;
        assert_eq!(app.ids(lib, &admin).await, ids);
        assert_eq!(my_list(&app, &admin).await, ["Film Two"]);
        let moved = path(&app, "movies/usb 1/Film Two (2002)/Film Two (2002).mkv");
        assert_eq!(files(&app, ids["Film Two"]).await, [moved]);
    }
}
