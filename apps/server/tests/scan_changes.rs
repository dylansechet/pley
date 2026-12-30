//! Scans of what changed (docs/DEVELOPMENT.md, Scans): a change rescans the
//! folder of the title it is in, or the files of the library folder, and
//! nothing else; what lies outside stays as it was until the next scan of
//! the whole library.

use crate::common;

use std::path::{Path, PathBuf};

use axum::http::{Method, StatusCode};
use serde_json::json;

use common::{TestApp, titles};

/// A Pley and its administrator's token.
async fn app() -> (TestApp, String) {
    let app = TestApp::new().await;
    let admin = app.setup_admin().await;
    (app, admin)
}

/// When a library was last scanned, and last scanned whole.
async fn scan_times(app: &TestApp, lib: i64) -> (Option<i64>, Option<i64>) {
    sqlx::query_as("SELECT scanned_at, walked_at FROM libraries WHERE id = ?")
        .bind(lib)
        .fetch_one(&app.state.db.read)
        .await
        .unwrap()
}

/// A library of the media folder `rel` whose files were probed, as if a
/// transcoder had read them: rescans find them unchanged.
async fn library(app: &TestApp, admin: &str, kind: &str, rel: &str) -> i64 {
    let lib = app.library(admin, rel, kind, rel).await;
    sqlx::query("UPDATE media_files SET probed = 1").execute(&app.state.db.write).await.unwrap();
    lib
}

/// Scans where `changed` (paths in the media folder) changed.
async fn changed(app: &TestApp, lib: i64, changed: &[&str]) {
    let paths: Vec<PathBuf> = changed.iter().map(|rel| app.media.path().join(rel)).collect();
    app.state.scanner.enqueue_changes(lib, paths);
    app.wait_for_scans().await;
}

async fn listed(app: &TestApp, admin: &str, lib: i64) -> Vec<String> {
    titles(&app.get(&format!("/api/libraries/{lib}/items"), admin).await.body["items"])
}

async fn rescan(app: &TestApp, admin: &str, lib: i64) {
    let reply = app.post(&format!("/api/libraries/{lib}/scan"), admin, json!({})).await;
    assert_eq!(reply.status, StatusCode::ACCEPTED);
    app.wait_for_scans().await;
}

