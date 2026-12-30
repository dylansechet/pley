//! Movies of a library matched to the same TMDB entry are one movie, with
//! each copy a version.
//!
//! The scanner tells movies apart by their files' names: their TMDB id
//! (`{tmdb-157336}`), else their title and year. When TMDB corrects a film's
//! year or title, a download manager names the copies it fetches after with
//! the new ones, and the copies would stay two movies that metadata matches
//! to the same title. [`same_movies`] makes them one: the files and bonus
//! material go to the movie added first (one keyed by its TMDB id before
//! it), with what people did with either (watched, ratings, My List,
//! playlists, collections, labels, hand edits, track and version choices).
//! The keys the other's files made are kept in `item_aliases`, so that a
//! later scan of them finds the movie they went into.
//!
//! [`split`] undoes it when someone fixes the movie's match: each file goes
//! back to the movie its own name makes, to be matched on its own. Those
//! movies stay apart from it (`movies_apart`) even when matched to its title
//! again: an automatic match that put two films together would do it again
//! after the split. Fixing either's match by hand forgets that.

use std::path::Path;

use sqlx::SqliteConnection;

use super::LibraryRow;
use super::scanner::{ItemIds, movie_for_file, movie_key};
use crate::db::Db;
use crate::util::now;

/// Merge the movies of a library that share a TMDB id, except those kept
/// apart. Returns each movie merged with the movie it went into.
pub async fn same_movies(db: &Db, library_id: i64) -> sqlx::Result<Vec<(i64, i64)>> {
    // By TMDB id, the movie keyed by it first, then the first added.
    let rows: Vec<(i64, i64)> = sqlx::query_as(
        "SELECT tmdb_id, id FROM items
         WHERE library_id = ?1 AND kind = 'movie' AND tmdb_id IN (
             SELECT tmdb_id FROM items WHERE library_id = ?1 AND kind = 'movie' AND tmdb_id IS NOT NULL
             GROUP BY tmdb_id HAVING COUNT(*) > 1)
         ORDER BY tmdb_id, key NOT LIKE 'movie:tmdb:%', added_at, id",
    )
    .bind(library_id)
    .fetch_all(&db.read)
    .await?;
    if rows.is_empty() {
        return Ok(Vec::new());
    }
    let mut merged = Vec::new();
    let mut tx = db.write.begin().await?;
    // The movies of the TMDB id at hand that stay, which the next goes into:
    // the first it may go into, or it stays too.
    let mut tmdb = None;
    let mut kept: Vec<i64> = Vec::new();
    for (tmdb_id, id) in rows {
        if tmdb != Some(tmdb_id) {
            tmdb = Some(tmdb_id);
            kept.clear();
        }
        let mut into = None;
        for &movie in &kept {
            if mergeable(&mut tx, library_id, movie, id).await? {
                into = Some(movie);
                break;
            }
        }
        match into {
            Some(into) => {
                merge_into(&mut tx, into, id).await?;
                tracing::info!("merged movie {id} into {into}, both TMDB {tmdb_id}");
                merged.push((id, into));
            }
            None => kept.push(id),
        }
    }
    tx.commit().await?;
    // Hand edits that came with the other copies show.
    let mut into: Vec<i64> = merged.iter().map(|&(_, into)| into).collect();
    into.sort_unstable();
    into.dedup();
    crate::overrides::apply(db, &into).await?;
    Ok(merged)
}

/// Whether movie `from` goes into `into`: still matched to the same title
/// (a match may have changed since the list was read), and not kept apart
/// from it, by its own key or one merged into it.
async fn mergeable(conn: &mut SqliteConnection, library_id: i64, into: i64, from: i64) -> sqlx::Result<bool> {
    sqlx::query_scalar(
        "SELECT EXISTS (SELECT 1 FROM items a JOIN items b ON a.tmdb_id = b.tmdb_id WHERE a.id = ?2 AND b.id = ?3)
            AND NOT EXISTS (SELECT 1 FROM movies_apart p WHERE p.library_id = ?1 AND (
                (p.item_id = ?2 AND p.key IN (SELECT key FROM items WHERE id = ?3
                                              UNION ALL SELECT key FROM item_aliases WHERE item_id = ?3))
                OR (p.item_id = ?3 AND p.key IN (SELECT key FROM items WHERE id = ?2
                                                 UNION ALL SELECT key FROM item_aliases WHERE item_id = ?2))))",
    )
    .bind(library_id)
    .bind(into)
    .bind(from)
    .fetch_one(&mut *conn)
    .await
}

