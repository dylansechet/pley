//! Hand-edited metadata, over what NFO files say. Each edited field is
//! stored as an override and written back onto the item after every
//! metadata refresh and scan, so the metadata agent never undoes an edit.
//! An item's NFO file (see [`crate::library::nfo`]) is written the same
//! way, first: it wins over the online source, and hand edits win over it.
//!
//! What an edit covers is kept beside it (`item_defaults`): what the source
//! gave when the field was first edited, and gives in each refresh since.
//! Resetting the field puts that back at once, whether or not a source can
//! be asked again. The refresh that follows brings anything newer.

use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};

use sqlx::{Row, SqliteConnection};

use crate::db::Db;
use crate::error::AppError;
use crate::library::nfo::{NfoFields, NfoIds};
use crate::library::scanner::{ItemIds, nfo_describes};
use crate::util::{now, sort_title};

/// Editable fields and their item columns.
pub const FIELDS: &[&str] = &[
    "title",
    "sort_title",
    "original_title",
    "year",
    "summary",
    "tagline",
    "studio",
    "content_rating",
    "rating",
    "release_date",
    "genres",
    "poster",
    "backdrop",
    "thumb",
    "authors",
    "narrators",
    "series",
    "series_index",
];

/// The fields that are pictures: chosen, uploaded and reset one by one
/// (`api/editing.rs`), never typed.
pub const PICTURES: &[&str] = &["poster", "backdrop", "thumb"];

/// The kinds of item with a `rating`, the one from 0 to 10 their source
/// gives (a user's own stars are `user_item_state.rating`).
pub const RATED: &[&str] = &["movie", "show", "episode"];

/// The fields only audiobooks have: who wrote and reads a book, its series
/// and its place in it.
pub const BOOK_FIELDS: &[&str] = &["authors", "narrators", "series", "series_index"];

/// Not a field: Fix Match keeps the match chosen here (a TMDB id, or a
/// book's work or ASIN), so that an NFO file's ids, the search or a file's
/// ASIN don't undo it. Dropping it (as a field is unlocked) hands the match
/// back to them.
pub const MATCH: &str = "match";

/// Names an audiobook keeps, and the characters of a name or a series: as
/// many as scans and metadata sources keep.
const MAX_NAMES: usize = 50;
const MAX_NAME: usize = 500;

/// Item columns that are written here: the editable fields, and the country
/// and age that go with a content rating.
const COLUMNS: &[&str] = &[
    "title",
    "sort_title",
    "original_title",
    "year",
    "summary",
    "tagline",
    "studio",
    "content_rating",
    "release_date",
    "genres",
    "poster",
    "backdrop",
    "thumb",
    "authors",
    "narrators",
    "series",
    "series_index",
    "rating",
    "content_rating_country",
    "rating_age",
];

/// Items looked up at a time.
const CHUNK: usize = 500;

/// Whether an empty value empties `field`, and keeps it so. An item always
/// has a title and a sort title.
fn can_be_empty(field: &str) -> bool {
    FIELDS.contains(&field) && !PICTURES.contains(&field) && !matches!(field, "title" | "sort_title")
}

/// Refuses a field that items of `kind` don't have.
pub fn validate_kind(field: &str, kind: &str) -> Result<(), AppError> {
    if BOOK_FIELDS.contains(&field) && kind != "audiobook" {
        return Err(AppError::bad_request(format!("only audiobooks have '{field}'")));
    }
    if field == "rating" && !RATED.contains(&kind) {
        return Err(AppError::bad_request("only movies, shows and episodes have a 'rating'"));
    }
    Ok(())
}

pub fn validate(field: &str, value: Option<&str>) -> Result<(), AppError> {
    if field == MATCH {
        return match value {
            None => Ok(()),
            Some(_) => Err(AppError::bad_request("the match is chosen with Fix Match")),
        };
    }
    if !FIELDS.contains(&field) {
        return Err(AppError::bad_request(format!("'{field}' can't be edited")));
    }
    let Some(value) = value else { return Ok(()) };
    if value.is_empty() && can_be_empty(field) {
        return Ok(());
    }
    match field {
        "title" if value.trim().is_empty() => Err(AppError::bad_request("the title can't be empty")),
        "sort_title" if value.trim().is_empty() => Err(AppError::bad_request("the sort title can't be empty")),
        "year" if value.parse::<i64>().map_or(true, |y| !(1800..=2200).contains(&y)) => {
            Err(AppError::bad_request("the year must be a number like 1999"))
        }
        "rating" if value.parse::<f64>().map_or(true, |r| !(0.0..=10.0).contains(&r)) => {
            Err(AppError::bad_request("the rating must be a number from 0 to 10"))
        }
        "release_date" if !looks_like_date(value) => Err(AppError::bad_request("dates look like 1999-03-31")),
        "genres" if serde_json::from_str::<Vec<String>>(value).is_err() => {
            Err(AppError::bad_request("genres must be a JSON list of names"))
        }
        "authors" | "narrators" => match serde_json::from_str::<Vec<String>>(value) {
            Ok(names) if names.len() <= MAX_NAMES && names.iter().all(|n| n.chars().count() <= MAX_NAME) => Ok(()),
            Ok(_) => Err(AppError::bad_request(format!("at most {MAX_NAMES} names of {MAX_NAME} characters"))),
            Err(_) => Err(AppError::bad_request(format!("{field} must be a JSON list of names"))),
        },
        "series" if value.chars().count() > MAX_NAME => {
            Err(AppError::bad_request(format!("a series' name has at most {MAX_NAME} characters")))
        }
        "series_index" if value.parse::<f64>().map_or(true, |n| !(0.0..=100_000.0).contains(&n)) => {
            Err(AppError::bad_request("the place in the series must be a number like 2 or 2.5"))
        }
        _ => Ok(()),
    }
}

