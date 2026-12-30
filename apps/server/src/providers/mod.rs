//! Metadata providers besides TMDB (which lives in [`crate::metadata`]):
//!
//! - [`tvmaze`]: TV shows, no key needed (data licensed CC BY-SA).
//! - [`tvdb`]: TheTVDB v4, TV shows, with Pley's key or the administrator's
//!   own (and for some keys a subscriber PIN).
//! - [`musicbrainz`]: artists and albums, no key needed, with album covers
//!   from the Cover Art Archive, and artists' pictures from [`fanart`] once
//!   its key is set.
//! - [`books`]: audiobooks from Open Library, and Audnexus for those whose
//!   files carry an Audible ASIN, no key needed.
//! - [`opensubtitles`]: subtitles to add to a file, with an API key each
//!   server's administrator gets (see [`crate::subtitles`]).
//!
//! [`crate::metadata::MetadataAgent`] decides which source refreshes an item
//! (see [`tv_source`]) and hands TV shows, music and audiobooks to
//! [`Providers`]. The TV providers only fetch and translate; [`tv::write`]
//! stores a show the same way for both.

pub mod books;
pub mod fanart;
pub mod musicbrainz;
pub mod opensubtitles;
pub mod tv;
pub mod tvdb;
pub mod tvmaze;

use std::collections::VecDeque;
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;

use anyhow::anyhow;
use serde::de::{DeserializeOwned, IgnoredAny};
use serde::{Deserialize, Deserializer};
use tokio::time::Instant;
use unicode_normalization::UnicodeNormalization;

use crate::db::Db;
use crate::library::LibraryRow;
use crate::search::text::plain;
use crate::settings::{Settings, SettingsStore, TvMetadata};
use crate::store::{self, Store};
use crate::util::normalize_key;

/// Requests that are rate limited are tried this many times.
const ATTEMPTS: u32 = 4;
/// The most of a provider's JSON answer that is read: well above the largest
/// they send (a long show's episodes), unpacked.
const MAX_ANSWER_BYTES: usize = 16 << 20;
/// MusicBrainz asks applications to identify themselves with a contact.
const USER_AGENT: &str = concat!("pley/", env!("CARGO_PKG_VERSION"), " ( https://github.com/pley-media-server/pley )");

/// Where the providers are reached. The defaults are the public services;
/// tests point them at a local server.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Endpoints {
    pub tvmaze: String,
    pub tvdb: String,
    pub musicbrainz: String,
    pub cover_art: String,
    /// fanart.tv's API, for artists' pictures (used once its key is set).
    pub fanart: String,
    /// TMDB's API (used once a TMDB key is set).
    pub tmdb: String,
    /// TMDB's pictures, as Discover shows them (fetched by pley, see
    /// [`crate::discover::pictures`]).
    pub tmdb_images: String,
    /// OpenSubtitles.com's API (used once its key is set).
    pub opensubtitles: String,
    /// Audnexus, which looks audiobooks up by their ASIN.
    pub audnexus: String,
    pub openlibrary: String,
    pub openlibrary_covers: String,
}

impl Default for Endpoints {
    fn default() -> Self {
        Self {
            tvmaze: tvmaze::API.into(),
            tvdb: tvdb::API.into(),
            musicbrainz: musicbrainz::API.into(),
            cover_art: musicbrainz::COVER_ART.into(),
            fanart: fanart::API.into(),
            tmdb: crate::metadata::API.into(),
            tmdb_images: crate::metadata::IMAGES.into(),
            opensubtitles: opensubtitles::API.into(),
            audnexus: books::AUDNEXUS.into(),
            openlibrary: books::OPEN_LIBRARY.into(),
            openlibrary_covers: books::OPEN_LIBRARY_COVERS.into(),
        }
    }
}

/// The source of TV show metadata.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TvSource {
    Tmdb,
    Tvdb,
    Tvmaze,
}

impl TvSource {
    pub fn name(self) -> &'static str {
        match self {
            TvSource::Tmdb => "TMDB",
            TvSource::Tvdb => "TheTVDB",
            TvSource::Tvmaze => "TVmaze",
        }
    }
}

