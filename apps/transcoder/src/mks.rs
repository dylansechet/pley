// SPDX-License-Identifier: AGPL-3.0-only
//! Matroska files of one track, written here from blocks read through a
//! file's Cues:
//!
//! - a picture subtitle track (`.mks`) that players draw next to a stream
//!   (`POST /v1/subtitles/mks`), and, while FFmpeg writes one, how much of it
//!   can be read already;
//! - the video keyframes a set of seek previews shows (`trickplay.rs`),
//!   piped to FFmpeg as a stream ([`Stream`]).
//!
//! What is written is what `ffmpeg -c copy -f matroska` writes of the track,
//! as far as players read it: the track's codec and private data, every
//! block with its time (in milliseconds, the file's start taken off) and its
//! duration when it has one, Cues and a seek head. [`Writer`] writes it a
//! few blocks at a time, so that a whole track doesn't need to be held at once.

use std::io::{Seek, SeekFrom, Write};
use std::path::Path;

const EBML: u32 = 0x1A45_DFA3;
const SEGMENT: u32 = 0x1853_8067;
const SEEK_HEAD: u32 = 0x114D_9B74;
const INFO: u32 = 0x1549_A966;
const TRACKS: u32 = 0x1654_AE6B;
const CLUSTER: u32 = 0x1F43_B675;
const CUES: u32 = 0x1C53_BB6B;

/// A cluster's blocks stay within this of its timestamp (block times are
/// 16 bits from it).
const CLUSTER_SPAN_MS: i64 = 30_000;

/// Matroska's track types: what [`Track::kind`] says.
pub const VIDEO: u64 = 0x01;
pub const SUBTITLES: u64 = 0x11;

/// The track a file holds.
pub struct Track<'a> {
    /// [`VIDEO`] or [`SUBTITLES`].
    pub kind: u64,
    pub codec_id: &'a str,
    /// Its codec private data.
    pub private: &'a [u8],
    /// More elements of its entry, written as they are.
    pub extra: &'a [u8],
}

impl<'a> Track<'a> {
    /// A subtitle track, with nothing more in its entry.
    pub fn subtitles(codec_id: &'a str, private: &'a [u8]) -> Self {
        Self { kind: SUBTITLES, codec_id, private, extra: &[] }
    }

    /// Its TrackEntry element.
    fn entry(&self) -> Vec<u8> {
        let mut entry = vec![
            uint_element(0xD7, 1),
            uint_element(0x73C5, 1),
            uint_element(0x83, self.kind),
            uint_element(0x9C, 0),
            element(0x86, self.codec_id.as_bytes()),
        ];
        if !self.private.is_empty() {
            entry.push(element(0x63A2, self.private));
        }
        entry.push(self.extra.to_vec());
        element(0xAE, &entry.concat())
    }
}

/// A block of the track: when it shows (ms), how long (0: until the next
/// one), and its data.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Block {
    pub time_ms: i64,
    pub duration_ms: u64,
    pub data: Vec<u8>,
    /// Its BlockAdditions element, as the source has it, or nothing.
    pub additions: Vec<u8>,
}

/// Writes the track (`codec_id`, its `private` data, its `blocks` in order
/// of time, from 0 on) as a Matroska file at `path`. Blocking.
pub fn write(path: &Path, codec_id: &str, private: &[u8], blocks: &[Block]) -> std::io::Result<()> {
    let out = std::io::BufWriter::new(std::fs::File::create(path)?);
    let mut writer = Writer::new(out, &Track::subtitles(codec_id, private))?;
    writer.push(blocks)?;
    writer.finish()?.into_inner().map_err(|e| e.into_error())?.sync_all()
}

/// The Matroska file [`write`] writes, in memory.
pub fn to_bytes(codec_id: &str, private: &[u8], blocks: &[Block]) -> Vec<u8> {
    let write = || {
        let mut writer = Writer::new(std::io::Cursor::new(Vec::new()), &Track::subtitles(codec_id, private))?;
        writer.push(blocks)?;
        Ok::<_, std::io::Error>(writer.finish()?.into_inner())
    };
    // Writing to memory doesn't fail.
    write().unwrap_or_default()
}