fn looks_like_date(value: &str) -> bool {
    let b = value.as_bytes();
    b.len() == 10 && b[4] == b'-' && b[7] == b'-' && value.split('-').all(|p| p.chars().all(|c| c.is_ascii_digit()))
}

/// Fields of an item that are overridden (and [`MATCH`] after Fix Match).
pub async fn locked_fields(db: &Db, item_id: i64) -> sqlx::Result<Vec<String>> {
    sqlx::query_scalar("SELECT field FROM item_overrides WHERE item_id = ? ORDER BY field")
        .bind(item_id)
        .fetch_all(&db.read)
        .await
}

/// An item's NFO file as the last scan read it, with the item's ids.
#[derive(sqlx::FromRow)]
struct ItemNfo {
    item_id: i64,
    kind: String,
    fields: String,
    ids: String,
    #[sqlx(flatten)]
    matched: ItemIds,
}

const NFO_OF_ITEMS: &str = "SELECT n.item_id, i.kind, n.fields, n.ids, i.tmdb_id, i.imdb_id, i.tvdb_id, i.tvmaze_id
     FROM item_nfo n JOIN items i ON i.id = n.item_id";

impl ItemNfo {
    /// The item's kind and the fields of its NFO file, unless the file
    /// describes another title than the one the item is matched to (with
    /// Fix Match): its title or summary would be wrong there.
    fn fields(self) -> Option<(String, NfoFields)> {
        let ids = serde_json::from_str::<NfoIds>(&self.ids).ok()?;
        if !nfo_describes(&self.kind, &self.matched, &ids) {
            return None;
        }
        Some((self.kind, serde_json::from_str(&self.fields).ok()?))
    }
}

/// Fields of an item that its NFO file sets, named as [`FIELDS`] are.
pub async fn nfo_fields(db: &Db, item_id: i64) -> sqlx::Result<Vec<String>> {
    let sql = format!("{NFO_OF_ITEMS} WHERE n.item_id = ?");
    let row: Option<ItemNfo> = sqlx::query_as(sqlx::AssertSqlSafe(sql)).bind(item_id).fetch_optional(&db.read).await?;
    let Some((kind, fields)) = row.and_then(ItemNfo::fields) else { return Ok(Vec::new()) };
    let mut names: Vec<String> = nfo_values(&kind, &fields, "US")
        .into_iter()
        // A sort title made from the NFO file's title isn't one it gives,
        // and a rating's country is part of the rating.
        .filter(|(column, _)| *column != "sort_title" || fields.sort_title.is_some())
        .filter(|(column, _)| *column != "content_rating_country")
        .map(|(column, _)| column.to_owned())
        .collect();
    names.sort();
    Ok(names)
}

/// The item columns an NFO file's fields write, and their values. A
/// season's gives its title and summary only: its sort title stays its
/// number. Of several countries' ratings, `region`'s is taken (see
/// [`NfoFields::rating_in`]).
pub fn nfo_values(kind: &str, nfo: &NfoFields, region: &str) -> Vec<(&'static str, String)> {
    let mut values = vec![("title", nfo.title.clone()), ("summary", nfo.summary.clone())];
    if kind != "season" {
        let rating = nfo.rating_in(region);
        values.extend([
            ("sort_title", nfo.sort_title.clone().or_else(|| nfo.title.as_deref().map(sort_title))),
            ("original_title", nfo.original_title.clone()),
            ("year", nfo.year.map(|y| y.to_string())),
            ("release_date", nfo.release_date.clone()),
            ("tagline", nfo.tagline.clone()),
            ("content_rating", rating.map(|(_, rating)| rating.to_owned())),
            ("content_rating_country", rating.and_then(|(country, _)| country).map(str::to_owned)),
            ("genres", (!nfo.genres.is_empty()).then(|| serde_json::to_string(&nfo.genres).unwrap_or_default())),
            ("studio", nfo.studio.clone()),
            ("rating", nfo.rating.map(|r| r.to_string())),
        ]);
    }
    values.into_iter().filter_map(|(column, value)| Some((column, value?))).collect()
}