/// Movie `from` goes into `into`, both of one library, when a scan found its
/// files all to be `into`'s versions (copies a name once made a movie of its
/// own): what was done with it goes with them. Whether it went.
pub(super) async fn absorb(conn: &mut SqliteConnection, from: i64, into: i64) -> sqlx::Result<bool> {
    let left: bool = sqlx::query_scalar(
        "SELECT ?1 != ?2
            AND EXISTS (SELECT 1 FROM items a JOIN items b ON b.library_id = a.library_id
                        WHERE a.id = ?1 AND b.id = ?2 AND a.kind = 'movie' AND b.kind = 'movie')
            AND NOT EXISTS (SELECT 1 FROM media_files WHERE item_id = ?1)",
    )
    .bind(from)
    .bind(into)
    .fetch_one(&mut *conn)
    .await?;
    if left {
        merge_into(conn, into, from).await?;
        tracing::info!("movie {from}, whose files are versions of movie {into} now, went into it");
    }
    Ok(left)
}

/// Move everything of `from` to `into`, then delete `from`. What both have,
/// `into`'s wins, except what adds up: plays, watched, the latest position.
async fn merge_into(conn: &mut SqliteConnection, into: i64, from: i64) -> sqlx::Result<()> {
    let statements = [
        // Its files' keys now find `into`, and so do the keys of the movies
        // that went into it before.
        "INSERT INTO item_aliases (library_id, key, item_id) SELECT library_id, key, ?1 FROM items WHERE id = ?2
         ON CONFLICT(library_id, key) DO UPDATE SET item_id = excluded.item_id",
        "UPDATE item_aliases SET item_id = ?1 WHERE item_id = ?2",
        "UPDATE media_files SET item_id = ?1 WHERE item_id = ?2",
        "INSERT OR IGNORE INTO item_nfo (item_id, path, size, mtime, ids, fields, locked)
         SELECT ?1, path, size, mtime, ids, fields, locked FROM item_nfo WHERE item_id = ?2",
    ];
    for sql in statements {
        sqlx::query(sql).bind(into).bind(from).execute(&mut *conn).await?;
    }
    carry(conn, into, from).await
}

/// How a person's state of an item (`excluded`) joins their state of
/// another: the latest position, watched if either is, plays added up, the
/// latest play (or mark) and rating.
macro_rules! state_joined {
    () => {
        "ON CONFLICT(user_id, item_id) DO UPDATE SET
            position_ms = CASE WHEN excluded.updated_at > user_item_state.updated_at
                               THEN excluded.position_ms ELSE user_item_state.position_ms END,
            watched = MAX(user_item_state.watched, excluded.watched),
            play_count = user_item_state.play_count + excluded.play_count,
            last_played_at = CASE WHEN user_item_state.last_played_at IS NULL THEN excluded.last_played_at
                                  WHEN excluded.last_played_at IS NULL THEN user_item_state.last_played_at
                                  ELSE MAX(user_item_state.last_played_at, excluded.last_played_at) END,
            marked = CASE WHEN excluded.last_played_at > COALESCE(user_item_state.last_played_at, 0)
                          THEN excluded.marked ELSE user_item_state.marked END,
            rating = CASE WHEN excluded.rated_at > COALESCE(user_item_state.rated_at, 0)
                          THEN excluded.rating ELSE user_item_state.rating END,
            rated_at = CASE WHEN excluded.rated_at > COALESCE(user_item_state.rated_at, 0)
                            THEN excluded.rated_at ELSE user_item_state.rated_at END,
            updated_at = MAX(user_item_state.updated_at, excluded.updated_at)"
    };
}
pub(super) use state_joined;