/// Writes a Matroska file of the track a few blocks at a time: its head
/// first (a seek head, Info and Tracks), then clusters as blocks come
/// ([`Writer::push`]), then the Cues ([`Writer::finish`]), which go back to
/// fill in what is known only then: the segment's size, the Cues' place and
/// the duration, each in 8 bytes kept for it.
pub struct Writer<W: Write + Seek> {
    out: W,
    /// Where the segment's data starts: places in the seek head and the Cues
    /// count from there.
    segment: u64,
    /// Where the segment's size, the Cues' place in the seek head and Info's
    /// duration are written, to be filled in once known.
    segment_size_at: u64,
    cues_place_at: u64,
    duration_at: u64,
    /// Where the next cluster goes, from the segment's data.
    cluster_at: u64,
    /// The cue points of the clusters written.
    cues: Vec<u8>,
    /// When the last block written ends (ms).
    end_ms: i64,
}

impl<W: Write + Seek> Writer<W> {
    /// Starts the file of `track` in `out`.
    pub fn new(mut out: W, track: &Track) -> std::io::Result<Self> {
        out.write_all(&element(EBML, &ebml_header()))?;
        out.write_all(&id_bytes(SEGMENT))?;
        // The segment's size, once known.
        let segment_size_at = out.stream_position()?;
        out.write_all(&[0x01, 0, 0, 0, 0, 0, 0, 0])?;
        let segment = out.stream_position()?;

        // The duration last, in 8 bytes, so that it can be told once known.
        let info = element(
            INFO,
            &[
                uint_element(0x2A_D7B1, 1_000_000),
                element(0x4D80, b"Pley"),
                element(0x5741, b"Pley"),
                element(0x4489, &0f64.to_be_bytes()),
            ]
            .concat(),
        );
        let tracks = element(TRACKS, &track.entry());
        // A seek head of fixed size first: the Cues' place is told once known.
        let info_at = seek_head(0, 0).len() as u64;
        let tracks_at = info_at + info.len() as u64;
        out.write_all(&seek_head(info_at, tracks_at))?;
        let cues_place_at = out.stream_position()? - 8;
        out.write_all(&info)?;
        let duration_at = out.stream_position()? - 8;
        out.write_all(&tracks)?;
        let cluster_at = tracks_at + tracks.len() as u64;
        Ok(Self { out, segment, segment_size_at, cues_place_at, duration_at, cluster_at, cues: Vec::new(), end_ms: 0 })
    }

    /// Writes `blocks`, in order of time from 0 on and from those written
    /// before, in clusters of their own.
    pub fn push(&mut self, blocks: &[Block]) -> std::io::Result<()> {
        debug_assert!(blocks.first().is_none_or(|b| b.time_ms >= 0) && blocks.is_sorted_by_key(|b| b.time_ms));
        let Self { out, cues, cluster_at, end_ms, .. } = self;
        write_clusters(out, blocks, |timestamp, len, ends_ms| {
            cues.extend(element(
                0xBB,
                &[
                    uint_element(0xB3, timestamp as u64),
                    element(0xB7, &[uint_element(0xF7, 1), uint_element(0xF1, *cluster_at)].concat()),
                ]
                .concat(),
            ));
            *cluster_at += len;
            *end_ms = (*end_ms).max(ends_ms);
        })
    }

    /// Writes the Cues, fills in the segment's size, the Cues' place and the
    /// duration, and gives back what the file was written to, at its end.
    pub fn finish(mut self) -> std::io::Result<W> {
        let cues_at = self.cluster_at;
        self.out.write_all(&element(CUES, &self.cues))?;
        let end = self.out.stream_position()?;
        for (at, value) in [
            (self.segment_size_at, size8(end - self.segment)),
            (self.cues_place_at, cues_at.to_be_bytes().to_vec()),
            (self.duration_at, (self.end_ms as f64).to_be_bytes().to_vec()),
        ] {
            self.out.seek(SeekFrom::Start(at))?;
            self.out.write_all(&value)?;
        }
        self.out.seek(SeekFrom::Start(end))?;
        Ok(self.out)
    }
}