/// After Fix Match: when the item's NFO file describes another title than
/// the one chosen, what it set gives way. Its fields still on the item are
/// emptied for the refresh to fill (TVmaze and TheTVDB keep what they have
/// no value for), but the title, which every source gives; and its lockdata
/// goes, so that the chosen title is fetched.
pub async fn nfo_set_aside(db: &Db, item_id: i64) -> sqlx::Result<()> {
    let sql = format!("{NFO_OF_ITEMS} WHERE n.item_id = ?");
    let row: Option<ItemNfo> = sqlx::query_as(sqlx::AssertSqlSafe(sql)).bind(item_id).fetch_optional(&db.read).await?;
    let Some(nfo) = row else { return Ok(()) };
    let Ok(ids) = serde_json::from_str::<NfoIds>(&nfo.ids) else { return Ok(()) };
    if nfo_describes(&nfo.kind, &nfo.matched, &ids) {
        return Ok(());
    }
    let fields = serde_json::from_str::<NfoFields>(&nfo.fields).unwrap_or_default();
    let region = crate::ratings::region(db).await?;
    let mut tx = db.write.begin().await?;
    for (column, value) in nfo_values(&nfo.kind, &fields, &region) {
        if matches!(column, "title" | "sort_title" | "content_rating_country") {
            continue;
        }
        // `column` comes from `nfo_values`, so formatting it into SQL is
        // safe. Only what still holds the NFO file's value is emptied.
        let age = if column == "content_rating" { ", content_rating_country = NULL, rating_age = NULL" } else { "" };
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE items SET {column} = NULL{age} WHERE id = ? AND {column} IS ?"
        )))
        .bind(item_id)
        .bind(&value)
        .execute(&mut *tx)
        .await?;
        default_gone(&mut tx, item_id, column, &value, None).await?;
    }
    sqlx::query(
        "UPDATE items SET metadata_locked = 0
         WHERE id = ? AND EXISTS (SELECT 1 FROM item_nfo n WHERE n.item_id = items.id AND n.locked)",
    )
    .bind(item_id)
    .execute(&mut *tx)
    .await?;
    tx.commit().await
}

/// The item columns an edit of `field` covers. A title's sort title is made
/// from it, a content rating is read with its country, and a rating stands
/// on a number of votes. Pictures and the match are reset in their own way.
fn covers(field: &str) -> &'static [&'static str] {
    match field {
        "title" => &["title", "sort_title"],
        "content_rating" => &["content_rating", "content_rating_country"],
        "rating" => &["rating", "rating_votes"],
        field if PICTURES.contains(&field) => &[],
        field => FIELDS.iter().find(|f| **f == field).map(std::slice::from_ref).unwrap_or_default(),
    }
}

/// The columns that an edit of `field` covers alone, beside the item's other
/// edits: its sort title goes by its title's edit as well as by its own.
fn covers_alone<'a>(field: &'a str, others: &'a BTreeSet<String>) -> impl Iterator<Item = &'static str> + 'a {
    let sorted_by_another = others.iter().any(|other| other != field && covers(other).contains(&"sort_title"));
    covers(field).iter().copied().filter(move |column| *column != "sort_title" || !sorted_by_another)
}

/// Keeps what `column` of an item holds as its default, while `edited` (a
/// column too) holds anything but `edit`.
async fn keep_default(
    conn: &mut SqliteConnection,
    item_id: i64,
    column: &'static str,
    edited: &'static str,
    edit: Option<&str>,
) -> sqlx::Result<()> {
    // Both are column names of `covers` or COLUMNS, so formatting them into
    // SQL is safe.
    sqlx::query(sqlx::AssertSqlSafe(format!(
        "INSERT INTO item_defaults (item_id, field, value)
         SELECT id, '{column}', CAST({column} AS TEXT) FROM items WHERE id = ? AND {edited} IS NOT ?
         ON CONFLICT (item_id, field) DO UPDATE SET value = excluded.value"
    )))
    .bind(item_id)
    .bind(edit)
    .execute(conn)
    .await?;
    Ok(())
}

/// Puts back what `field` had before it was edited, `others` being the
/// item's edits that stay. A column whose default isn't known stays as it is
/// for the next refresh to fill.
async fn restore_defaults(
    conn: &mut SqliteConnection,
    item_id: i64,
    field: &str,
    others: &BTreeSet<String>,
    region: &str,
) -> sqlx::Result<()> {
    for column in covers_alone(field, others) {
        // `column` comes from `covers`, so formatting it into SQL is safe.
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE items SET {column} = d.value, updated_at = ?
             FROM item_defaults d WHERE d.item_id = items.id AND d.field = '{column}' AND items.id = ?"
        )))
        .bind(now())
        .bind(item_id)
        .execute(&mut *conn)
        .await?;
        forget_default(conn, item_id, column).await?;
    }
    if field == "content_rating" {
        let (kind, rating, country): (String, Option<String>, Option<String>) =
            sqlx::query_as("SELECT kind, content_rating, content_rating_country FROM items WHERE id = ?")
                .bind(item_id)
                .fetch_one(&mut *conn)
                .await?;
        let age = age_of(rating.as_deref(), country.as_deref(), region, &kind);
        sqlx::query("UPDATE items SET rating_age = ? WHERE id = ?").bind(age).bind(item_id).execute(conn).await?;
    }
    Ok(())
}

async fn forget_default(conn: &mut SqliteConnection, item_id: i64, column: &str) -> sqlx::Result<()> {
    sqlx::query("DELETE FROM item_defaults WHERE item_id = ? AND field = ?")
        .bind(item_id)
        .bind(column)
        .execute(conn)
        .await?;
    Ok(())
}

