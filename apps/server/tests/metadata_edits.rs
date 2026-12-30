//! Metadata edited by hand and reset to its defaults, through Pley's own API:
//! `PATCH /api/items/{id}` and `DELETE /api/items/{id}/edits`. No metadata
//! source is on, so what a reset brings back is what the server kept. The
//! tests of each source, of NFO files and of the compatible APIs have theirs.

use axum::http::StatusCode;
use serde_json::{Value, json};

use crate::common::TestApp;

struct World {
    app: TestApp,
    admin: String,
    /// A movie, with what a metadata source gave it.
    movie: i64,
    show: i64,
    season: i64,
    episode: i64,
}

async fn world() -> World {
    let app = TestApp::new().await;
    let admin = app.setup_admin().await;
    app.media_file("movies/The Quiet Harbor (2001).mkv", 1024);
    app.media_file("tv/Tidewater (2010)/Season 01/Tidewater - S01E01.mkv", 1024);
    let movies = app.library(&admin, "Movies", "movies", "movies").await;
    let tv = app.library(&admin, "TV", "shows", "tv").await;
    let movie = app.ids(movies, &admin).await["The Quiet Harbor"];
    let show = app.ids(tv, &admin).await["Tidewater"];
    let below = |id: i64| {
        let (app, admin) = (&app, &admin);
        async move {
            let children = app.get(&format!("/api/items/{id}/children"), admin).await.body;
            children["items"][0]["id"].as_i64().unwrap()
        }
    };
    let season = below(show).await;
    let episode = below(season).await;
    sqlx::query(
        "UPDATE items SET summary = 'A harbor, quiet.', rating = 7.1, rating_votes = 1200, content_rating = 'PG-13',
            content_rating_country = 'US', rating_age = 13, genres = '[\"Drama\"]' WHERE id = ?",
    )
    .bind(movie)
    .execute(&app.state.db.write)
    .await
    .unwrap();
    World { app, admin, movie, show, season, episode }
}

impl World {
    async fn edit(&self, id: i64, changes: Value) -> Value {
        let edited = self.app.patch(&format!("/api/items/{id}"), &self.admin, changes).await;
        assert_eq!(edited.status, StatusCode::OK, "{}", edited.text());
        edited.body
    }

    async fn refused(&self, id: i64, changes: Value) {
        let edited = self.app.patch(&format!("/api/items/{id}"), &self.admin, changes.clone()).await;
        assert_eq!(edited.status, StatusCode::BAD_REQUEST, "{changes}: {}", edited.text());
    }

    /// The votes the movie's rating stands on, and the age its content
    /// rating is for.
    async fn votes_and_age(&self) -> (Option<i64>, Option<i64>) {
        sqlx::query_as("SELECT rating_votes, rating_age FROM items WHERE id = ?")
            .bind(self.movie)
            .fetch_one(&self.app.state.db.read)
            .await
            .unwrap()
    }
}

#[tokio::test]
async fn a_rating_is_edited_locked_and_reset() {
    let w = world().await;
    let edited = w.edit(w.movie, json!({"rating": 9.25})).await;
    assert_eq!((&edited["rating"], &edited["locked_fields"]), (&json!(9.25), &json!(["rating"])));
    assert_eq!(w.votes_and_age().await.0, None, "nobody voted for it");

    // Kept through a scan that writes the item again.
    let library = edited["library_id"].as_i64().unwrap();
    w.app.media_file("movies/The Quiet Harbor (2001).mkv", 4096);
    w.app.post(&format!("/api/libraries/{library}/scan"), &w.admin, json!({"force": true})).await;
    w.app.wait_for_scans().await;
    let scanned = w.app.get(&format!("/api/items/{}", w.movie), &w.admin).await.body;
    assert_eq!((&scanned["rating"], &scanned["locked_fields"]), (&json!(9.25), &json!(["rating"])));

    // Edited again, the default is still the source's.
    w.edit(w.movie, json!({"rating": 3})).await;
    let reset = w.edit(w.movie, json!({"rating": null})).await;
    assert_eq!((&reset["rating"], &reset["locked_fields"]), (&json!(7.1), &json!([])));
    assert_eq!(w.votes_and_age().await.0, Some(1200));

    // The ends of the scale; shows and episodes have one too, seasons don't.
    for (id, rating) in [(w.movie, 0.0), (w.show, 10.0), (w.episode, 8.8)] {
        let edited = w.edit(id, json!({"rating": rating})).await;
        assert_eq!((&edited["rating"], &edited["locked_fields"]), (&json!(rating), &json!(["rating"])));
    }
    assert_eq!(w.edit(w.show, json!({"rating": null})).await["rating"], Value::Null, "it had none");
    w.refused(w.season, json!({"rating": 8})).await;
    w.refused(w.season, json!({"lock": ["rating"]})).await;
    for wrong in [json!(10.1), json!(-1), json!("good"), json!("NaN"), json!(true), json!([8])] {
        w.refused(w.episode, json!({"rating": wrong})).await;
    }
}