/// Writes a Matroska stream of the track, for a reader that can't seek: a
/// segment of unknown size, without a seek head, Cues or duration.
pub struct Stream<W: Write> {
    out: W,
    last_ms: i64,
}

impl<W: Write> Stream<W> {
    /// Starts the stream of `track` in `out`.
    pub fn new(mut out: W, track: &Track) -> std::io::Result<Self> {
        out.write_all(&element(EBML, &ebml_header()))?;
        out.write_all(&id_bytes(SEGMENT))?;
        out.write_all(&[0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])?;
        let info = [uint_element(0x2A_D7B1, 1_000_000), element(0x4D80, b"Pley"), element(0x5741, b"Pley")];
        out.write_all(&element(INFO, &info.concat()))?;
        out.write_all(&element(TRACKS, &track.entry()))?;
        Ok(Self { out, last_ms: 0 })
    }

    /// Writes `blocks` as [`Writer::push`] does, and flushes them. An error,
    /// and nothing written, unless they are in order of time.
    pub fn push(&mut self, blocks: &[Block]) -> std::io::Result<()> {
        self.last_ms = in_order(self.last_ms, blocks)?;
        write_clusters(&mut self.out, blocks, |_, _, _| {})?;
        self.out.flush()
    }

    /// Flushes the stream and gives back what it was written to.
    pub fn finish(mut self) -> std::io::Result<W> {
        self.out.flush()?;
        Ok(self.out)
    }
}

/// When the last of `blocks` starts (ms): an error unless they are in order
/// of time, from `last_ms` on.
fn in_order(last_ms: i64, blocks: &[Block]) -> std::io::Result<i64> {
    let mut last_ms = last_ms;
    for block in blocks {
        if block.time_ms < last_ms {
            let message = format!("a block at {} ms comes after one at {last_ms} ms", block.time_ms);
            return Err(std::io::Error::new(std::io::ErrorKind::InvalidInput, message));
        }
        last_ms = block.time_ms;
    }
    Ok(last_ms)
}

/// Writes `blocks` to `out` in clusters, each as it is made, and tells
/// `written` each one's timestamp, length and end (ms).
fn write_clusters(
    out: &mut impl Write,
    blocks: &[Block],
    mut written: impl FnMut(i64, u64, i64),
) -> std::io::Result<()> {
    let mut start = 0;
    while start < blocks.len() {
        let timestamp = blocks[start].time_ms;
        let end = blocks[start..]
            .iter()
            .position(|b| b.time_ms - timestamp > CLUSTER_SPAN_MS)
            .map_or(blocks.len(), |n| start + n);
        let cluster = &blocks[start..end];
        let timestamp_element = uint_element(0xE7, timestamp as u64);
        let parts: Vec<_> = cluster.iter().map(|b| block_parts(b, (b.time_ms - timestamp) as i16)).collect();
        let blocks_len: usize =
            parts.iter().zip(cluster).map(|((head, tail), b)| head.len() + b.data.len() + tail.len()).sum();
        let body_len = (timestamp_element.len() + blocks_len) as u64;
        let head = [id_bytes(CLUSTER), size(body_len)].concat();
        out.write_all(&head)?;
        out.write_all(&timestamp_element)?;
        let mut ends_ms = i64::MIN;
        for ((block_head, tail), block) in parts.iter().zip(cluster) {
            out.write_all(block_head)?;
            out.write_all(&block.data)?;
            out.write_all(tail)?;
            ends_ms = ends_ms.max(block.time_ms.saturating_add(block.duration_ms as i64));
        }
        written(timestamp, head.len() as u64 + body_len, ends_ms);
        start = end;
    }
    Ok(())
}