/// A refresh wrote `columns` of an item, in this transaction: what they hold
/// is what the source gives now, and so the default of those edited by hand,
/// also where it is the same as the edit ([`write`] can't tell that one from
/// the edit itself). Not one the source had no value for, which was left as
/// it was.
pub(crate) async fn keep_given(conn: &mut SqliteConnection, item_id: i64, columns: &[&str]) -> sqlx::Result<()> {
    for field in edited(conn, item_id).await? {
        for &column in covers(&field).iter().filter(|column| columns.contains(column)) {
            // Whatever it holds: `id` is never NULL.
            keep_default(conn, item_id, column, "id", None).await?;
        }
    }
    Ok(())
}

/// The content rating an item's source gives now, with its country: the
/// default of one edited by hand, which a refresh leaves on the item
/// ([`RATING_LOCKED`]).
pub(crate) async fn keep_content_rating(
    conn: &mut SqliteConnection,
    item_id: i64,
    rating: Option<&str>,
    country: Option<&str>,
) -> sqlx::Result<()> {
    for (column, value) in [("content_rating", rating), ("content_rating_country", country)] {
        sqlx::query(
            "INSERT INTO item_defaults (item_id, field, value)
             SELECT item_id, ?1, ?2 FROM item_overrides WHERE item_id = ?3 AND field = 'content_rating'
             ON CONFLICT (item_id, field) DO UPDATE SET value = excluded.value",
        )
        .bind(column)
        .bind(value)
        .bind(item_id)
        .execute(&mut *conn)
        .await?;
    }
    Ok(())
}

/// A book's source gives `values` (a column and its value), which fill in
/// only what the book lacks: likewise the defaults under its edits, as
/// reading its files again leaves them. A place in a series goes with the
/// series it is of.
pub(crate) async fn fill_defaults(
    conn: &mut SqliteConnection,
    item_id: i64,
    values: &[(&'static str, Option<String>)],
) -> sqlx::Result<()> {
    let given = |column: &str| values.iter().find(|(c, _)| *c == column).and_then(|(_, value)| value.as_deref());
    let series: Option<String> = sqlx::query_scalar(
        "SELECT CASE WHEN d.item_id IS NULL THEN i.series ELSE d.value END
         FROM items i LEFT JOIN item_defaults d ON d.item_id = i.id AND d.field = 'series' WHERE i.id = ?",
    )
    .bind(item_id)
    .fetch_optional(&mut *conn)
    .await?
    .flatten();
    let same_series =
        series.is_none_or(|own| given("series").is_some_and(|given| own.to_lowercase() == given.to_lowercase()));
    for (column, value) in values {
        let Some(value) = value else { continue };
        if *column == "series_index" && !same_series {
            continue;
        }
        sqlx::query(
            "UPDATE item_defaults SET value = ? WHERE item_id = ? AND field = ?
                AND (value IS NULL OR (field IN ('authors', 'narrators') AND value IN ('[]', '[\"Unknown Author\"]')))",
        )
        .bind(value)
        .bind(item_id)
        .bind(*column)
        .execute(&mut *conn)
        .await?;
    }
    Ok(())
}

/// An item's NFO file no longer sets `column` to `set`: where that is the
/// default under an edit, `back` is.
pub(crate) async fn default_gone(
    conn: &mut SqliteConnection,
    item_id: i64,
    column: &str,
    set: &str,
    back: Option<&str>,
) -> sqlx::Result<()> {
    // A rating of 7 is "7.0" as the items table has it.
    let gone = sqlx::query(
        "UPDATE item_defaults SET value = ?1 WHERE item_id = ?2 AND field = ?3
            AND (value = ?4 OR (field = 'rating' AND CAST(value AS REAL) = CAST(?4 AS REAL)))",
    )
    .bind(back)
    .bind(item_id)
    .bind(column)
    .bind(set)
    .execute(&mut *conn)
    .await?
    .rows_affected()
        > 0;
    if gone && column == "content_rating" {
        sqlx::query("UPDATE item_defaults SET value = NULL WHERE item_id = ? AND field = 'content_rating_country'")
            .bind(item_id)
            .execute(conn)
            .await?;
    }
    Ok(())
}

/// Item `item_id` is another title now, or is about to be: what its edits
/// cover, and those of its seasons and episodes, was the earlier one's. A
/// field reset before the refresh is empty rather than that title's (whose
/// content rating could let in profiles this one is kept from); the title,
/// which is never empty, stays.
pub(crate) async fn rematched(conn: &mut SqliteConnection, item_id: i64) -> sqlx::Result<()> {
    for change in [
        "DELETE FROM item_defaults WHERE field IN ('title', 'sort_title') AND",
        "UPDATE item_defaults SET value = NULL WHERE",
    ] {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "{change} item_id IN (SELECT id FROM items WHERE id = ?1 OR parent_id = ?1 OR grandparent_id = ?1)"
        )))
        .bind(item_id)
        .execute(&mut *conn)
        .await?;
    }
    Ok(())
}