/// A title matched by hand (Fix Match) is the title chosen, with the ids
/// found for it, whatever `into`'s name finds, unless `into` was matched by
/// hand too. What the edits of `into` cover was then another title's.
async fn carry_match(conn: &mut SqliteConnection, into: i64, from: i64) -> sqlx::Result<()> {
    let ids = "SELECT tmdb_id, imdb_id, tvdb_id, tvmaze_id FROM items WHERE id = ?";
    let had: Option<ItemIds> = sqlx::query_as(ids).bind(into).fetch_optional(&mut *conn).await?;
    let matched = sqlx::query(
        "UPDATE items SET tmdb_id = f.tmdb_id, imdb_id = f.imdb_id, tvdb_id = f.tvdb_id, tvmaze_id = f.tvmaze_id,
                          metadata_at = NULL
         FROM items f
         WHERE items.id = ?1 AND f.id = ?2
           AND EXISTS (SELECT 1 FROM item_overrides o WHERE o.item_id = ?2 AND o.field = ?3)
           AND NOT EXISTS (SELECT 1 FROM item_overrides m WHERE m.item_id = ?1 AND m.field = ?3)
           AND (items.tmdb_id IS NOT f.tmdb_id OR items.imdb_id IS NOT f.imdb_id OR items.tvdb_id IS NOT f.tvdb_id
                OR items.tvmaze_id IS NOT f.tvmaze_id)",
    )
    .bind(into)
    .bind(from)
    .bind(crate::overrides::MATCH)
    .execute(&mut *conn)
    .await?;
    if matched.rows_affected() == 0 {
        return Ok(());
    }
    let has: ItemIds = sqlx::query_as(ids).bind(into).fetch_one(&mut *conn).await?;
    if had.is_some_and(|had| had != ItemIds::default() && !had.shares_with(&has)) {
        crate::overrides::rematched(conn, into).await?;
    }
    Ok(())
}