#[tokio::test]
async fn a_field_is_emptied_or_locked_as_it_is() {
    let w = world().await;
    // Emptied, and kept so.
    let emptied = json!({"rating": "", "summary": "", "content_rating": "", "genres": []});
    let edited = w.edit(w.movie, emptied).await;
    assert_eq!((&edited["rating"], &edited["summary"]), (&Value::Null, &Value::Null));
    assert_eq!((&edited["content_rating"], &edited["genres"]), (&Value::Null, &json!([])));
    assert_eq!(edited["locked_fields"], json!(["content_rating", "genres", "rating", "summary"]));
    assert_eq!(w.votes_and_age().await, (None, None));
    // A title has to be something.
    w.refused(w.movie, json!({"title": ""})).await;
    w.refused(w.movie, json!({"sort_title": "Harbor", "title": " "})).await;
    w.refused(w.movie, json!({"sort_title": ""})).await;

    let reset = w.edit(w.movie, json!({"content_rating": null, "rating": null, "summary": null, "genres": null})).await;
    assert_eq!((&reset["rating"], &reset["summary"]), (&json!(7.1), &json!("A harbor, quiet.")));
    assert_eq!((&reset["content_rating"], &reset["genres"]), (&json!("PG-13"), &json!(["Drama"])));
    assert_eq!(w.votes_and_age().await, (Some(1200), Some(13)), "with what goes with them");

    // Locked as they are, empty ones too; a value in the same request wins.
    let locked = w.edit(w.movie, json!({"lock": ["rating", "content_rating", "tagline", "year"], "year": 2002})).await;
    assert_eq!(locked["locked_fields"], json!(["content_rating", "rating", "tagline", "year"]));
    assert_eq!((&locked["rating"], &locked["year"], &locked["tagline"]), (&json!(7.1), &json!(2002), &Value::Null));
    assert_eq!((&locked["content_rating"], &locked["content_rating_country"]), (&json!("PG-13"), &json!("US")));
    assert_eq!(w.votes_and_age().await.1, Some(13));

    for wrong in [json!("rating"), json!([3]), json!(["path"]), json!(["poster"]), json!(["match"]), json!(["series"])]
    {
        w.refused(w.movie, json!({"lock": wrong, "summary": "Not written."})).await;
    }
    let movie = w.app.get(&format!("/api/items/{}", w.movie), &w.admin).await.body;
    assert_eq!(movie["summary"], json!("A harbor, quiet."), "a refused edit changes nothing");
}

#[tokio::test]
async fn a_title_and_its_sort_title_are_reset_apart() {
    let w = world().await;
    let names =
        |item: &Value| (item["title"].as_str().unwrap().to_owned(), item["sort_title"].as_str().unwrap().to_owned());
    let expect = |title: &str, sort: &str| (title.to_owned(), sort.to_owned());

    let edited = w.edit(w.movie, json!({"title": "A Loud Harbor"})).await;
    assert_eq!(names(&edited), expect("A Loud Harbor", "loud harbor"));
    let edited = w.edit(w.movie, json!({"sort_title": "zz harbor"})).await;
    assert_eq!(names(&edited), expect("A Loud Harbor", "zz harbor"));
    // The title goes back; the sort title was edited by itself.
    let reset = w.edit(w.movie, json!({"title": null})).await;
    assert_eq!(names(&reset), expect("The Quiet Harbor", "zz harbor"));
    let reset = w.edit(w.movie, json!({"sort_title": null})).await;
    assert_eq!(names(&reset), expect("The Quiet Harbor", "quiet harbor"));

    // The other way round: without its own, it is made from the title again.
    w.edit(w.movie, json!({"sort_title": "zz harbor"})).await;
    w.edit(w.movie, json!({"title": "A Loud Harbor"})).await;
    let reset = w.edit(w.movie, json!({"sort_title": null})).await;
    assert_eq!(names(&reset), expect("A Loud Harbor", "loud harbor"));
    let reset = w.edit(w.movie, json!({"title": null})).await;
    assert_eq!(names(&reset), expect("The Quiet Harbor", "quiet harbor"));
    let left: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM item_defaults").fetch_one(&w.app.state.db.read).await.unwrap();
    assert_eq!(left, 0, "nothing is kept of a field that isn't edited");
}