/// The TV source the settings ask for: "Automatic" is TMDB when it has a key,
/// else TheTVDB, which has Pley's key when it has none of its own. TVmaze is
/// used only when chosen. `None` when TMDB is chosen without its key.
pub fn tv_source(settings: &Settings) -> Option<TvSource> {
    let tmdb = !settings.tmdb_api_key.trim().is_empty();
    match settings.tv_metadata {
        TvMetadata::Auto if tmdb => Some(TvSource::Tmdb),
        TvMetadata::Auto | TvMetadata::Tvdb => Some(TvSource::Tvdb),
        TvMetadata::Tvmaze => Some(TvSource::Tvmaze),
        TvMetadata::Tmdb => tmdb.then_some(TvSource::Tmdb),
    }
}

/// After a settings change: shows are fetched again from a new TV source.
/// Returns whether libraries should be scanned to fetch what is missing.
/// NFO files turned on or off scan every library too: the scan reads them,
/// or drops what they set and has those items fetched again.
pub async fn settings_changed(db: &Db, before: &Settings, after: &Settings) -> sqlx::Result<bool> {
    let tv = tv_source(after);
    let tv_changed = tv_source(before) != tv;
    if tv_changed && tv.is_some() {
        sqlx::query("UPDATE items SET metadata_at = NULL WHERE kind = 'show' AND metadata_locked = 0")
            .execute(&db.write)
            .await?;
    }
    let tmdb_key = before.tmdb_api_key != after.tmdb_api_key && !after.tmdb_api_key.is_empty();
    let tvdb_key =
        (before.tvdb_api_key != after.tvdb_api_key || before.tvdb_pin != after.tvdb_pin) && tv == Some(TvSource::Tvdb);
    let music = after.music_metadata && !before.music_metadata;
    // A new fanart.tv key: artists with a MusicBrainz id that lack a picture
    // are looked up again, now or once music metadata is turned on. Those
    // without an id have nothing to look up by.
    let fanart_key = before.fanart_api_key != after.fanart_api_key && !after.fanart_api_key.is_empty();
    if fanart_key {
        sqlx::query(
            "UPDATE items SET metadata_at = NULL
             WHERE kind = 'artist' AND metadata_locked = 0 AND (metadata_at > 0 OR musicbrainz_id IS NOT NULL)
               AND (poster IS NULL OR backdrop IS NULL)",
        )
        .execute(&db.write)
        .await?;
    }
    let books = after.book_metadata && !before.book_metadata;
    let nfo = before.read_nfo != after.read_nfo;
    let fanart = fanart_key && after.music_metadata;
    Ok(tmdb_key || tvdb_key || music || fanart || books || nfo || (tv_changed && tv.is_some()))
}

#[derive(Debug, thiserror::Error)]
pub enum ProviderError {
    #[error("{0} rejected the API key")]
    Unauthorized(&'static str),
    #[error("not found")]
    NotFound,
    #[error(transparent)]
    Other(#[from] anyhow::Error),
}

impl From<sqlx::Error> for ProviderError {
    fn from(err: sqlx::Error) -> Self {
        ProviderError::Other(err.into())
    }
}

/// A connection test from the settings.
#[derive(Debug, Clone, Copy)]
pub enum Check<'a> {
    /// Signs in with this key and PIN (not necessarily the saved ones).
    Tvdb {
        key: &'a str,
        pin: &'a str,
    },
    Tvmaze,
    MusicBrainz,
    /// fanart.tv with this key.
    Fanart {
        key: &'a str,
    },
    /// Audnexus and Open Library.
    Books,
}

/// TV shows, music and audiobooks from the providers that aren't TMDB.
pub struct Providers {
    db: Db,
    settings: Arc<SettingsStore>,
    store: Arc<Store>,
    tvmaze: Option<tvmaze::Tvmaze>,
    tvdb: Option<tvdb::Tvdb>,
    musicbrainz: Option<musicbrainz::MusicBrainz>,
    books: Option<books::Books>,
}

impl Providers {
    /// `endpoints: None` never contacts TVmaze, TheTVDB, MusicBrainz, Audnexus
    /// or Open Library.
    pub fn new(db: Db, settings: Arc<SettingsStore>, store: Arc<Store>, endpoints: Option<Endpoints>) -> Self {
        let client = |redirects: bool| {
            let policy =
                if redirects { reqwest::redirect::Policy::default() } else { reqwest::redirect::Policy::none() };
            reqwest::Client::builder()
                .user_agent(USER_AGENT)
                .timeout(Duration::from_secs(20))
                .redirect(policy)
                .build()
                .expect("http client")
        };
        let (tvmaze, tvdb, musicbrainz, books) = match endpoints {
            Some(e) => (
                // TVmaze answers lookups with a redirect; its target is read
                // instead of fetched.
                Some(tvmaze::Tvmaze::new(client(false), &e.tvmaze)),
                Some(tvdb::Tvdb::new(client(true), &e.tvdb)),
                Some(musicbrainz::MusicBrainz::new(
                    client(true),
                    &e.musicbrainz,
                    &e.cover_art,
                    // fanart.tv's key goes in a header, which a redirect
                    // would carry to another host; its API doesn't redirect.
                    fanart::Fanart::new(client(false), &e.fanart),
                    db.clone(),
                    store.clone(),
                )),
                Some(books::Books::new(
                    client(true),
                    &e.audnexus,
                    &e.openlibrary,
                    &e.openlibrary_covers,
                    db.clone(),
                    store.clone(),
                )),
            ),
            None => (None, None, None, None),
        };
        Self { db, settings, store, tvmaze, tvdb, musicbrainz, books }
    }