/// The fields of an item edited by hand, in a transaction that changes them.
async fn edited(conn: &mut SqliteConnection, item_id: i64) -> sqlx::Result<BTreeSet<String>> {
    let fields: Vec<String> =
        sqlx::query_scalar("SELECT field FROM item_overrides WHERE item_id = ?").bind(item_id).fetch_all(conn).await?;
    Ok(fields.into_iter().collect())
}

async fn drop_override(conn: &mut SqliteConnection, item_id: i64, field: &str) -> sqlx::Result<()> {
    sqlx::query("DELETE FROM item_overrides WHERE item_id = ? AND field = ?")
        .bind(item_id)
        .bind(field)
        .execute(conn)
        .await?;
    Ok(())
}

/// Store (`Some`; an empty one empties the field) or reset (`None`)
/// overrides, then apply them.
pub async fn set(db: &Db, item_id: i64, changes: &[(String, Option<String>)]) -> sqlx::Result<()> {
    let region = crate::ratings::region(db).await?;
    let mut tx = db.write.begin().await?;
    let mut fields = edited(&mut tx, item_id).await?;
    for (field, value) in changes {
        match value {
            Some(value) => {
                if fields.insert(field.clone()) {
                    for column in covers_alone(field, &fields) {
                        // Whatever it holds: `id` is never NULL.
                        keep_default(&mut tx, item_id, column, "id", None).await?;
                    }
                }
                sqlx::query(
                    "INSERT INTO item_overrides (item_id, field, value) VALUES (?, ?, ?)
                     ON CONFLICT(item_id, field) DO UPDATE SET value = excluded.value",
                )
                .bind(item_id)
                .bind(field)
                .bind(Some(value).filter(|v| !v.is_empty() || !can_be_empty(field)))
                .execute(&mut *tx)
                .await?;
            }
            None => {
                if fields.remove(field) {
                    drop_override(&mut tx, item_id, field).await?;
                    if field == MATCH {
                        rematched(&mut tx, item_id).await?;
                    } else {
                        restore_defaults(&mut tx, item_id, field, &fields, &region).await?;
                    }
                }
            }
        }
    }
    // What these fields held is another edit's, or kept as a default above.
    let known: Vec<&str> = changes.iter().map(|(field, _)| field.as_str()).collect();
    write(&mut tx, &[item_id], &known, &region).await?;
    tx.commit().await
}

/// Give up the edits of `fields` but leave what they hold, for the next
/// refresh to replace.
pub async fn release(db: &Db, item_id: i64, fields: &[&str]) -> sqlx::Result<()> {
    let region = crate::ratings::region(db).await?;
    let mut tx = db.write.begin().await?;
    let mut others = edited(&mut tx, item_id).await?;
    for field in fields {
        others.remove(*field);
        drop_override(&mut tx, item_id, field).await?;
        for column in covers_alone(field, &others) {
            forget_default(&mut tx, item_id, column).await?;
        }
    }
    write(&mut tx, &[item_id], &[], &region).await?;
    tx.commit().await
}

/// What `field` of an item holds, as the edit that keeps it so: a content
/// rating with its country ("GB:15"), and an empty value for none.
pub async fn current(db: &Db, item_id: i64, field: &str) -> sqlx::Result<String> {
    let Some(column) = FIELDS.iter().find(|f| **f == field) else { return Ok(String::new()) };
    let (value, country): (Option<String>, Option<String>) = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT CAST({column} AS TEXT), content_rating_country FROM items WHERE id = ?"
    )))
    .bind(item_id)
    .fetch_one(&db.read)
    .await?;
    let value = value.unwrap_or_default();
    if *column == "content_rating"
        && let Some(country) = country
    {
        let written = format!("{country}:{value}");
        if crate::ratings::with_country(&written) == (Some(country.as_str()), value.as_str()) {
            return Ok(written);
        }
    }
    Ok(value)
}

/// Write the NFO files' fields and the overrides of `item_ids` onto the
/// items, hand edits over NFO files. What already holds them isn't
/// written: a scan applies them all again, and a rescan that finds nothing
/// new must leave listings cached (and the writer to others).
pub async fn apply(db: &Db, item_ids: &[i64]) -> sqlx::Result<()> {
    let region = crate::ratings::region(db).await?;
    for chunk in item_ids.chunks(CHUNK) {
        if differing(&mut *db.read.acquire().await?, chunk, &region).await?.0.is_empty() {
            continue;
        }
        // Looked at again by the writer: an edit made or reset meanwhile
        // isn't undone.
        let mut tx = db.write.begin().await?;
        write(&mut tx, chunk, &[], &region).await?;
        tx.commit().await?;
    }
    Ok(())
}