/// Gives `into` what people did with `from` (watched, plays, ratings,
/// history, My List, playlists, collections, labels, hand edits, Fix Match,
/// track choices) and its bonus material, then deletes `from`. What both
/// have, `into`'s wins, except what adds up ([`state_joined`]). `into` was
/// in the library since `from` was.
pub(super) async fn carry(conn: &mut SqliteConnection, into: i64, from: i64) -> sqlx::Result<()> {
    carry_match(conn, into, from).await?;
    let statements = [
        // What was kept apart from it is from `into` too, and what was kept
        // apart from others stays apart as `into`.
        "INSERT OR IGNORE INTO movies_apart (library_id, key, item_id) SELECT library_id, key, ?1 FROM movies_apart
         WHERE item_id = ?2",
        "INSERT OR IGNORE INTO movies_apart (library_id, key, item_id)
         SELECT p.library_id, i.key, p.item_id FROM movies_apart p JOIN items f ON f.id = ?2 JOIN items i ON i.id = ?1
         WHERE p.library_id = f.library_id AND p.key = f.key AND p.item_id != ?1",
        // Bonus material.
        "UPDATE items SET parent_id = ?1 WHERE parent_id = ?2",
        concat!(
            "INSERT INTO user_item_state (user_id, item_id, position_ms, watched, play_count, last_played_at,
                                          updated_at, rating, rated_at, marked)
             SELECT user_id, ?1, position_ms, watched, play_count, last_played_at, updated_at, rating, rated_at, marked
             FROM user_item_state WHERE item_id = ?2 ",
            state_joined!()
        ),
        "UPDATE play_history SET item_id = ?1 WHERE item_id = ?2",
        "INSERT INTO watchlist (user_id, item_id, added_at) SELECT user_id, ?1, added_at FROM watchlist WHERE item_id = ?2
         ON CONFLICT(user_id, item_id) DO UPDATE SET added_at = MIN(watchlist.added_at, excluded.added_at)",
        "INSERT OR IGNORE INTO continue_watching_hidden (user_id, item_id, hidden_at)
         SELECT user_id, ?1, hidden_at FROM continue_watching_hidden WHERE item_id = ?2",
        "INSERT INTO shows_marked_watched (user_id, item_id, marked_at)
         SELECT user_id, ?1, marked_at FROM shows_marked_watched WHERE item_id = ?2
         ON CONFLICT(user_id, item_id) DO UPDATE SET marked_at = MAX(shows_marked_watched.marked_at, excluded.marked_at)",
        // In a playlist that has `into` already, `from` goes (with `from`).
        "UPDATE playlist_items SET item_id = ?1
         WHERE item_id = ?2 AND playlist_id NOT IN (SELECT playlist_id FROM playlist_items WHERE item_id = ?1)",
        "INSERT OR IGNORE INTO collection_items (collection_id, item_id, position)
         SELECT collection_id, ?1, position FROM collection_items WHERE item_id = ?2",
        "INSERT OR IGNORE INTO item_labels (item_id, label) SELECT ?1, label FROM item_labels WHERE item_id = ?2",
        "INSERT OR IGNORE INTO stream_preferences (user_id, item_id, audio_language, audio_title, subtitles,
                                                   subtitle_language, subtitle_title, subtitle_forced, updated_at)
         SELECT user_id, ?1, audio_language, audio_title, subtitles, subtitle_language, subtitle_title,
                subtitle_forced, updated_at
         FROM stream_preferences WHERE item_id = ?2",
        "INSERT OR IGNORE INTO version_picks (user_id, item_id, file_id, edition, height, updated_at)
         SELECT user_id, ?1, file_id, edition, height, updated_at FROM version_picks WHERE item_id = ?2",
        "INSERT OR IGNORE INTO version_defaults (item_id, file_id, edition, height, updated_at)
         SELECT ?1, file_id, edition, height, updated_at FROM version_defaults WHERE item_id = ?2",
        "INSERT OR IGNORE INTO item_overrides (item_id, field, value)
         SELECT ?1, field, value FROM item_overrides WHERE item_id = ?2",
        "UPDATE requests SET item_id = ?1 WHERE item_id = ?2",
        "UPDATE items SET added_at = MIN(added_at, (SELECT added_at FROM items WHERE id = ?2)), updated_at = ?3
         WHERE id = ?1",
        // Cast, genres and the rest of what is left of it go with it.
        "DELETE FROM items WHERE id = ?2",
    ];
    let now = now();
    for sql in statements {
        sqlx::query(sql).bind(into).bind(from).bind(now).execute(&mut *conn).await?;
    }
    Ok(())
}

/// The id of the last item made: those made after have higher ones.
pub(super) async fn last_item(conn: &mut SqliteConnection) -> sqlx::Result<i64> {
    sqlx::query_scalar("SELECT last FROM item_ids").fetch_one(conn).await
}

/// An item, the season or album it is in, and the show or artist.
pub(super) type Place = [Option<i64>; 3];

/// Where `item` is; `None` once it's gone.
pub(super) async fn place(conn: &mut SqliteConnection, item: i64) -> sqlx::Result<Option<Place>> {
    let found: Option<(Option<i64>, Option<i64>)> =
        sqlx::query_as("SELECT parent_id, grandparent_id FROM items WHERE id = ?")
            .bind(item)
            .fetch_optional(conn)
            .await?;
    Ok(found.map(|(parent, grandparent)| [Some(item), parent, grandparent]))
}