/// A seek head of fixed size, whatever the places it tells: Info's, Tracks'
/// and, in its last 8 bytes, the Cues', from the segment's data (0 until it
/// is known).
fn seek_head(info_at: u64, tracks_at: u64) -> Vec<u8> {
    let seek = |id: u32, position: u64| {
        element(0x4DBB, &[element(0x53AB, &id_bytes(id)), uint8_element(0x53AC, position)].concat())
    };
    element(SEEK_HEAD, &[seek(INFO, info_at), seek(TRACKS, tracks_at), seek(CUES, 0)].concat())
}

/// A Matroska file of the track with no block yet: what players are given
/// before the first of a file FFmpeg writes is there.
pub fn header_only(codec_id: &str) -> Vec<u8> {
    let entry = Track::subtitles(codec_id, &[]).entry();
    let segment = [element(INFO, &uint_element(0x2A_D7B1, 1_000_000)), element(TRACKS, &entry)].concat();
    [element(EBML, &ebml_header()), element(SEGMENT, &segment)].concat()
}

/// How much of a Matroska file being written (FFmpeg's, its segment's size
/// not known yet) can be read already: up to the end of its last whole
/// element after the segment's start (a cluster, as a rule), once its
/// tracks are there. `None` before that.
pub fn readable(bytes: &[u8]) -> Option<usize> {
    readable_to(bytes).map(|(end, _)| end)
}

/// [`readable`], with how far into the track's time (ms) that goes: the
/// time of the last whole cluster, before which every block is there.
/// `None` for the time until a cluster is whole.
pub fn readable_to(bytes: &[u8]) -> Option<(usize, Option<i64>)> {
    let (id, size, at) = header(bytes, 0)?;
    if id != EBML {
        return None;
    }
    let mut at = at.checked_add(usize::try_from(size?).ok()?)?;
    let (id, _, children) = header(bytes, at)?;
    if id != SEGMENT {
        return None;
    }
    at = children;
    let mut tracks = false;
    let mut end = None;
    let (mut scale_ns, mut last_cluster) = (1_000_000, None);
    while let Some((id, Some(size), data)) = header(bytes, at) {
        let next = data.checked_add(usize::try_from(size).ok()?)?;
        if next > bytes.len() {
            break;
        }
        tracks |= id == TRACKS;
        match id {
            INFO => scale_ns = child_uint(bytes, data, next, 0x2A_D7B1).unwrap_or(scale_ns),
            CLUSTER => last_cluster = child_uint(bytes, data, next, 0xE7).or(last_cluster),
            _ => {}
        }
        at = next;
        end = Some(next);
    }
    let ms = |ticks: u64| i64::try_from(u128::from(ticks) * u128::from(scale_ns) / 1_000_000).unwrap_or(i64::MAX);
    end.filter(|_| tracks).map(|end| (end, last_cluster.map(ms)))
}

/// The unsigned integer `id` among the children of the element whose data
/// is `at..end`.
fn child_uint(bytes: &[u8], mut at: usize, end: usize, id: u32) -> Option<u64> {
    while let Some((child, Some(size), data)) = header(bytes, at) {
        let next = data.checked_add(usize::try_from(size).ok()?)?;
        if next > end {
            return None;
        }
        if child == id {
            return (size <= 8).then(|| bytes[data..next].iter().fold(0, |v, b| (v << 8) | u64::from(*b)));
        }
        at = next;
    }
    None
}

/// The element at `at`: its id, its size (`None`: unknown), and where its
/// data starts; `None` when it isn't all there.
fn header(bytes: &[u8], at: usize) -> Option<(u32, Option<u64>, usize)> {
    let first = *bytes.get(at)?;
    let id_len = first.leading_zeros() as usize + 1;
    if id_len > 4 {
        return None;
    }
    let id = bytes.get(at..at + id_len)?.iter().fold(0u32, |v, b| (v << 8) | u32::from(*b));
    let at = at + id_len;
    let first = *bytes.get(at)?;
    let len = first.leading_zeros() as usize + 1;
    if len > 8 {
        return None;
    }
    let raw = bytes.get(at..at + len)?;
    let marker = if len == 8 { 0 } else { 0xFFu8 >> len };
    let mut size = u64::from(raw[0] & marker);
    let mut unknown = raw[0] & marker == marker;
    for b in &raw[1..] {
        size = (size << 8) | u64::from(*b);
        unknown &= *b == 0xFF;
    }
    Some((id, (!unknown).then_some(size), at + len))
}