/// [`apply`], in a transaction that writes. What an edit is written over is
/// what the item's source gives now, and is kept as its default, except for
/// the fields of `known`, whose defaults are kept already.
async fn write(conn: &mut SqliteConnection, item_ids: &[i64], known: &[&str], region: &str) -> sqlx::Result<()> {
    let (changes, edits) = differing(conn, item_ids, region).await?;
    // Every default first: a title's sort title is written before it.
    for (item, column, value) in &changes {
        if edits.contains(&(*item, *column)) && !known.contains(column) {
            // Not a sort title edited by itself: what it holds is that edit.
            for covered in covers(column).iter().filter(|c| *c == column || !edits.contains(&(*item, **c))) {
                keep_default(conn, *item, covered, column, value.as_deref()).await?;
            }
        }
    }
    let mut changed = BTreeSet::new();
    for (item, column, value) in &changes {
        // `column` is one of COLUMNS, so formatting it into SQL is safe. The
        // comparison is SQLite's: "7" is the rating 7.0. A rating from an
        // NFO file or set by hand stands on no known number of votes.
        let votes = if *column == "rating" { ", rating_votes = NULL" } else { "" };
        let written = sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE items SET {column} = ?{votes} WHERE id = ? AND {column} IS NOT ?"
        )))
        .bind(value)
        .bind(item)
        .bind(value)
        .execute(&mut *conn)
        .await?
        .rows_affected()
            > 0;
        if written {
            changed.insert(*item);
        }
    }
    for item in changed {
        sqlx::query("UPDATE items SET updated_at = ? WHERE id = ?").bind(now()).bind(item).execute(&mut *conn).await?;
    }
    Ok(())
}

/// The age a content rating is for, read with `country`'s ratings, or
/// `region`'s for one with no country.
fn age_of(rating: Option<&str>, country: Option<&str>, region: &str, kind: &str) -> Option<i64> {
    crate::ratings::age(Some(country.unwrap_or(region)), crate::ratings::Kind::of(kind), rating?)
}

/// Columns and the values wanted in them, by item.
type Wanted = HashMap<i64, BTreeMap<&'static str, Option<String>>>;