/// A file that was at `was` is now at `made`: those of `made` that were
/// themselves made for it (after the item `last`) get what kept people from
/// the ones the file was in, their labels and the content rating set by
/// hand. A profile kept from a title by its label isn't shown a copy of it
/// that became a title of its own. One that was in the library before has
/// labels of its own.
///
/// What only lets people in stays behind, for it was said of another title:
/// a label profiles always see (and none never sees), and a rating that is
/// above no profile's age limit. The new title is then hidden from those
/// with an age limit until its own rating is known.
pub(super) async fn keep_limits(conn: &mut SqliteConnection, made: Place, was: Place, last: i64) -> sqlx::Result<()> {
    for (made, was) in made.into_iter().zip(was) {
        let (Some(made), Some(was)) = (made, was) else { continue };
        if made <= last || made == was {
            continue;
        }
        for sql in [
            "INSERT OR IGNORE INTO item_labels (item_id, label)
             SELECT ?1, l.label FROM item_labels l
             WHERE l.item_id = ?2
               AND (NOT EXISTS (SELECT 1 FROM user_label_rules r WHERE r.label = l.label AND r.kind = 'show')
                    OR EXISTS (SELECT 1 FROM user_label_rules r WHERE r.label = l.label AND r.kind = 'hide'))",
            // Of the ratings of several titles whose files make this one,
            // the strictest: none at all, else the highest age.
            "INSERT INTO item_overrides (item_id, field, value)
             SELECT m.id, o.field, o.value
             FROM item_overrides o JOIN items w ON w.id = o.item_id JOIN items m ON m.id = ?1
             WHERE o.item_id = ?2 AND o.field = 'content_rating'
               AND (w.rating_age IS NULL
                    OR NOT EXISTS (SELECT 1 FROM users u WHERE NOT u.is_admin AND u.max_age >= w.rating_age)
                    OR EXISTS (SELECT 1 FROM users u WHERE NOT u.is_admin AND u.max_age < w.rating_age))
               AND (w.rating_age IS NULL OR w.rating_age > m.rating_age
                    OR NOT EXISTS (SELECT 1 FROM item_overrides k WHERE k.item_id = m.id AND k.field = o.field))
             ON CONFLICT (item_id, field) DO UPDATE SET value = excluded.value",
            "UPDATE items SET content_rating = w.content_rating, content_rating_country = w.content_rating_country,
                              rating_age = w.rating_age
             FROM items w JOIN item_overrides o ON o.item_id = w.id AND o.field = 'content_rating'
             WHERE items.id = ?1 AND w.id = ?2
               AND EXISTS (SELECT 1 FROM item_overrides k
                           WHERE k.item_id = ?1 AND k.field = o.field AND k.value IS o.value)",
        ] {
            sqlx::query(sql).bind(made).bind(was).execute(&mut *conn).await?;
        }
    }
    Ok(())
}