    /// Whether TheTVDB is in use and refused the administrator's key.
    pub(crate) fn tvdb_key_refused(&self) -> bool {
        self.tv_source() == Some(TvSource::Tvdb)
            && self.tvdb.as_ref().is_some_and(|tvdb| tvdb.refused.is(self.settings.get().tvdb_api_key.trim()))
    }

    /// The TV source in use, `None` when it can't be used.
    pub fn tv_source(&self) -> Option<TvSource> {
        match tv_source(&self.settings.get())? {
            TvSource::Tmdb => Some(TvSource::Tmdb),
            TvSource::Tvdb => self.tvdb.as_ref().map(|_| TvSource::Tvdb),
            TvSource::Tvmaze => self.tvmaze.as_ref().map(|_| TvSource::Tvmaze),
        }
    }

    /// Whether a service answers: one request (TheTVDB: a sign-in).
    pub async fn check(&self, check: Check<'_>) -> Result<(), ProviderError> {
        let off = || ProviderError::Other(anyhow!("this server doesn't contact metadata services"));
        match check {
            Check::Tvdb { key, pin } => self.tvdb.as_ref().ok_or_else(off)?.check(key, pin).await,
            Check::Tvmaze => self.tvmaze.as_ref().ok_or_else(off)?.check().await,
            Check::MusicBrainz => self.musicbrainz.as_ref().ok_or_else(off)?.check().await,
            Check::Fanart { key } => self.musicbrainz.as_ref().ok_or_else(off)?.check_fanart(key).await,
            Check::Books => self.books.as_ref().ok_or_else(off)?.check().await,
        }
    }

    /// Whether audiobooks are looked up on Open Library and Audnexus.
    pub fn books_enabled(&self) -> bool {
        self.books.is_some() && self.settings.get().book_metadata
    }

    /// The country whose Audible region Audnexus is asked in.
    fn country(&self) -> String {
        crate::ratings::region_in(&self.settings.get())
    }

    /// fanart.tv's key, for artists' pictures; empty when none is set.
    fn fanart_key(&self) -> String {
        self.settings.get().fanart_api_key.clone()
    }

    /// Look a book (or a part's book) up on Audnexus or Open Library.
    pub async fn refresh_book_item(&self, item_id: i64) -> Result<(), ProviderError> {
        match &self.books {
            Some(books) if self.settings.get().book_metadata => books.refresh_item(item_id, &self.country()).await,
            _ => Ok(()),
        }
    }

    fn books(&self) -> anyhow::Result<&books::Books> {
        match &self.books {
            Some(books) if self.settings.get().book_metadata => Ok(books),
            _ => Err(anyhow!("turn on Open Library and Audnexus in Settings → Metadata to look audiobooks up")),
        }
    }

    /// Books for Fix Match (see [`books::Books::search`]).
    pub async fn search_books(
        &self,
        title: &str,
        author: Option<&str>,
        own_asin: Option<&str>,
    ) -> anyhow::Result<Vec<books::BookCandidate>> {
        Ok(self.books()?.search(title, author, own_asin, &self.country()).await?)
    }

    /// Fix Match for book `id`.
    pub async fn rematch_book(&self, id: i64, chosen: &books::BookMatch) -> anyhow::Result<()> {
        self.books()?.rematch(id, chosen, &self.country()).await
    }

    /// Fix Match undone for book `id`: what its match filled in goes, to be
    /// fetched again. Done whether or not the sources are on.
    pub async fn forget_book_match(&self, id: i64) -> anyhow::Result<()> {
        match &self.books {
            Some(books) => books.forget_match(id).await,
            None => Ok(()),
        }
    }