/// The columns of items that hand edits name.
type Edits = HashSet<(i64, &'static str)>;

/// What the NFO files and overrides of `item_ids` want their items' columns
/// to hold, and which of those a hand edit names.
async fn wanted(conn: &mut SqliteConnection, item_ids: &[i64], region: &str) -> sqlx::Result<(Wanted, Edits)> {
    let placeholders = vec!["?"; item_ids.len()].join(",");
    let sql = format!("{NFO_OF_ITEMS} WHERE n.item_id IN ({placeholders})");
    let mut query = sqlx::query_as::<_, ItemNfo>(sqlx::AssertSqlSafe(sql.as_str()));
    for id in item_ids {
        query = query.bind(id);
    }
    let nfos = query.fetch_all(&mut *conn).await?;
    let sql = format!("SELECT item_id, field, value FROM item_overrides WHERE item_id IN ({placeholders})");
    let mut query = sqlx::query_as::<_, (i64, String, Option<String>)>(sqlx::AssertSqlSafe(sql.as_str()));
    for id in item_ids {
        query = query.bind(id);
    }
    let edits = query.fetch_all(&mut *conn).await?;
    let sorted = sorted_as_before(conn, &edits).await?;

    let mut wanted = Wanted::new();
    for nfo in nfos {
        let item = nfo.item_id;
        let Some((kind, fields)) = nfo.fields() else { continue };
        let values = nfo_values(&kind, &fields, region);
        if !values.is_empty() {
            wanted.entry(item).or_default().extend(values.into_iter().map(|(column, value)| (column, Some(value))));
        }
    }
    let mut by_item: HashMap<i64, Vec<(&'static str, Option<String>)>> = HashMap::new();
    let mut edited = HashSet::new();
    for (item, field, value) in edits {
        // Fix Match's [`MATCH`] is no column.
        if let Some(column) = FIELDS.iter().find(|f| **f == field) {
            edited.insert((item, *column));
            by_item.entry(item).or_default().push((column, value));
        }
    }
    for (item, edits) in by_item {
        let values = wanted.entry(item).or_default();
        let edited = |column: &str| edits.iter().any(|(c, _)| *c == column);
        // A title edited by hand sorts by itself, not by the NFO file's
        // sort title. One locked as it is sorts as it did.
        if edited("title") && !edited("sort_title") {
            let title = edits.iter().find(|(c, _)| *c == "title").and_then(|(_, v)| v.as_deref());
            if values.get("title").is_none_or(|nfo| nfo.as_deref() != title) {
                values.insert("sort_title", sorted.get(&item).cloned().or_else(|| title.map(sort_title)));
            }
        }
        let rating_edited = edited("content_rating");
        values.extend(edits);
        // A rating edited is read with the server's country's ratings,
        // unless it's written with its country ("GB:15", Plex's "nz/R"):
        // then it's that country's, as an NFO file's is.
        if rating_edited {
            let rating = values.get("content_rating").cloned().flatten();
            let (country, rating) = match rating.as_deref().map(crate::ratings::with_country) {
                Some((country, rating)) => (country.map(str::to_owned), Some(rating.to_owned())),
                None => (None, None),
            };
            values.insert("content_rating", rating);
            values.insert("content_rating_country", country);
        }
    }
    Ok((wanted, edited))
}

/// The sort titles of the items whose title is locked as it is: of `edits`,
/// those of a title that is its default too. A season's is its number, and a
/// Plex import's may be its own.
async fn sorted_as_before(
    conn: &mut SqliteConnection,
    edits: &[(i64, String, Option<String>)],
) -> sqlx::Result<HashMap<i64, String>> {
    let titles: Vec<i64> = edits.iter().filter(|(_, field, _)| field == "title").map(|(item, ..)| *item).collect();
    if titles.is_empty() {
        return Ok(HashMap::new());
    }
    let sql = format!(
        "SELECT s.item_id, s.value FROM item_defaults s
         JOIN item_defaults t ON t.item_id = s.item_id AND t.field = 'title'
         JOIN item_overrides o ON o.item_id = s.item_id AND o.field = 'title' AND o.value = t.value
         WHERE s.field = 'sort_title' AND s.value IS NOT NULL AND s.item_id IN ({})",
        vec!["?"; titles.len()].join(",")
    );
    let mut query = sqlx::query_as::<_, (i64, String)>(sqlx::AssertSqlSafe(sql));
    for id in titles {
        query = query.bind(id);
    }
    Ok(query.fetch_all(conn).await?.into_iter().collect())
}

/// The columns of `item_ids` that don't hold what is [`wanted`] in them, as
/// text (a number written differently, "7" for 7.0, is left to [`write`]'s
/// comparison), and which of the wanted a hand edit names. The age that goes
/// with a wanted content rating is worked out here, where the item's kind is
/// known.
async fn differing(
    conn: &mut SqliteConnection,
    item_ids: &[i64],
    region: &str,
) -> sqlx::Result<(Vec<(i64, &'static str, Option<String>)>, Edits)> {
    let (mut wanted, edits) = wanted(conn, item_ids, region).await?;
    if wanted.is_empty() {
        return Ok((Vec::new(), edits));
    }
    let columns = COLUMNS.iter().map(|c| format!("CAST({c} AS TEXT) AS {c}")).collect::<Vec<_>>().join(", ");
    let placeholders = vec!["?"; wanted.len()].join(",");
    let sql = format!("SELECT id, kind, {columns} FROM items WHERE id IN ({placeholders})");
    let mut query = sqlx::query(sqlx::AssertSqlSafe(sql.as_str()));
    for id in wanted.keys() {
        query = query.bind(id);
    }
    let mut changes = Vec::new();
    for row in query.fetch_all(conn).await? {
        let id: i64 = row.try_get("id")?;
        let Some(values) = wanted.get_mut(&id) else { continue };
        if let Some(rating) = values.get("content_rating").cloned() {
            let kind: String = row.try_get("kind")?;
            // An NFO file's rating with no country has none.
            let country = values.entry("content_rating_country").or_insert(None).clone();
            let age = age_of(rating.as_deref(), country.as_deref(), region, &kind);
            values.insert("rating_age", age.map(|a| a.to_string()));
        }
        for (column, value) in values.iter() {
            let current: Option<String> = row.try_get(*column)?;
            if current != *value {
                changes.push((id, *column, value.clone()));
            }
        }
    }
    Ok((changes, edits))
}

/// SQL for `UPDATE items …`: whether the row's content rating was set by
/// hand or by its NFO file. Metadata refreshes leave it (and its age) alone
/// instead of overwriting it until the hand edit or the NFO file is
/// applied again: age limits depend on it. An NFO file counts only while it
/// describes the title the item is matched to, as `nfo_describes` has it: a
/// movie's TMDB or IMDb id, a show's from any source, or none at all.
pub const RATING_LOCKED: &str =
    "(EXISTS (SELECT 1 FROM item_overrides o WHERE o.item_id = items.id AND o.field = 'content_rating')
     OR EXISTS (SELECT 1 FROM item_nfo n WHERE n.item_id = items.id
                AND json_extract(n.fields, '$.content_rating') IS NOT NULL
                AND (items.kind NOT IN ('movie', 'show')
                     OR (json_extract(n.ids, '$.tmdb') IS NULL AND json_extract(n.ids, '$.imdb') IS NULL
                         AND (items.kind = 'movie'
                              OR (json_extract(n.ids, '$.tvdb') IS NULL AND json_extract(n.ids, '$.tvmaze') IS NULL)))
                     OR json_extract(n.ids, '$.tmdb') = items.tmdb_id
                     OR json_extract(n.ids, '$.imdb') = items.imdb_id
                     OR (items.kind = 'show' AND (json_extract(n.ids, '$.tvdb') = items.tvdb_id
                                                  OR json_extract(n.ids, '$.tvmaze') = items.tvmaze_id)))))";

/// Apply NFO files and overrides again to every item of a library that has
/// either (after a scan).
pub async fn apply_library(db: &Db, library_id: i64) -> sqlx::Result<()> {
    let ids: Vec<i64> = sqlx::query_scalar(
        "SELECT o.item_id FROM item_overrides o JOIN items i ON i.id = o.item_id WHERE i.library_id = ?1
         UNION SELECT n.item_id FROM item_nfo n JOIN items i ON i.id = n.item_id WHERE i.library_id = ?1",
    )
    .bind(library_id)
    .fetch_all(&db.read)
    .await?;
    apply(db, &ids).await
}

/// Apply NFO files and overrides again to an item and everything below it
/// (after a refresh).
pub async fn apply_tree(db: &Db, item_id: i64) -> sqlx::Result<()> {
    let ids: Vec<i64> = sqlx::query_scalar(
        "SELECT o.item_id FROM item_overrides o JOIN items i ON i.id = o.item_id
         WHERE i.id = ?1 OR i.parent_id = ?1 OR i.grandparent_id = ?1
         UNION SELECT n.item_id FROM item_nfo n JOIN items i ON i.id = n.item_id
         WHERE i.id = ?1 OR i.parent_id = ?1 OR i.grandparent_id = ?1",
    )
    .bind(item_id)
    .fetch_all(&db.read)
    .await?;
    apply(db, &ids).await
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::library::nfo::NfoRating;

    #[test]
    fn validation() {
        assert!(validate("title", Some("Alien")).is_ok());
        assert!(validate("title", Some("  ")).is_err());
        assert!(validate("year", Some("1979")).is_ok());
        assert!(validate("year", Some("79a")).is_err());
        assert!(validate("release_date", Some("1979-05-25")).is_ok());
        assert!(validate("release_date", Some("25/05/1979")).is_err());
        assert!(validate("genres", Some(r#"["Horror","Sci-Fi"]"#)).is_ok());
        assert!(validate("genres", Some("Horror")).is_err());
        assert!(validate("path", Some("/etc/passwd")).is_err());
        assert!(validate("summary", None).is_ok());
        // From 0 to 10, on the kinds of item that have one.
        for good in ["0", "7.5", "10", "8.0"] {
            assert!(validate("rating", Some(good)).is_ok(), "{good}");
        }
        for bad in ["-0.1", "10.1", "NaN", "inf", "good", "7,5"] {
            assert!(validate("rating", Some(bad)).is_err(), "{bad}");
        }
        assert!(validate_kind("rating", "episode").is_ok());
        assert!(validate_kind("rating", "season").is_err());
        assert!(validate_kind("series", "audiobook").is_ok());
        assert!(validate_kind("series", "movie").is_err());
        // Every field can be emptied but the title.
        for field in ["summary", "year", "rating", "release_date", "genres", "content_rating"] {
            assert!(validate(field, Some("")).is_ok(), "{field}");
        }
        assert!(validate("title", Some("")).is_err());
        assert!(validate("sort_title", Some("")).is_err());
        // Fix Match's match can be dropped, not set, as a field.
        assert!(validate("match", None).is_ok());
        assert!(validate("match", Some("348")).is_err());
        // A book's writers, readers and series.
        assert!(validate("authors", Some(r#"["Ada Quill","June Ashby"]"#)).is_ok());
        assert!(validate("narrators", Some("[]")).is_ok());
        assert!(validate("authors", Some("Ada Quill")).is_err());
        let many = serde_json::to_string(&vec!["A"; MAX_NAMES + 1]).unwrap();
        assert!(validate("narrators", Some(&many)).is_err());
        assert!(validate("authors", Some(&serde_json::to_string(&["x".repeat(MAX_NAME + 1)]).unwrap())).is_err());
        assert!(validate("series", Some("Tidewardens")).is_ok());
        assert!(validate("series", Some(&"x".repeat(MAX_NAME + 1))).is_err());
        assert!(validate("series_index", Some("2.5")).is_ok());
        for bad in ["-1", "NaN", "inf", "two"] {
            assert!(validate("series_index", Some(bad)).is_err(), "{bad}");
        }
    }

    #[test]
    fn nfo_values_are_the_fields_an_nfo_file_has() {
        let fields = NfoFields {
            title: Some("The Matrix".into()),
            year: Some(1999),
            genres: vec!["Action".into(), "Science Fiction".into()],
            rating: Some(8.7),
            summary: Some("Neo.".into()),
            ..Default::default()
        };
        assert_eq!(
            nfo_values("movie", &fields, "US"),
            [
                ("title", "The Matrix".to_owned()),
                ("summary", "Neo.".to_owned()),
                ("sort_title", "matrix".to_owned()),
                ("year", "1999".to_owned()),
                ("genres", r#"["Action","Science Fiction"]"#.to_owned()),
                ("rating", "8.7".to_owned()),
            ]
        );
        // Of several countries' ratings, the region's, with its country.
        let rated = NfoFields {
            content_rating: Some("R".into()),
            content_ratings: vec![
                NfoRating { country: Some("GB".into()), rating: "15".into() },
                NfoRating { country: Some("US".into()), rating: "R".into() },
            ],
            ..Default::default()
        };
        let rating = |region| {
            nfo_values("movie", &rated, region)
                .into_iter()
                .filter(|(c, _)| c.starts_with("content_rating"))
                .collect::<Vec<_>>()
        };
        assert_eq!(rating("GB"), [("content_rating", "15".to_owned()), ("content_rating_country", "GB".to_owned())]);
        assert_eq!(rating("FR"), [("content_rating", "R".to_owned()), ("content_rating_country", "US".to_owned())]);
        // A season keeps its number as its sort title.
        assert_eq!(
            nfo_values("season", &fields, "US"),
            [("title", "The Matrix".to_owned()), ("summary", "Neo.".to_owned())]
        );
    }
}