/// A title locked without a change is sorted as it was, whatever that was
/// made from.
#[tokio::test]
async fn a_title_locked_as_it_is_keeps_its_place() {
    let w = world().await;
    sqlx::query("UPDATE items SET sort_title = 'harbor 1' WHERE id = ?")
        .bind(w.movie)
        .execute(&w.app.state.db.write)
        .await
        .unwrap();
    for id in [w.movie, w.season] {
        let before = w.app.get(&format!("/api/items/{id}"), &w.admin).await.body;
        let locked = w.edit(id, json!({"lock": ["title"]})).await;
        assert_eq!(locked["locked_fields"], json!(["title"]));
        assert_eq!((&locked["title"], &locked["sort_title"]), (&before["title"], &before["sort_title"]));
        // Changed, it sorts by itself; reset, as before.
        assert_eq!(w.edit(id, json!({"title": "The Pier"})).await["sort_title"], json!("pier"));
        assert_eq!(w.edit(id, json!({"title": null})).await["sort_title"], before["sort_title"]);
    }
}

#[tokio::test]
async fn every_edit_is_reset_at_once() {
    let w = world().await;
    let edits = format!("/api/items/{}/edits", w.movie);
    // None yet: the answer is the item as it is.
    let untouched = w.app.delete(&edits, &w.admin).await;
    assert_eq!((untouched.status, &untouched.body["rating"]), (StatusCode::OK, &json!(7.1)));

    w.edit(
        w.movie,
        json!({"title": "Mine", "rating": 1, "summary": "", "content_rating": "GB:18", "lock": ["genres"], "labels": ["Coast"]}),
    )
    .await;
    // A picture chosen by hand is one of the other edits: it stays.
    sqlx::query("INSERT INTO item_overrides (item_id, field, value) VALUES (?, 'poster', 'mine.jpg')")
        .bind(w.movie)
        .execute(&w.app.state.db.write)
        .await
        .unwrap();
    let reset = w.app.delete(&edits, &w.admin).await;
    assert_eq!(reset.status, StatusCode::OK, "{}", reset.text());
    let movie = &reset.body;
    assert_eq!((&movie["title"], &movie["sort_title"]), (&json!("The Quiet Harbor"), &json!("quiet harbor")));
    assert_eq!((&movie["rating"], &movie["summary"]), (&json!(7.1), &json!("A harbor, quiet.")));
    assert_eq!((&movie["content_rating"], &movie["content_rating_country"]), (&json!("PG-13"), &json!("US")));
    assert_eq!((&movie["locked_fields"], &movie["labels"]), (&json!(["poster"]), &json!(["Coast"])));
    assert_eq!(w.votes_and_age().await, (Some(1200), Some(13)));

    // An administrator's work, on an item that is there.
    let (viewer, _) = w.app.user(&w.admin, "viewer", json!({})).await;
    assert_eq!(w.app.delete(&edits, &viewer).await.status, StatusCode::FORBIDDEN);
    assert_eq!(w.app.delete("/api/items/999999/edits", &w.admin).await.status, StatusCode::NOT_FOUND);
}

/// Edits made before the server kept defaults: the field stays as it is
/// until the next refresh fills it, as it did then.
#[tokio::test]
async fn an_edit_with_no_known_default_stays_until_a_refresh() {
    let w = world().await;
    w.edit(w.movie, json!({"summary": "Mine."})).await;
    sqlx::query("DELETE FROM item_defaults").execute(&w.app.state.db.write).await.unwrap();
    let reset = w.edit(w.movie, json!({"summary": null})).await;
    assert_eq!((&reset["summary"], &reset["locked_fields"]), (&json!("Mine."), &json!([])));
}