    /// Covers to choose from for book `id`.
    pub async fn book_covers(&self, id: i64) -> anyhow::Result<Vec<crate::metadata::ArtworkCandidate>> {
        Ok(self.books()?.covers(id, &self.country()).await?)
    }

    /// Fetch metadata for the books of an audiobook library that have none
    /// yet (or all, when `force`), and `again` for some found nothing for.
    pub async fn refresh_book_library(
        &self,
        lib: &LibraryRow,
        force: bool,
        again: bool,
        progress: &(dyn Fn(u64, u64) + Sync),
    ) -> anyhow::Result<()> {
        match &self.books {
            Some(books) if self.settings.get().book_metadata => {
                books.refresh_library(lib, force, again, &self.country(), progress).await
            }
            _ => Ok(()),
        }
    }

    /// Whether artists and albums are looked up on MusicBrainz.
    pub fn music_enabled(&self) -> bool {
        self.musicbrainz.is_some() && self.settings.get().music_metadata
    }

    /// Fetch a show (with its seasons, episodes and cast) from TVmaze or
    /// TheTVDB and store it.
    pub async fn refresh_show(&self, source: TvSource, show_id: i64) -> Result<(), ProviderError> {
        let show = tv::load(&self.db, show_id).await?;
        let meta = match (source, &self.tvmaze, &self.tvdb) {
            (TvSource::Tvmaze, Some(tvmaze), _) => {
                let specials = tv::has_specials(&self.db, show_id).await?;
                tvmaze.show(&show, specials).await?
            }
            (TvSource::Tvdb, _, Some(tvdb)) => tvdb.show(&show, &self.settings.get()).await?,
            _ => return Err(anyhow!("{} is not available", source.name()).into()),
        };
        tv::write(&self.db, &self.store, &show, &meta).await
    }

    /// "Fix match" chose a TMDB entry for a show refreshed from another
    /// source: find the show there by the ids TMDB knows for it.
    pub async fn rematched(&self, show_id: i64, imdb_id: Option<String>, tvdb_id: Option<i64>) -> sqlx::Result<()> {
        sqlx::query("UPDATE items SET imdb_id = ?, tvdb_id = ?, tvmaze_id = NULL WHERE id = ? AND kind = 'show'")
            .bind(imdb_id.filter(|i| !i.is_empty()))
            .bind(tvdb_id)
            .bind(show_id)
            .execute(&self.db.write)
            .await?;
        Ok(())
    }

    /// Look an artist (and its albums) or an album up on MusicBrainz.
    pub async fn refresh_music_item(&self, item_id: i64) -> Result<(), ProviderError> {
        match &self.musicbrainz {
            Some(mb) if self.settings.get().music_metadata => mb.refresh_item(item_id, &self.fanart_key()).await,
            _ => Ok(()),
        }
    }

    /// Fetch MusicBrainz metadata for the artists and albums of a music
    /// library that have none yet (or all, when `force`), and `again` for
    /// some found nothing for.
    pub async fn refresh_music_library(
        &self,
        lib: &LibraryRow,
        force: bool,
        again: bool,
        progress: &(dyn Fn(u64, u64) + Sync),
    ) -> anyhow::Result<()> {
        match &self.musicbrainz {
            Some(mb) if self.settings.get().music_metadata => {
                mb.refresh_library(lib, force, again, &self.fanart_key(), progress).await
            }
            _ => Ok(()),
        }
    }
}

// ------------------------------------------------------------------ HTTP

/// At most `max` requests in any `window`.
pub(crate) struct Throttle {
    max: usize,
    window: Duration,
    sent: parking_lot::Mutex<VecDeque<Instant>>,
}

impl Throttle {
    pub(crate) fn new(max: usize, window: Duration) -> Self {
        Self { max: max.max(1), window, sent: parking_lot::Mutex::new(VecDeque::new()) }
    }