fn ebml_header() -> Vec<u8> {
    [
        uint_element(0x4286, 1),
        uint_element(0x42F7, 1),
        uint_element(0x42F2, 4),
        uint_element(0x42F3, 8),
        element(0x4282, b"matroska"),
        uint_element(0x4287, 4),
        uint_element(0x4285, 2),
    ]
    .concat()
}

/// A block's element, `relative` to its cluster's timestamp, but for its
/// data: what comes before it and what after. A BlockGroup with its
/// duration and additions when it has either, else a SimpleBlock marked a
/// keyframe.
fn block_parts(block: &Block, relative: i16) -> (Vec<u8>, Vec<u8>) {
    let [high, low] = relative.to_be_bytes();
    let len = 4 + block.data.len() as u64;
    if block.duration_ms > 0 || !block.additions.is_empty() {
        let inner = [id_bytes(0xA1), size(len), vec![0x81, high, low, 0]].concat();
        let duration = if block.duration_ms > 0 { uint_element(0x9B, block.duration_ms) } else { Vec::new() };
        let tail = [duration, block.additions.clone()].concat();
        let group_len = inner.len() as u64 + block.data.len() as u64 + tail.len() as u64;
        ([id_bytes(0xA0), size(group_len), inner].concat(), tail)
    } else {
        ([id_bytes(0xA3), size(len), vec![0x81, high, low, 0x80]].concat(), Vec::new())
    }
}

fn id_bytes(id: u32) -> Vec<u8> {
    let bytes = id.to_be_bytes();
    let skip = bytes.iter().take_while(|b| **b == 0).count();
    bytes[skip..].to_vec()
}

fn element(id: u32, data: &[u8]) -> Vec<u8> {
    [id_bytes(id), size(data.len() as u64), data.to_vec()].concat()
}

fn uint_element(id: u32, value: u64) -> Vec<u8> {
    let bytes = value.to_be_bytes();
    let skip = bytes.iter().take_while(|b| **b == 0).count().min(7);
    element(id, &bytes[skip..])
}

/// An unsigned integer in 8 bytes, whatever it is (a seek position told
/// once known).
fn uint8_element(id: u32, value: u64) -> Vec<u8> {
    element(id, &value.to_be_bytes())
}

/// An element size as short as it fits (a size of all ones would mean
/// unknown).
fn size(n: u64) -> Vec<u8> {
    let len = (1..=8).find(|len| n < (1u64 << (7 * len)) - 1).unwrap_or(8);
    if len == 8 {
        return size8(n);
    }
    let marked = n | (1u64 << (7 * len));
    marked.to_be_bytes()[8 - len..].to_vec()
}