/// Before a movie is matched by hand: what it was kept apart from is
/// forgotten (the person says what it is), its files that its own key
/// doesn't make go back to the movies their names make, kept apart from it
/// (with its labels, see [`keep_limits`]), and the keys merged into it are
/// let go. Returns those movies, which have yet to be matched.
pub async fn split(db: &Db, lib: &LibraryRow, movie: i64) -> sqlx::Result<Vec<i64>> {
    let roots = lib.paths();
    let mut tx = db.write.begin().await?;
    let key: Option<String> = sqlx::query_scalar("SELECT key FROM items WHERE id = ? AND kind = 'movie'")
        .bind(movie)
        .fetch_optional(&mut *tx)
        .await?;
    let Some(key) = key else { return Ok(Vec::new()) };
    sqlx::query(
        "DELETE FROM movies_apart WHERE library_id = ?1 AND (item_id = ?2 OR key = ?3
            OR key IN (SELECT key FROM item_aliases WHERE item_id = ?2))",
    )
    .bind(lib.id)
    .bind(movie)
    .bind(&key)
    .execute(&mut *tx)
    .await?;
    let aliases = sqlx::query("DELETE FROM item_aliases WHERE item_id = ?").bind(movie).execute(&mut *tx).await?;
    if aliases.rows_affected() == 0 {
        // Never merged: nothing to split.
        tx.commit().await?;
        return Ok(Vec::new());
    }
    let files: Vec<(i64, String)> = sqlx::query_as("SELECT id, path FROM media_files WHERE item_id = ? ORDER BY id")
        .bind(movie)
        .fetch_all(&mut *tx)
        .await?;
    let rooted =
        |path: &Path| roots.iter().filter(|r| path.starts_with(r)).max_by_key(|r| r.as_os_str().len()).cloned();
    let mut leaving: Vec<(i64, String, std::path::PathBuf)> = Vec::new();
    let mut stays = false;
    for (id, path) in files {
        let path = std::path::PathBuf::from(path);
        let Some(root) = rooted(&path) else {
            stays = true;
            continue;
        };
        if movie_key(&path, &root) == key {
            stays = true;
        } else {
            leaving.push((id, path.to_string_lossy().into_owned(), root));
        }
    }
    // A movie none of whose files make its key (its own copy went) keeps its
    // first one, and with it what people did with it. That file's key stays
    // its alias, or the next scan of the file would make it a movie again
    // and leave this one without files, to be removed.
    if !stays && !leaving.is_empty() {
        let (_, path, root) = leaving.remove(0);
        sqlx::query("INSERT OR REPLACE INTO item_aliases (library_id, key, item_id) VALUES (?, ?, ?)")
            .bind(lib.id)
            .bind(movie_key(Path::new(&path), &root))
            .bind(movie)
            .execute(&mut *tx)
            .await?;
    }
    let last = last_item(&mut tx).await?;
    let mut made = Vec::new();
    for (file, path, root) in leaving {
        let duration: Option<i64> = sqlx::query_scalar("SELECT duration_ms FROM media_files WHERE id = ?")
            .bind(file)
            .fetch_one(&mut *tx)
            .await?;
        let path = Path::new(&path);
        let id = movie_for_file(&mut tx, lib.id, path, &root, duration, false).await?;
        sqlx::query("UPDATE media_files SET item_id = ? WHERE id = ?").bind(id).bind(file).execute(&mut *tx).await?;
        sqlx::query("INSERT OR IGNORE INTO movies_apart (library_id, key, item_id) VALUES (?, ?, ?)")
            .bind(lib.id)
            .bind(movie_key(path, &root))
            .bind(movie)
            .execute(&mut *tx)
            .await?;
        if id != movie && !made.contains(&id) {
            keep_limits(&mut tx, [Some(id), None, None], [Some(movie), None, None], last).await?;
            made.push(id);
        }
    }
    tx.commit().await?;
    Ok(made)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A match that comes with another item is another title's, unless the
    /// two were the same one: only then are defaults under edits its own.
    #[tokio::test]
    async fn a_match_carried_to_an_item_leaves_the_earlier_titles_defaults() {
        let dir = crate::testing::tempdir();
        let db = Db::open(&dir.path().join("pley.db")).await.unwrap();
        for sql in [
            "INSERT INTO libraries (id, name, kind, paths, created_at) VALUES (1, 'Shows', 'shows', '[]', 0)",
            "INSERT INTO items (id, library_id, kind, key, title, sort_title, tmdb_id, imdb_id, added_at, updated_at)
             VALUES (1, 1, 'show', 'a', 'A', 'a', 10, NULL, 0, 0), (2, 1, 'show', 'b', 'B', 'b', 20, NULL, 0, 0),
                    (3, 1, 'show', 'c', 'C', 'c', 30, NULL, 0, 0), (4, 1, 'show', 'd', 'D', 'd', 30, 'tt30', 0, 0)",
            "INSERT INTO item_overrides (item_id, field, value) VALUES (1, 'content_rating', 'TV-MA'),
                    (3, 'content_rating', 'TV-MA'), (2, 'match', '20'), (4, 'match', '30')",
            "INSERT INTO item_defaults (item_id, field, value) VALUES (1, 'content_rating', 'TV-G'),
                    (3, 'content_rating', 'TV-14')",
        ] {
            sqlx::query(sql).execute(&db.write).await.unwrap();
        }
        let mut tx = db.write.begin().await.unwrap();
        carry(&mut tx, 1, 2).await.unwrap();
        carry(&mut tx, 3, 4).await.unwrap();
        tx.commit().await.unwrap();
        let kept: Vec<(i64, Option<i64>, Option<String>)> = sqlx::query_as(
            "SELECT i.id, i.tmdb_id, d.value FROM items i JOIN item_defaults d ON d.item_id = i.id ORDER BY i.id",
        )
        .fetch_all(&db.read)
        .await
        .unwrap();
        assert_eq!(kept, [(1, Some(20), None), (3, Some(30), Some("TV-14".to_owned()))]);
    }
}