    /// Wait until a request may be sent.
    pub(crate) async fn wait(&self) {
        loop {
            let delay = {
                let mut sent = self.sent.lock();
                let now = Instant::now();
                while sent.front().is_some_and(|t| now.duration_since(*t) >= self.window) {
                    sent.pop_front();
                }
                if sent.len() < self.max {
                    sent.push_back(now);
                    return;
                }
                self.window.saturating_sub(now.duration_since(sent[0]))
            };
            tokio::time::sleep(delay).await;
        }
    }
}

/// The key a service refused last, until it takes that key or another is
/// used.
#[derive(Default)]
pub(crate) struct RefusedKey(parking_lot::Mutex<Option<String>>);

impl RefusedKey {
    /// The service answered `key`: it took it, or not.
    pub(crate) fn answered(&self, key: &str, taken: bool) {
        let mut refused = self.0.lock();
        if !taken {
            *refused = Some(key.to_owned());
        } else if refused.as_deref() == Some(key) {
            *refused = None;
        }
    }

    pub(crate) fn is(&self, key: &str) -> bool {
        !key.is_empty() && self.0.lock().as_deref() == Some(key)
    }
}

/// A provider's API: throttled requests, rate limits waited out, answers
/// checked.
pub(crate) struct Api {
    pub(crate) http: reqwest::Client,
    name: &'static str,
    throttle: Throttle,
}

impl Api {
    pub(crate) fn new(http: reqwest::Client, name: &'static str, throttle: Throttle) -> Self {
        Self { http, name, throttle }
    }

    /// Send a request. Successful and redirect answers come back; `404` is
    /// [`ProviderError::NotFound`], `401` [`ProviderError::Unauthorized`].
    pub(crate) async fn send(&self, request: reqwest::RequestBuilder) -> Result<reqwest::Response, ProviderError> {
        let mut backoff = Duration::from_secs(1);
        for _ in 0..ATTEMPTS {
            self.throttle.wait().await;
            let request = request.try_clone().ok_or_else(|| anyhow!("request can't be repeated"))?;
            let resp = request.send().await.map_err(|e| anyhow!("{}: {e}", self.name))?;
            match resp.status().as_u16() {
                200..=399 => return Ok(resp),
                401 => return Err(ProviderError::Unauthorized(self.name)),
                404 => return Err(ProviderError::NotFound),
                // Too many requests (MusicBrainz answers 503).
                429 | 503 => {
                    let wait = retry_after(&resp).unwrap_or(backoff).min(Duration::from_secs(30));
                    tracing::debug!("{} asks to slow down; waiting {wait:?}", self.name);
                    tokio::time::sleep(wait).await;
                    backoff *= 2;
                }
                status => return Err(anyhow!("{} answered HTTP {status}", self.name).into()),
            }
        }
        Err(anyhow!("{} keeps asking to slow down", self.name).into())
    }

    /// Send a request and read the JSON answer, up to [`MAX_ANSWER_BYTES`].
    pub(crate) async fn json<T: DeserializeOwned>(&self, request: reqwest::RequestBuilder) -> Result<T, ProviderError> {
        let bytes = self.body(request).await?;
        serde_json::from_slice(&bytes).map_err(|e| anyhow!("unexpected answer from {}: {e}", self.name).into())
    }

    /// Send a request and read the answer, up to [`MAX_ANSWER_BYTES`].
    pub(crate) async fn body(&self, request: reqwest::RequestBuilder) -> Result<Vec<u8>, ProviderError> {
        let resp = self.send(request).await?;
        self.read(resp).await
    }