fn size8(n: u64) -> Vec<u8> {
    let mut bytes = n.to_be_bytes();
    bytes[0] = 0x01;
    bytes.to_vec()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fuzz::{self, Bytes, Rng};

    /// Files being written, changed: read as far as they can be, never past
    /// their end.
    #[test]
    fn any_file_being_written_reads_within_it() {
        let seeds =
            [to_bytes("S_HDMV/PGS", b"", &blocks()), to_bytes("S_VOBSUB", b"palette", &[]), header_only("S_DVBSUB")];
        let input = move |rng: &mut Rng| {
            let seed = &seeds[rng.below(seeds.len())];
            Bytes(if rng.one_in(8) { rng.bytes(512) } else { rng.mutate(seed) })
        };
        let limit = |file: &Bytes| (1 << 20) + 16 * file.0.len();
        fuzz::check("Matroska files being written", 3000, input, limit, |file| {
            if let Some((end, _)) = readable_to(&file.0) {
                assert!(end <= file.0.len());
            }
        });
    }

    fn blocks() -> Vec<Block> {
        vec![
            Block { time_ms: 1_000, duration_ms: 0, data: vec![0x16, 0, 1], additions: Vec::new() },
            Block { time_ms: 2_500, duration_ms: 1_200, data: vec![0x80, 0, 0], additions: Vec::new() },
            // Past a cluster's span: in a cluster of its own.
            Block { time_ms: 95_000, duration_ms: 0, data: vec![0x16, 0, 2], additions: Vec::new() },
        ]
    }

    #[test]
    fn sizes_are_as_short_as_they_fit() {
        assert_eq!(size(0), [0x80]);
        assert_eq!(size(126), [0xFE]);
        assert_eq!(size(127), [0x40, 0x7F], "0xFF would be unknown");
        assert_eq!(size(300), [0x41, 0x2C]);
        assert_eq!(size8(5), [0x01, 0, 0, 0, 0, 0, 0, 5]);
        assert_eq!(header(&[0x1F, 0x43, 0xB6, 0x75, 0x41, 0x2C], 0), Some((CLUSTER, Some(300), 6)));
        assert_eq!(
            header(&[0x1F, 0x43, 0xB6, 0x75, 0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], 0).unwrap().1,
            None
        );
    }

    #[test]
    fn whole_files_are_read_as_written() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("track.mks");
        write(&path, "S_VOBSUB", b"palette: 000000", &blocks()).unwrap();
        let bytes = std::fs::read(&path).unwrap();
        assert_eq!(readable(&bytes), Some(bytes.len()), "every element whole, the segment's size told");
        let (_, segment_size, data) =
            header(&bytes, header(&bytes, 0).map(|(_, s, at)| at + s.unwrap() as usize).unwrap()).unwrap();
        assert_eq!(data + segment_size.unwrap() as usize, bytes.len());
        // What players look for is there, in order.
        let find = |needle: &[u8]| bytes.windows(needle.len()).position(|w| w == needle);
        let (tracks, codec) = (find(&[0x16, 0x54, 0xAE, 0x6B]).unwrap(), find(b"S_VOBSUB").unwrap());
        let palette = find(b"palette: 000000").unwrap();
        let clusters: Vec<usize> =
            bytes.windows(4).enumerate().filter(|(_, w)| *w == [0x1F, 0x43, 0xB6, 0x75]).map(|(i, _)| i).collect();
        assert!(tracks < codec && codec < palette && palette < clusters[0]);
        assert_eq!(clusters.len(), 2);
        // The first block 0 ms into the first cluster (at 1 s), the second a
        // BlockGroup 1.5 s in, lasting 1.2 s, the third 0 ms into the second.
        assert_eq!(&bytes[clusters[0] + 5..clusters[0] + 9], &[0xE7, 0x82, 0x03, 0xE8]);
        let simple = find(&[0xA3, 0x87, 0x81, 0, 0, 0x80, 0x16, 0, 1]).unwrap();
        let group = find(&[0xA1, 0x87, 0x81, 0x05, 0xDC, 0, 0x80, 0, 0, 0x9B, 0x82, 0x04, 0xB0]).unwrap();
        assert!(clusters[0] < simple && simple < group && group < clusters[1]);
        assert!(find(&[0xE7, 0x83, 0x01, 0x73, 0x18, 0xA3, 0x87, 0x81, 0, 0, 0x80, 0x16, 0, 2]).is_some());
        // The seek head says where the Cues are, from the segment's data.
        // (The last of its ids: the seek head names it too.)
        let cues = bytes.windows(4).rposition(|w| w == [0x1C, 0x53, 0xBB, 0x6B]).unwrap();
        let seeks: Vec<usize> =
            bytes.windows(3).enumerate().filter(|(_, w)| *w == [0x53, 0xAC, 0x88]).map(|(i, _)| i).collect();
        let told = u64::from_be_bytes(bytes[seeks[2] + 3..seeks[2] + 11].try_into().unwrap());
        assert_eq!(data + told as usize, cues);
    }

    #[test]
    fn files_being_written_are_read_to_their_last_whole_element() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("track.mks");
        write(&path, "S_HDMV/PGS", &[], &blocks()).unwrap();
        let mut bytes = std::fs::read(&path).unwrap();
        // As FFmpeg writes it: the segment's size unknown until the end.
        let segment = header(&bytes, 0).map(|(_, s, at)| at + s.unwrap() as usize).unwrap();
        bytes[segment + 4..segment + 12].copy_from_slice(&[0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
        let clusters: Vec<usize> =
            bytes.windows(4).enumerate().filter(|(_, w)| *w == [0x1F, 0x43, 0xB6, 0x75]).map(|(i, _)| i).collect();
        // Before the tracks are whole: nothing to read yet.
        let tracks = bytes.windows(4).position(|w| w == [0x16, 0x54, 0xAE, 0x6B]).unwrap();
        assert_eq!(readable(&bytes[..tracks + 6]), None);
        assert_eq!(readable(&bytes[..10]), None);
        // The tracks, then each cluster once it is whole.
        assert_eq!(readable(&bytes[..clusters[0] + 3]), Some(clusters[0]));
        assert_eq!(readable(&bytes[..clusters[1] - 1]), Some(clusters[0]));
        assert_eq!(readable(&bytes[..clusters[1]]), Some(clusters[1]));
        assert_eq!(readable(&bytes[..clusters[1] + 3]), Some(clusters[1]));
        assert_eq!(readable(b"not matroska"), None);
        // How far into the track that goes: to the last whole cluster's time.
        assert_eq!(readable_to(&bytes[..clusters[0] + 3]), Some((clusters[0], None)));
        assert_eq!(readable_to(&bytes[..clusters[1] + 3]), Some((clusters[1], Some(1_000))));
        assert_eq!(readable_to(&bytes), Some((bytes.len(), Some(95_000))));
    }

    #[test]
    fn files_in_memory_are_those_written() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("track.mks");
        write(&path, "S_VOBSUB", b"palette: 000000", &blocks()).unwrap();
        assert_eq!(to_bytes("S_VOBSUB", b"palette: 000000", &blocks()), std::fs::read(&path).unwrap());
    }

    #[test]
    fn files_written_a_few_blocks_at_a_time_are_those_written_at_once() {
        let blocks: Vec<Block> = (0..200)
            .map(|n| Block {
                time_ms: n * 977,
                duration_ms: n as u64 % 3 * 400,
                data: vec![n as u8; 30],
                additions: Vec::new(),
            })
            .collect();
        let mut writer = Writer::new(std::io::Cursor::new(Vec::new()), &Track::subtitles("S_HDMV/PGS", b"")).unwrap();
        // Cut where a cluster ends at once (31 blocks span 29.3 s).
        for chunk in blocks.chunks(31) {
            writer.push(chunk).unwrap();
        }
        assert_eq!(writer.finish().unwrap().into_inner(), to_bytes("S_HDMV/PGS", b"", &blocks));
    }

    #[test]
    fn streams_refuse_blocks_out_of_order() {
        let block = |time_ms| Block { time_ms, duration_ms: 0, data: vec![0x16], additions: Vec::new() };
        let mut stream = Stream::new(Vec::new(), &Track::subtitles("S_HDMV/PGS", b"")).unwrap();
        // Before the start, or before one already written, in this push or
        // an earlier one: an error, and nothing written.
        for refused in [vec![block(-300)], vec![block(2_000), block(1_000)]] {
            assert_eq!(stream.push(&refused).unwrap_err().kind(), std::io::ErrorKind::InvalidInput);
        }
        stream.push(&[block(5_000)]).unwrap();
        let written = stream.out.len();
        assert!(stream.push(&[block(4_000)]).is_err());
        assert_eq!(stream.out.len(), written);
        stream.push(&[block(5_000), block(6_000)]).unwrap();
    }

    #[test]
    fn headers_alone_are_whole_files() {
        let bytes = header_only("S_DVBSUB");
        assert_eq!(readable(&bytes), Some(bytes.len()));
        assert!(bytes.windows(8).any(|w| w == b"S_DVBSUB"));
    }
}