/// Moves a folder, once nothing reads its files: on Windows a folder whose
/// file is open (fingerprinted after a scan) can't be moved.
async fn rename(from: &Path, to: &Path) {
    for _ in 0..100 {
        if std::fs::rename(from, to).is_ok() {
            return;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    std::fs::rename(from, to).unwrap();
}

/// Scans where `settled` changed, while the library changes elsewhere.
async fn settled(app: &TestApp, lib: i64, settled: &[&str]) {
    let paths: Vec<PathBuf> = settled.iter().map(|rel| app.media.path().join(rel)).collect();
    app.state.scanner.enqueue_settled(lib, paths);
    app.wait_for_scans().await;
}

/// Languages of the sidecar subtitles of an item's first file.
async fn subtitles(app: &TestApp, admin: &str, item: i64) -> Vec<String> {
    let item = app.get(&format!("/api/items/{item}"), admin).await;
    item.body["files"][0]["streams"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|s| s["external"] == json!(true))
        .map(|s| s["language"].as_str().unwrap_or("?").to_owned())
        .collect()
}

#[tokio::test]
async fn what_settled_is_scanned_without_what_is_still_being_copied() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1001);
    let lib = library(&app, &admin, "movies", "movies").await;

    // Two films still being copied, and one that is there, which was
    // unpacked under another name.
    app.media_file("movies/Copying (2003)/Copying (2003).mkv", 512);
    app.media_file("movies/Copying too (2004).mkv", 513);
    app.media_file("movies/Film Three (2005)/Film Three (2005).mkv", 1003);
    settled(&app, lib, &["movies/_UNPACK_Film Three", "movies/Film Three (2005)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three"]);

    // The library folder itself would have all of it looked at.
    settled(&app, lib, &["movies"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three"]);
    changed(&app, lib, &["movies"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Copying", "Copying too", "Film One", "Film Three"]);
}

/// What a file was moved to may still be changing: its title isn't taken
/// for gone, nor for a new one, and stays on My List.
#[tokio::test]
async fn a_file_moved_while_the_library_changes_keeps_its_title() {
    let (app, admin) = app().await;
    app.media_file("movies/Action/Film One (2001).mkv", 1001);
    app.media_file("movies/Comedy/Film Two (2002).mkv", 1002);
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1003);
    app.media_file("movies/Film Four (2004)/Film Four (2004).mkv", 1004);
    let lib = library(&app, &admin, "movies", "movies").await;
    app.state.store.fingerprint_pending().await;
    for item in app.ids(lib, &admin).await.values() {
        let reply = app.put(&format!("/api/watchlist/{item}"), &admin, json!({})).await;
        assert!(reply.status.is_success(), "{}", reply.text());
    }
    let media = app.media.path().join("movies");
    let all = ["Film Four", "Film One", "Film Three", "Film Two"];

    // To a folder that is still changing, from one where another came.
    rename(&media.join("Action/Film One (2001).mkv"), &media.join("Comedy/Film One (2001).mkv")).await;
    app.media_file("movies/Action/Film Five (2005).mkv", 1005);
    settled(&app, lib, &["movies/Action"]).await;
    assert_eq!(listed(&app, &admin, lib).await, all);
    // A folder renamed, both names of it quiet.
    rename(&media.join("Film Three (2003)"), &media.join("Film Three (2006)")).await;
    settled(&app, lib, &["movies/Film Three (2003)", "movies/Film Three (2006)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, all);
    // Copied first, and deleted later.
    app.media_file("movies/Film Four (2007)/Film Four (2007).mkv", 1004);
    settled(&app, lib, &["movies/Film Four (2007)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, all);
    for _ in 0..100 {
        if std::fs::remove_dir_all(media.join("Film Four (2004)")).is_ok() {
            break;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }

    changed(
        &app,
        lib,
        &[
            "movies/Action",
            "movies/Comedy",
            "movies/Film Three (2003)",
            "movies/Film Three (2006)",
            "movies/Film Four (2004)",
            "movies/Film Four (2007)",
        ],
    )
    .await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film Five", "Film Four", "Film One", "Film Three", "Film Two"]);
    let mut kept = titles(&app.get("/api/watchlist", &admin).await.body["items"]);
    kept.sort();
    assert_eq!(kept, all);
}

#[tokio::test]
async fn a_change_rescans_only_the_folder_it_is_in() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    app.media_file("movies/Film Four (2004)/Film Four (2004).mkv", 1024);
    app.media_file("movies/Loose (2003).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    assert!(scan_times(&app, lib).await.1.is_some());
    sqlx::query("UPDATE libraries SET scanned_at = 1, walked_at = 1 WHERE id = ?")
        .bind(lib)
        .execute(&app.state.db.write)
        .await
        .unwrap();

    // Subtitles and a poster come for one film; unnoticed, another film's
    // video is deleted and a third film comes.
    let media = app.media.path();
    app.media_file("movies/Film One (2001)/Film One (2001).en.srt", 10);
    app.media_file("movies/Film One (2001)/poster.jpg", 10);
    std::fs::remove_file(media.join("movies/Film Two (2002)/Film Two (2002).mkv")).unwrap();
    app.media_file("movies/Film Two (2002)/poster.jpg", 10);
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1024);
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001).en.srt"]).await;
    let film = app.ids(lib, &admin).await["Film One"];
    assert_eq!(subtitles(&app, &admin, film).await, ["eng"]);
    assert!(app.get(&format!("/api/items/{film}"), &admin).await.body["poster_url"].is_string());
    // What is in the other folders is as it was.
    assert_eq!(listed(&app, &admin, lib).await, ["Film Four", "Film One", "Film Two", "Loose"]);
    let (scanned, walked) = scan_times(&app, lib).await;
    assert!(scanned > Some(1));
    assert_eq!(walked, Some(1), "the periodic scan is still due");

    // A file of the library folder: those files are looked at, with what
    // went from among them (a copy replaced by another, of another size).
    std::fs::remove_file(media.join("movies/Loose (2003).mkv")).unwrap();
    app.media_file("movies/Another (2004).mkv", 2048);
    changed(&app, lib, &["movies/Another (2004).mkv"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Another", "Film Four", "Film One", "Film Two"]);
    assert_eq!(scan_times(&app, lib).await.1, Some(1));

    // A film's only video went: it may have been moved where no change
    // named, so the whole library is scanned, which finds what came
    // unnoticed too.
    changed(&app, lib, &["movies/Film Two (2002)/Film Two (2002).mkv"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Another", "Film Four", "Film One", "Film Three"]);
    assert!(scan_times(&app, lib).await.1 > Some(1));

    // A folder gone from the library folder, which is listed anyway, that
    // no change named: changes went unnoticed, and the whole library is
    // scanned again.
    sqlx::query("UPDATE libraries SET walked_at = 1 WHERE id = ?")
        .bind(lib)
        .execute(&app.state.db.write)
        .await
        .unwrap();
    std::fs::remove_dir_all(media.join("movies/Film Four (2004)")).unwrap();
    app.media_file("movies/Film Five (2005)/Film Five (2005).mkv", 1024);
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001).en.srt"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Another", "Film Five", "Film One", "Film Three"]);
    assert!(scan_times(&app, lib).await.1 > Some(1));
    assert_eq!(subtitles(&app, &admin, film).await, ["eng"]);
}

/// A file whose bytes are its own (`seed`): one renamed or moved is known
/// by its size and a checksum of its bytes.
fn file_of_its_own(app: &TestApp, rel: &str, seed: u8, bytes: usize) {
    let path = app.media.path().join(rel);
    std::fs::create_dir_all(path.parent().unwrap()).unwrap();
    let content: Vec<u8> = (0..bytes).map(|i| (i as u8).wrapping_mul(31).wrapping_add(seed)).collect();
    std::fs::write(path, content).unwrap();
}

async fn gone_titles(app: &TestApp) -> i64 {
    sqlx::query_scalar("SELECT COUNT(*) FROM gone_items").fetch_one(&app.state.db.read).await.unwrap()
}

/// A file moved from one title's folder to another's and renamed, so that
/// its name makes another title, with only one of the two folders named as
/// changed: a scan of that folder alone would add a title with nothing
/// done with it, or remove the one it was. The whole library is scanned,
/// and the file takes what was done with its title to the new one.
#[tokio::test]
async fn a_file_moved_with_one_end_named_keeps_what_was_done_with_its_title() {
    for named in
        ["movies/Quiet Harbor (2001)/Quiet Harbor (2001).mkv", "movies/Harbor Lights (2001)/Harbor Lights (2001).mkv"]
    {
        let (app, admin) = app().await;
        file_of_its_own(&app, "movies/Harbor Lights (2001)/Harbor Lights (2001).mkv", 1, 3000);
        app.media_file("movies/Harbor Lights (2001)/poster.jpg", 10);
        file_of_its_own(&app, "movies/Film Two (2002)/Film Two (2002).mkv", 2, 4000);
        let lib = library(&app, &admin, "movies", "movies").await;
        app.state.store.fingerprint_pending().await;
        let film = app.ids(lib, &admin).await["Harbor Lights"];
        let progress = json!({"position_ms": 50_000, "duration_ms": 100_000, "state": "paused"});
        assert!(app.post(&format!("/api/items/{film}/progress"), &admin, progress).await.status.is_success());

        let media = app.media.path().join("movies");
        std::fs::create_dir_all(media.join("Quiet Harbor (2001)")).unwrap();
        let (from, to) =
            ("Harbor Lights (2001)/Harbor Lights (2001).mkv", "Quiet Harbor (2001)/Quiet Harbor (2001).mkv");
        rename(&media.join(from), &media.join(to)).await;
        changed(&app, lib, &[named]).await;
        assert_eq!(listed(&app, &admin, lib).await, ["Film Two", "Quiet Harbor"], "{named}");
        let moved = app.ids(lib, &admin).await["Quiet Harbor"];
        let item = app.get(&format!("/api/items/{moved}"), &admin).await.body;
        assert_eq!(item["files"].as_array().unwrap().len(), 1, "{item}");
        assert_eq!(item["user_state"]["position_ms"], json!(50_000), "{named}");
        assert_eq!(gone_titles(&app).await, 0, "no title went: its file moved");
    }
}

/// What lies outside the folder a change's scan looks at is never taken for
/// gone, renamed or moved: a film whose video went unnoticed stays, with
/// what was watched of it, until the whole library is scanned, which keeps
/// that for when the film comes back.
#[tokio::test]
async fn a_change_elsewhere_leaves_a_title_whose_file_went_unnoticed() {
    let (app, admin) = app().await;
    file_of_its_own(&app, "movies/Film One (2001)/Film One (2001).mkv", 1, 3000);
    file_of_its_own(&app, "movies/Film Two (2002)/Film Two (2002).mkv", 2, 4000);
    app.media_file("movies/Film Two (2002)/poster.jpg", 10);
    let lib = library(&app, &admin, "movies", "movies").await;
    app.state.store.fingerprint_pending().await;
    let film = app.ids(lib, &admin).await["Film Two"];
    let db = &app.state.db.write;
    // (Matched: what was watched of a title that goes is kept by its ids.)
    sqlx::query("UPDATE items SET tmdb_id = 4242 WHERE id = ?").bind(film).execute(db).await.unwrap();
    let progress = json!({"position_ms": 50_000, "duration_ms": 100_000, "state": "paused"});
    assert!(app.post(&format!("/api/items/{film}/progress"), &admin, progress).await.status.is_success());
    sqlx::query("UPDATE libraries SET walked_at = 1 WHERE id = ?").bind(lib).execute(db).await.unwrap();

    std::fs::remove_file(app.media.path().join("movies/Film Two (2002)/Film Two (2002).mkv")).unwrap();
    // A change to the other film: subtitles, then a second copy of it.
    app.media_file("movies/Film One (2001)/Film One (2001).en.srt", 10);
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001).en.srt"]).await;
    file_of_its_own(&app, "movies/Film One (2001)/Film One (2001) - 720p.mkv", 3, 2000);
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001) - 720p.mkv"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    let item = app.get(&format!("/api/items/{film}"), &admin).await.body;
    assert_eq!(item["user_state"]["position_ms"], json!(50_000));
    assert_eq!(gone_titles(&app).await, 0);
    assert_eq!(scan_times(&app, lib).await.1, Some(1), "only the folder that changed was scanned");

    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One"]);
    assert_eq!(gone_titles(&app).await, 1, "kept for when it comes back");
}

/// The columns and tables of scans come to a database whichever version
/// made it: one from before files that moved kept their titles' state and
/// before changes were scanned alone, and one from between the two, either
/// way round.
#[tokio::test]
async fn a_database_from_before_either_change_is_upgraded() {
    use sqlx::migrate::Migrator;
    use sqlx::sqlite::{SqliteConnectOptions, SqlitePool};

    for without in [&["0067", "0069"][..], &["0069"], &["0067"]] {
        let dir = common::tempdir();
        let older = dir.path().join("older");
        std::fs::create_dir(&older).unwrap();
        for file in std::fs::read_dir(concat!(env!("CARGO_MANIFEST_DIR"), "/migrations")).unwrap().flatten() {
            let name = file.file_name().to_string_lossy().into_owned();
            if &name[..4] < "0067" || (&name[..4] <= "0069" && !without.contains(&&name[..4])) {
                std::fs::copy(file.path(), older.join(&name)).unwrap();
            }
        }
        let path = dir.path().join("pley.db");
        let options = SqliteConnectOptions::new().filename(&path).create_if_missing(true);
        let pool = SqlitePool::connect_with(options).await.unwrap();
        Migrator::new(older.as_path()).await.unwrap().run(&pool).await.unwrap();
        sqlx::query(
            "INSERT INTO libraries (id, name, kind, created_at, scanned_at) VALUES (1, 'Movies', 'movies', 0, 5)",
        )
        .execute(&pool)
        .await
        .unwrap();
        pool.close().await;

        let db = pley::db::Db::open(&path).await.unwrap();
        let walked: Option<i64> =
            sqlx::query_scalar("SELECT walked_at FROM libraries WHERE id = 1").fetch_one(&db.read).await.unwrap();
        // (Its last scan was of all of it, unless the column was there.)
        assert_eq!(walked, if without.contains(&"0069") { Some(5) } else { None }, "{without:?}");
        let moved: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM media_files WHERE moved_from IS NOT NULL")
            .fetch_one(&db.read)
            .await
            .unwrap();
        let gone: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM gone_items").fetch_one(&db.read).await.unwrap();
        assert_eq!((moved, gone), (0, 0), "{without:?}");
        db.close().await;
    }
}

/// A change only where scans never look (a NAS's thumbnails) starts none.
#[tokio::test]
async fn a_change_where_scans_never_look_starts_none() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    let (scanned, _) = scan_times(&app, lib).await;
    sqlx::query("UPDATE libraries SET scanned_at = 1 WHERE id = ?")
        .bind(lib)
        .execute(&app.state.db.write)
        .await
        .unwrap();
    app.media_file("movies/Film One (2001)/@eaDir/Film One (2001).mkv/SYNOFILE_THUMB_M.jpg", 10);
    changed(&app, lib, &["movies/Film One (2001)/@eaDir/Film One (2001).mkv/SYNOFILE_THUMB_M.jpg"]).await;
    assert_eq!(scan_times(&app, lib).await.0, Some(1));
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001).mkv"]).await;
    assert!(scan_times(&app, lib).await.0 >= scanned);
}

#[tokio::test]
async fn a_folder_moved_in_the_library_keeps_its_title_and_what_was_done_with_it() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("movies/Film One (2001)/Film One (2001).en.srt", 10);
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    let film = app.ids(lib, &admin).await["Film One"];
    let progress = json!({"position_ms": 50_000, "duration_ms": 100_000, "state": "paused"});
    assert!(app.post(&format!("/api/items/{film}/progress"), &admin, progress).await.status.is_success());

    let media = app.media.path();
    std::fs::create_dir_all(media.join("movies/Older")).unwrap();
    rename(&media.join("movies/Film One (2001)"), &media.join("movies/Older/Film One (2001)")).await;
    changed(&app, lib, &["movies/Film One (2001)", "movies/Older/Film One (2001)"]).await;
    assert_eq!(app.ids(lib, &admin).await["Film One"], film, "the same film");
    let item = app.get(&format!("/api/items/{film}"), &admin).await.body;
    let path = item["files"][0]["path"].as_str().unwrap().replace('\\', "/");
    assert!(path.ends_with("movies/Older/Film One (2001)/Film One (2001).mkv"), "{path}");
    assert_eq!(item["files"].as_array().unwrap().len(), 1);
    assert_eq!(item["user_state"]["position_ms"], json!(50_000));
    assert_eq!(subtitles(&app, &admin, film).await, ["eng"]);
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
}

/// A show whose seasons are in two of a library's folders: a new episode in
/// one has only that folder scanned, the show still named after its own
/// folder. Once `tvshow.nfo` files say the two folders are different shows,
/// a change in one has all of the library scanned, which reads the other's
/// too, and the two are told apart.
#[tokio::test]
async fn a_show_in_two_library_folders_is_placed_with_both() {
    let (app, admin) = app().await;
    app.media_file("tv-a/Harbor Watch/Season 01/Harbor Watch - S01E01.mkv", 1024);
    app.media_file("tv-b/Harbor Watch/Season 02/Harbor Watch - S02E01.mkv", 1024);
    app.media_file("tv-a/Glass Garden/Season 01/Glass Garden - S01E01.mkv", 1024);
    let paths = [app.media_path("tv-a"), app.media_path("tv-b")];
    let created = app.post("/api/libraries", &admin, json!({"name": "TV", "kind": "shows", "paths": paths})).await;
    let lib = created.body["id"].as_i64().unwrap();
    app.wait_for_scans().await;
    let db = &app.state.db;
    sqlx::query("UPDATE media_files SET probed = 1").execute(&db.write).await.unwrap();
    sqlx::query("UPDATE libraries SET scanned_at = 1, walked_at = 1 WHERE id = ?")
        .bind(lib)
        .execute(&db.write)
        .await
        .unwrap();
    let show = app.ids(lib, &admin).await["Harbor Watch"];
    let path_of = |id: i64| async move {
        sqlx::query_scalar::<_, String>("SELECT path FROM items WHERE id = ?")
            .bind(id)
            .fetch_one(&db.read)
            .await
            .unwrap()
    };
    let named_after = path_of(show).await;

    app.media_file("tv-b/Harbor Watch/Season 02/Harbor Watch - S02E02.mkv", 1024);
    changed(&app, lib, &["tv-b/Harbor Watch/Season 02/Harbor Watch - S02E02.mkv"]).await;
    assert_eq!(scan_times(&app, lib).await.1, Some(1), "that folder only");
    assert_eq!(listed(&app, &admin, lib).await, ["Glass Garden", "Harbor Watch"]);
    let episodes: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM items WHERE grandparent_id = ? AND kind = 'episode'")
        .bind(show)
        .fetch_one(&db.read)
        .await
        .unwrap();
    assert_eq!(episodes, 3);
    assert_eq!(path_of(show).await, named_after);

    for (folder, tvdb) in [("tv-a/Harbor Watch", 900001), ("tv-b/Harbor Watch", 900002)] {
        let nfo = format!(r#"<tvshow><uniqueid type="tvdb" default="true">{tvdb}</uniqueid></tvshow>"#);
        std::fs::write(app.media.path().join(folder).join("tvshow.nfo"), nfo).unwrap();
    }
    changed(&app, lib, &["tv-b/Harbor Watch/tvshow.nfo"]).await;
    assert!(scan_times(&app, lib).await.1 > Some(1), "all of the library");
    assert_eq!(listed(&app, &admin, lib).await, ["Glass Garden", "Harbor Watch", "Harbor Watch"]);
    assert_eq!(path_of(show).await, named_after);
}

/// Folders and a file renamed or moved while nothing watched (a share
/// another computer wrote to), then a change elsewhere in the library:
/// their titles aren't taken for deleted because where they were is gone,
/// they are found where they are now.
#[tokio::test]
async fn what_was_renamed_unnoticed_keeps_its_title_at_a_change_elsewhere() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1024);
    app.media_file("movies/Older/Film Four (2004)/Film Four (2004).mkv", 1024);
    app.media_file("movies/Loose (2003).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    let films = app.ids(lib, &admin).await;
    let progress = json!({"position_ms": 50_000, "duration_ms": 100_000, "state": "paused"});
    let moved = [
        ("Film One", "Film One (2001)", "Film One (2001) [Remux]", "Film One (2001) [Remux]/Film One (2001).mkv"),
        ("Film Three", "Film Three (2003)", "Older/Film Three (2003)", "Older/Film Three (2003)/Film Three (2003).mkv"),
        ("Loose", "Loose (2003).mkv", "Loose (2003) [Remux].mkv", "Loose (2003) [Remux].mkv"),
    ];
    let media = app.media.path().join("movies");
    for (film, from, to, _) in moved {
        let film = films[film];
        assert!(app.post(&format!("/api/items/{film}/progress"), &admin, progress.clone()).await.status.is_success());
        rename(&media.join(from), &media.join(to)).await;
    }
    app.media_file("movies/Film Two (2002)/Film Two (2002).en.srt", 10);
    changed(&app, lib, &["movies/Film Two (2002)/Film Two (2002).en.srt"]).await;
    assert_eq!(app.ids(lib, &admin).await, films, "the same films");
    for (film, _, _, now_at) in moved {
        let item = app.get(&format!("/api/items/{}", films[film]), &admin).await.body;
        assert_eq!(item["files"].as_array().unwrap().len(), 1, "{item}");
        let path = item["files"][0]["path"].as_str().unwrap().replace('\\', "/");
        assert!(path.ends_with(now_at), "{path}");
        assert_eq!(item["user_state"]["position_ms"], json!(50_000), "{film}");
    }
}

/// A library whose scans fail waits longer and longer between them: a
/// change only where scans never look, which scans nothing, doesn't end the
/// wait, and neither does a scan of where a change was that works, since
/// the whole library's may still fail.
#[tokio::test]
async fn a_change_that_scans_nothing_leaves_a_failing_library_waiting() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    // A database that can't be written to where the scan ends.
    let db = &app.state.db.write;
    sqlx::query(
        "CREATE TRIGGER scans_fail BEFORE UPDATE OF scanned_at ON libraries
         BEGIN SELECT RAISE(ABORT, 'scans fail'); END",
    )
    .execute(db)
    .await
    .unwrap();
    rescan(&app, &admin, lib).await;
    assert!(app.state.scanner.backing_off(lib, 3600), "the scan failed");
    changed(&app, lib, &["movies/Film One (2001)/@eaDir/Film One (2001).mkv/SYNOFILE_THUMB_M.jpg"]).await;
    assert!(app.state.scanner.backing_off(lib, 3600), "nothing was scanned");
    // A scan of all of it that works ends it.
    sqlx::query("DROP TRIGGER scans_fail").execute(db).await.unwrap();
    changed(&app, lib, &["movies/Film One (2001)/Film One (2001).mkv"]).await;
    assert!(app.state.scanner.backing_off(lib, 3600), "only part of it was scanned");
    rescan(&app, &admin, lib).await;
    assert!(!app.state.scanner.backing_off(lib, 3600));
}

#[tokio::test]
async fn a_library_folder_left_empty_keeps_its_titles() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    // An unmounted drive: its mount point is there, with nothing in it. It
    // is another folder than the drive's (which stays, so that it can't be
    // the same): a library folder emptied, the same folder, loses its titles
    // (`library.rs`).
    std::fs::rename(app.media.path().join("movies"), app.media.path().join("unmounted")).unwrap();
    std::fs::create_dir(app.media.path().join("movies")).unwrap();
    changed(&app, lib, &["movies/Film One (2001)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    // Or with something in it that is no media, as the whole library's scan
    // takes it: a file that says the drive isn't there, a folder left
    // behind. Every title's folder may be named as having gone.
    std::fs::write(app.media.path().join("movies/not mounted.txt"), b"x").unwrap();
    std::fs::create_dir_all(app.media.path().join("movies/Left Behind")).unwrap();
    changed(&app, lib, &["movies/Film One (2001)", "movies/Film Two (2002)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    rescan(&app, &admin, lib).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    // Gone for real when the drive holds something else: both folders went
    // from the library folder, the one not named too.
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1024);
    changed(&app, lib, &["movies/Film One (2001)", "movies/Film Three (2003)"]).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film Three"]);
}

#[tokio::test]
async fn an_episode_added_to_a_show_is_found_with_its_show() {
    let (app, admin) = app().await;
    app.media_file("tv/Show One (2015)/Season 01/Show One - S01E01.mkv", 1024);
    app.media_file("tv/Show Two (2016)/Season 01/Show Two - S01E01.mkv", 1024);
    let lib = library(&app, &admin, "shows", "tv").await;
    app.media_file("tv/Show One (2015)/Season 01/Show One - S01E02.mkv", 1024);
    app.media_file("tv/Show One (2015)/Season 02/Show One - S02E01.mkv", 1024);
    app.media_file("tv/Show Two (2016)/Season 01/Show Two - S01E02.mkv", 1024);
    changed(&app, lib, &["tv/Show One (2015)/Season 01/Show One - S01E02.mkv", "tv/Show One (2015)/Season 02"]).await;
    let shows = app.ids(lib, &admin).await;
    let count = |id: i64| {
        let app = &app;
        let admin = admin.clone();
        async move { app.get(&format!("/api/items/{id}"), &admin).await.body["leaf_count"].clone() }
    };
    assert_eq!(count(shows["Show One"]).await, json!(3));
    assert_eq!(count(shows["Show Two"]).await, json!(1), "not looked at");
}

/// Tools that put a title in its folder ask for that folder to be scanned
/// again; one the library doesn't hold has all of it scanned.
#[tokio::test]
async fn a_refresh_naming_a_folder_scans_that_folder() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    let lib = library(&app, &admin, "movies", "movies").await;
    let token = app.plex_token(&admin).await;
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1024);
    let refresh = |path: String| {
        let app = &app;
        let token = token.clone();
        async move {
            let uri = format!("/library/sections/{lib}/refresh?path={}", common::encode(&path));
            let reply = app.plex(Method::GET, &uri, &token, &[]).await;
            assert_eq!(reply.status, StatusCode::OK);
            app.wait_for_scans().await;
        }
    };
    refresh(app.media_path("movies/Film Two (2002)")).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Two"]);
    refresh("/elsewhere/Film Three (2003)".to_owned()).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three", "Film Two"]);

    // A title's folder the tool renamed, named only as it is now: the film
    // keeps what was done with it, from its one file.
    let film = app.ids(lib, &admin).await["Film Two"];
    let progress = json!({"position_ms": 30_000, "duration_ms": 100_000, "state": "paused"});
    assert!(app.post(&format!("/api/items/{film}/progress"), &admin, progress).await.status.is_success());
    let media = app.media.path();
    rename(&media.join("movies/Film Two (2002)"), &media.join("movies/Film Two (2002) [Remux]")).await;
    refresh(app.media_path("movies/Film Two (2002) [Remux]")).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film One", "Film Three", "Film Two"]);
    let item = app.get(&format!("/api/items/{film}"), &admin).await.body;
    assert_eq!(item["files"].as_array().unwrap().len(), 1, "{item}");
    assert_eq!(item["user_state"]["position_ms"], json!(30_000));

    // A folder named by way of `..`: all of the library.
    app.media_file("movies/Film Four (2004)/Film Four (2004).mkv", 1024);
    refresh(app.media_path("movies/../movies/Film Four (2004)")).await;
    assert_eq!(listed(&app, &admin, lib).await, ["Film Four", "Film One", "Film Three", "Film Two"]);
}

/// A POST to the Jellyfin-compatible API, once the scans it asked for are done.
async fn jellyfin_post(app: &TestApp, token: &str, uri: &str, body: Option<serde_json::Value>) -> StatusCode {
    let status = app.jf_raw(Method::POST, uri, &[("x-emby-token", token)], body).await.status;
    app.wait_for_scans().await;
    status
}

/// Tools that speak Jellyfin's API once they import (HolyArrs, Sonarr's and
/// Radarr's Emby connection) name the folders they changed, scanned alone;
/// a path no library holds has every library scanned, and `/Library/Refresh`
/// scans them all. Only tokens that may manage libraries ask.
#[tokio::test]
async fn jellyfin_tools_have_what_they_changed_scanned() {
    let (app, admin) = app().await;
    app.media_file("movies/Film One (2001)/Film One (2001).mkv", 1024);
    app.media_file("shows/Show One/Season 01/Show One - S01E01.mkv", 1024);
    let movies = library(&app, &admin, "movies", "movies").await;
    let shows = library(&app, &admin, "shows", "shows").await;
    let books = library(&app, &admin, "audiobooks", "books").await;
    let manager = app.compatibility_token(&admin, "manage").await;
    let player = app.jellyfin_token(&admin).await;
    app.media_file("movies/Film Two (2002)/Film Two (2002).mkv", 1024);
    app.media_file("movies/Film Three (2003)/Film Three (2003).mkv", 1024);
    app.media_file("shows/Show Two/Season 01/Show Two - S01E01.mkv", 1024);
    let updated = |paths: &[String]| {
        let updates: Vec<_> = paths.iter().map(|path| json!({"Path": path, "UpdateType": "Created"})).collect();
        Some(json!({"Updates": updates}))
    };

    let film_two = app.media_path("movies/Film Two (2002)");
    for (token, refused) in [(player.as_str(), StatusCode::FORBIDDEN), ("", StatusCode::UNAUTHORIZED)] {
        let status =
            jellyfin_post(&app, token, "/Library/Media/Updated", updated(std::slice::from_ref(&film_two))).await;
        assert_eq!(status, refused, "a token that can't manage libraries scans nothing");
        assert_eq!(jellyfin_post(&app, token, "/Library/Refresh", None).await, refused);
    }
    assert_eq!(listed(&app, &admin, movies).await, ["Film One"]);

    // Only the folder named is scanned again, in the library that holds it.
    let status = jellyfin_post(&app, &manager, "/library/media/updated", updated(&[film_two])).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, movies).await, ["Film One", "Film Two"]);
    assert_eq!(listed(&app, &admin, shows).await, ["Show One"]);
    // What Sonarr and Radarr send for the title they found in `/Items`
    // scans nothing: no path for a show, a file's name alone for a movie.
    // Nor does a body that names none.
    let found = json!({"Updates": [{"Path": null, "UpdateType": "Created"}, {}, {"Path": "/Film Three (2003).mkv"}]});
    for body in [found, json!({"Updates": []}), json!({})] {
        let status = jellyfin_post(&app, &manager, "/Library/Media/Updated", Some(body.clone())).await;
        assert_eq!(status, StatusCode::NO_CONTENT, "{body}");
    }
    let broken = jellyfin_post(&app, &manager, "/Library/Media/Updated", Some(json!({"Updates": "x"}))).await;
    assert_eq!(broken, StatusCode::BAD_REQUEST);
    assert_eq!(listed(&app, &admin, movies).await, ["Film One", "Film Two"]);

    // A path as the tool sees the disk, not as Pley does: every library.
    let elsewhere = updated(&["/elsewhere/Film Three (2003)".to_owned()]);
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Media/Updated", elsewhere).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, movies).await, ["Film One", "Film Three", "Film Two"]);
    assert_eq!(listed(&app, &admin, shows).await, ["Show One", "Show Two"]);

    // More paths than a tool names at once: every library, the list not kept.
    app.media_file("shows/Show Five/Season 01/Show Five - S01E01.mkv", 1024);
    let many: Vec<String> = (0..200).map(|n| app.media_path(&format!("movies/Film One (2001)/{n:0>100}"))).collect();
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Media/Updated", updated(&many)).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, shows).await, ["Show Five", "Show One", "Show Two"]);

    // A folder named by way of `..` is never trusted to be the one named.
    app.media_file("movies/Film Four (2004)/Film Four (2004).mkv", 1024);
    app.media_file("shows/Show Three/Season 01/Show Three - S01E01.mkv", 1024);
    let up = updated(&[app.media_path("movies/../movies/Film Four (2004)")]);
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Media/Updated", up).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, shows).await, ["Show Five", "Show One", "Show Three", "Show Two"]);

    // A folder deleted: its title goes. Once nothing reads its file: on
    // Windows a folder whose file is open can't be deleted.
    app.state.store.fingerprint_pending().await;
    std::fs::remove_dir_all(app.media.path().join("movies/Film Three (2003)")).unwrap();
    let gone =
        Some(json!({"Updates": [{"Path": app.media_path("movies/Film Three (2003)"), "UpdateType": "Deleted"}]}));
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Media/Updated", gone).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, movies).await, ["Film Four", "Film One", "Film Two"]);

    // Audiobooks, which this API doesn't list, are scanned all the same.
    app.media_file("books/Imogen Vale/Small Hours/01.mp3", 2048);
    let book = updated(&[app.media_path("books/Imogen Vale/Small Hours")]);
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Media/Updated", book).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, books).await, ["Small Hours"]);

    // Every library, as a tool asks when it can't tell which folders changed.
    app.media_file("movies/Film Five (2005)/Film Five (2005).mkv", 1024);
    app.media_file("shows/Show Four/Season 01/Show Four - S01E01.mkv", 1024);
    app.media_file("books/Imogen Vale/Long Days/01.mp3", 2048);
    assert_eq!(jellyfin_post(&app, &manager, "/Library/Refresh", None).await, StatusCode::NO_CONTENT);
    assert_eq!(listed(&app, &admin, movies).await, ["Film Five", "Film Four", "Film One", "Film Two"]);
    assert_eq!(listed(&app, &admin, shows).await, ["Show Five", "Show Four", "Show One", "Show Three", "Show Two"]);
    assert_eq!(listed(&app, &admin, books).await, ["Long Days", "Small Hours"]);
}