    /// An answer [`Api::send`] gave, read up to [`MAX_ANSWER_BYTES`].
    pub(crate) async fn read(&self, resp: reqwest::Response) -> Result<Vec<u8>, ProviderError> {
        crate::util::read_body(resp, MAX_ANSWER_BYTES).await.map_err(|e| anyhow!("{}: {e:#}", self.name).into())
    }
}

pub(crate) fn retry_after(resp: &reqwest::Response) -> Option<Duration> {
    let value = resp.headers().get(reqwest::header::RETRY_AFTER)?.to_str().ok()?;
    value.trim().parse::<u64>().ok().map(Duration::from_secs)
}

// ------------------------------------------------------------------ parsing

/// `null` read as the default value (providers send `null` for empty lists).
pub(crate) fn nullable<'de, D, T>(de: D) -> Result<T, D::Error>
where
    D: Deserializer<'de>,
    T: Default + Deserialize<'de>,
{
    Ok(Option::<T>::deserialize(de)?.unwrap_or_default())
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Loose {
    Int(i64),
    Float(f64),
    Text(String),
    #[allow(dead_code)]
    Other(IgnoredAny),
}

/// A number sent as a number or as text (`81189`, `"81189"`); anything else
/// is no number.
pub(crate) fn loose_id<'de, D: Deserializer<'de>>(de: D) -> Result<Option<i64>, D::Error> {
    Ok(match Option::<Loose>::deserialize(de)? {
        Some(Loose::Int(n)) => Some(n),
        Some(Loose::Float(f)) if f.fract() == 0.0 => Some(f as i64),
        Some(Loose::Text(s)) => s.trim().parse().ok(),
        _ => None,
    })
}

/// Text sent as text or as a number (`"2008"`, `2008`).
pub(crate) fn loose_text<'de, D: Deserializer<'de>>(de: D) -> Result<Option<String>, D::Error> {
    Ok(match Option::<Loose>::deserialize(de)? {
        Some(Loose::Text(s)) => Some(s),
        Some(Loose::Int(n)) => Some(n.to_string()),
        Some(Loose::Float(f)) => Some(f.to_string()),
        _ => None,
    })
}

/// `Some` trimmed text, `None` when there is none.
pub(crate) fn text(value: Option<&str>) -> Option<String> {
    value.map(str::trim).filter(|v| !v.is_empty()).map(str::to_owned)
}

/// The year of a date ("2008-01-20", "2008").
pub(crate) fn year_of(date: Option<&str>) -> Option<i64> {
    let year: i64 = date?.trim().get(..4)?.parse().ok()?;
    (1000..=9999).contains(&year).then_some(year)
}

/// A full date ("2008-01-20"); partial dates ("2008", "2008-01") are none.
pub(crate) fn full_date(date: Option<&str>) -> Option<String> {
    let date = date?.trim();
    let b = date.as_bytes();
    let ok = b.len() == 10
        && b[4] == b'-'
        && b[7] == b'-'
        && b.iter().enumerate().all(|(i, c)| i == 4 || i == 7 || c.is_ascii_digit());
    ok.then(|| date.to_owned())
}

/// Plain text of a provider's HTML snippet (`<p><b>Breaking Bad</b> follows
/// …</p>`): tags dropped, paragraphs and line breaks kept as new lines,
/// character references decoded.
pub(crate) fn strip_html(html: &str) -> String {
    let mut out = String::with_capacity(html.len());
    let mut rest = html;
    while let Some(start) = rest.find('<') {
        out.push_str(&rest[..start]);
        let Some(len) = rest[start..].find('>') else {
            out.push_str(&rest[start..]);
            rest = "";
            break;
        };
        let tag = rest[start + 1..start + len].trim().trim_start_matches('/').to_ascii_lowercase();
        let name = tag.split(|c: char| c.is_whitespace() || c == '/').next().unwrap_or_default();
        match name {
            "br" => out.push('\n'),
            "p" | "div" | "li" | "ul" | "ol" | "blockquote" | "h1" | "h2" | "h3" | "h4" | "h5" | "h6" => {
                out.push_str("\n\n")
            }
            _ => {}
        }
        rest = &rest[start + len + 1..];
    }
    out.push_str(rest);
    let decoded = decode_entities(&out);
    // Spaces collapsed within lines, at most one empty line between paragraphs.
    let mut text = String::with_capacity(decoded.len());
    let mut blank = 0;
    for line in decoded.lines() {
        let line = line.split_whitespace().collect::<Vec<_>>().join(" ");
        if line.is_empty() {
            blank += 1;
            continue;
        }
        if !text.is_empty() {
            text.push_str(if blank > 0 { "\n\n" } else { "\n" });
        }
        text.push_str(&line);
        blank = 0;
    }
    text
}

fn decode_entities(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    while let Some(amp) = rest.find('&') {
        out.push_str(&rest[..amp]);
        rest = &rest[amp..];
        let entity = rest[1..].find(';').filter(|&end| end <= 10).map(|end| &rest[1..end + 1]);
        let decoded = entity.and_then(|e| match e {
            "amp" => Some('&'),
            "lt" => Some('<'),
            "gt" => Some('>'),
            "quot" => Some('"'),
            "apos" => Some('\''),
            "nbsp" => Some(' '),
            "ndash" => Some('\u{2013}'),
            "mdash" => Some('\u{2014}'),
            "hellip" => Some('\u{2026}'),
            "lsquo" => Some('\u{2018}'),
            "rsquo" => Some('\u{2019}'),
            "ldquo" => Some('\u{201C}'),
            "rdquo" => Some('\u{201D}'),
            _ => {
                let number = e.strip_prefix('#')?;
                let code = match number.strip_prefix(['x', 'X']) {
                    Some(hex) => u32::from_str_radix(hex, 16).ok()?,
                    None => number.parse().ok()?,
                };
                char::from_u32(code)
            }
        });
        match (entity, decoded) {
            (Some(e), Some(c)) => {
                out.push(c);
                rest = &rest[e.len() + 2..];
            }
            _ => {
                out.push('&');
                rest = &rest[1..];
            }
        }
    }
    out.push_str(rest);
    out
}

/// How well titles a provider has for an entry fit the one the scanner found:
/// 3 for the same title, 2.5 for one that is the same without its accents,
/// since release names leave them out ("Amelie" for "Amélie"), 1.5 when one
/// contains the other, else 0.
pub(crate) fn title_score<'a>(wanted: &str, titles: impl IntoIterator<Item = &'a str>) -> f64 {
    let key = normalize_key(wanted);
    if key.is_empty() {
        return 0.0;
    }
    let wanted = normalize_key(&without_accents(wanted));
    titles
        .into_iter()
        .map(|t| {
            let t_key = normalize_key(t);
            if t_key.is_empty() {
                return 0.0;
            }
            let t = normalize_key(&without_accents(t));
            if t_key == key {
                3.0
            } else if t == wanted {
                2.5
            } else if t.contains(&wanted) || wanted.contains(&t) {
                1.5
            } else {
                0.0
            }
        })
        .fold(0.0, f64::max)
}

/// `title` without accents, and with letters such as "ø" spelled plainly
/// ([`plain`]). Only the marks Latin, Greek and Cyrillic letters take are
/// accents: those of other scripts make another letter or are its vowel
/// ("バリー" isn't "ハリー", nor "काला" "कला").
fn without_accents(title: &str) -> String {
    let mut out = String::with_capacity(title.len());
    for c in title.nfd().filter(|c| !matches!(c, '\u{300}'..='\u{36F}')) {
        match plain(c) {
            Some(spelled) => out.push_str(spelled),
            None => out.push(c),
        }
    }
    // Korean syllables and other letters whole again.
    out.nfc().collect()
}

/// The same year scores 2, a year off by one 1, another year -1.
pub(crate) fn year_score(wanted: Option<i64>, found: Option<i64>) -> f64 {
    match (wanted, found) {
        (Some(want), Some(got)) if want == got => 2.0,
        (Some(want), Some(got)) if (want - got).abs() == 1 => 1.0,
        (Some(_), Some(_)) => -1.0,
        _ => 0.0,
    }
}

/// Whether an item's picture is a local (sidecar) file that is still there.
pub(crate) fn is_local(current: Option<&str>) -> bool {
    current.is_some_and(|cur| !store::is_blob(cur) && Path::new(cur).exists())
}

/// A provider's picture as a stored reference, unless the item has local
/// (sidecar) artwork, which always wins. Pictures already stored from the
/// same URL are not downloaded again.
pub(crate) async fn artwork(store: &Store, current: Option<&str>, url: Option<&str>) -> Option<String> {
    let url = url?;
    if is_local(current) {
        return None;
    }
    match store.remote(url).await {
        Ok(blob) => Some(blob),
        Err(err) => {
            tracing::debug!("artwork download failed for {url}: {err:#}");
            None
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn settings(tv: TvMetadata, tmdb: &str, tvdb: &str) -> Settings {
        Settings { tv_metadata: tv, tmdb_api_key: tmdb.into(), tvdb_api_key: tvdb.into(), ..Settings::default() }
    }

    #[test]
    fn automatic_tv_source_is_tmdb_with_its_key_else_thetvdb() {
        assert_eq!(tv_source(&settings(TvMetadata::Auto, "", "")), Some(TvSource::Tvdb));
        assert_eq!(tv_source(&settings(TvMetadata::Auto, "", "key")), Some(TvSource::Tvdb));
        assert_eq!(tv_source(&settings(TvMetadata::Auto, "key", "")), Some(TvSource::Tmdb));
        assert_eq!(tv_source(&settings(TvMetadata::Tvmaze, "key", "key")), Some(TvSource::Tvmaze));
        // TheTVDB has Pley's key; TMDB has none but the administrator's.
        assert_eq!(tv_source(&settings(TvMetadata::Tvdb, "key", "")), Some(TvSource::Tvdb));
        assert_eq!(tv_source(&settings(TvMetadata::Tmdb, "", "key")), None);
    }

    #[test]
    fn html_summaries_become_text() {
        assert_eq!(
            strip_html("<p><b>Breaking Bad</b> follows Walter &amp; Jesse&#39;s &quot;business&quot;.</p>"),
            "Breaking Bad follows Walter & Jesse's \"business\"."
        );
        assert_eq!(
            strip_html("<p>One.</p><p>Two<br>lines &#x2014; &hellip;</p>"),
            "One.\n\nTwo\nlines \u{2014} \u{2026}"
        );
        assert_eq!(strip_html("  Plain   text &unknown; & more "), "Plain text &unknown; & more");
        assert_eq!(strip_html("<p></p>"), "");
        assert_eq!(strip_html("a < b"), "a < b");
    }

    #[test]
    fn dates_and_years() {
        assert_eq!(year_of(Some("2008-01-20")), Some(2008));
        assert_eq!(year_of(Some("19")), None);
        assert_eq!(year_of(None), None);
        assert_eq!(full_date(Some("2001-02-26")), Some("2001-02-26".into()));
        assert_eq!(full_date(Some("2001-02")), None);
        assert_eq!(full_date(Some("2001-xx-26")), None);
    }

    #[test]
    fn marks_that_are_not_accents_tell_titles_apart() {
        for (wanted, other) in [
            ("ハリー", "バリー"),
            ("パパ", "ハハ"),
            ("काला", "कला"),
            ("दिल", "दलाल"),
            ("ป่า", "ปี่"),
            // Part of a Korean syllable isn't part of the title.
            ("기사", "기상청 사람들"),
        ] {
            assert_eq!(title_score(wanted, [other]), 0.0, "{wanted} and {other}");
            assert_eq!(title_score(wanted, [wanted, other]), 3.0, "{wanted}");
        }
        // Written with marks of their own, as a Mac's file names are.
        assert_eq!(title_score("ハ\u{3099}リー", ["バリー"]), 2.5);
        assert_eq!(title_score("기사", ["기사 식당"]), 1.5);
        assert_eq!(title_score("Show Name", ["Show™ Name Extra"]), 1.5);
    }

    #[test]
    fn titles_and_years_score() {
        assert_eq!(title_score("The Office (US)", ["The Office US"]), 3.0);
        assert_eq!(title_score("Office", ["The Office", "Bureau"]), 1.5);
        assert_eq!(title_score("Amelie", ["Amélie"]), 2.5);
        assert_eq!(title_score("Amélie", ["Amelie", "Amélie"]), 3.0);
        assert_eq!(title_score("Bjornstad", ["Björnstad: Extra"]), 1.5);
        assert_eq!(title_score("Kaerlighed", ["Kærlighed"]), 2.5);
        assert_eq!(title_score("Οδυσσεας", ["Οδυσσέας"]), 2.5);
        assert_eq!(title_score("Чёрный", ["Черный"]), 2.5);
        assert_eq!(title_score("Dark", ["Lost"]), 0.0);
        assert_eq!(title_score("", ["Anything"]), 0.0);
        assert_eq!(year_score(Some(2005), Some(2005)), 2.0);
        assert_eq!(year_score(Some(2005), Some(2006)), 1.0);
        assert_eq!(year_score(Some(2005), Some(2001)), -1.0);
        assert_eq!(year_score(None, Some(2001)), 0.0);
    }

    #[test]
    fn loose_numbers_and_text() {
        #[derive(Deserialize)]
        struct Probe {
            #[serde(default, deserialize_with = "loose_id")]
            id: Option<i64>,
            #[serde(default, deserialize_with = "loose_text")]
            year: Option<String>,
            #[serde(default, deserialize_with = "nullable")]
            list: Vec<i64>,
        }
        let p: Probe = serde_json::from_str(r#"{"id": "81189", "year": 2008, "list": null}"#).unwrap();
        assert_eq!((p.id, p.year.as_deref(), p.list.len()), (Some(81189), Some("2008"), 0));
        let p: Probe = serde_json::from_str(r#"{"id": {"odd": true}, "year": "2008"}"#).unwrap();
        assert_eq!((p.id, p.year.as_deref()), (None, Some("2008")));
    }

    #[tokio::test]
    async fn throttle_spaces_requests() {
        let throttle = Throttle::new(2, Duration::from_millis(150));
        let started = Instant::now();
        throttle.wait().await;
        throttle.wait().await;
        assert!(started.elapsed() < Duration::from_millis(100));
        throttle.wait().await;
        assert!(started.elapsed() >= Duration::from_millis(140));
    }
}
