// SPDX-License-Identifier: AGPL-3.0-only
//! Discovery of the local FFmpeg installation: version, working encoders
//! (test-encodes, not just "compiled in"), tone mappers, throttling support and
//! segment muxer semantics. Results are cached on disk keyed by the binaries'
//! size and modification time, and the GPUs the system shows
//! ([`crate::devices`]), because FFmpeg start-up can be slow (antivirus
//! scanning of large static builds).

use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::sync::Arc;
use std::time::{Duration, Instant, UNIX_EPOCH};

use futures::FutureExt;
use futures::future::Either;
use pley_transcoder_api::{
    Capabilities, EncoderInfo, GpuPipeline, HwAccel, TonemapMode, TonemapQuality, TonemapSpeed, Tonemapper, VideoCodec,
};
use serde::{Deserialize, Serialize};
use tokio::io::AsyncWriteExt;
use tokio::process::Command;
use tokio::sync::Semaphore;

use crate::devices::{self, ChipHidden};
use crate::util::{self, resolve_executable};

/// Bump when detection logic changes so stale caches are ignored.
const DETECTION_REVISION: u32 = 41;

/// Why Dolby Vision profile 5 plays with off colors: no tone mapper chosen
/// applies its reshaping.
pub const DOLBY_VISION_P5_OFF_COLORS: &str = "Dolby Vision P5 plays with off colors: it needs libplacebo, OpenCL \
                                              with BT.2390, or Pley's FFmpeg's tonemapx";

pub struct Ffmpeg {
    pub ffmpeg: PathBuf,
    pub ffprobe: PathBuf,
    pub caps: Capabilities,
    /// `-segment_times` are measured from the first output packet rather than as
    /// absolute timestamps (true for every FFmpeg version tested so far).
    pub segment_times_relative: bool,
}

#[derive(Serialize, Deserialize)]
struct CacheFile {
    key: String,
    caps: Capabilities,
    segment_times_relative: bool,
    /// FFmpeg has `tonemap_opencl`, whether OpenCL works or not
    /// ([`hint_at_mali`]).
    #[serde(default)]
    tonemap_opencl: bool,
}

impl Ffmpeg {
    pub async fn detect(ffmpeg: &Path, ffprobe: &Path, cache_path: &Path, force: bool) -> Self {
        let ffmpeg = resolve_executable(ffmpeg).unwrap_or_else(|| ffmpeg.to_path_buf());
        let ffprobe = resolve_executable(ffprobe).unwrap_or_else(|| ffprobe.to_path_buf());
        let key = cache_key(&ffmpeg, &ffprobe);

        if !force && let Some(cached) = read_cache(cache_path, &key) {
            tracing::info!(
                "ffmpeg {} (cached capabilities): encoders [{}], tone mapping [{}]{}",
                cached.caps.ffmpeg_version.as_deref().unwrap_or("?"),
                encoder_names(&cached.caps),
                tonemapper_names(&cached.caps),
                gpu_summary(&cached.caps),
            );
            warn_of_unknown_chip(&cached.caps);
            warn_of_closed_rockchip_devices(&cached.caps);
            hint_at_mali(&cached.caps, cached.tonemap_opencl);
            return Self { ffmpeg, ffprobe, caps: cached.caps, segment_times_relative: cached.segment_times_relative };
        }

        let started = Instant::now();
        let (caps, relative, tonemap_opencl) = detect_capabilities(&ffmpeg, &ffprobe).await;
        if caps.ffmpeg_available {
            tracing::info!(
                "ffmpeg {} detected in {:.1}s: encoders [{}], tone mapping [{}], dolby vision: {}{}",
                caps.ffmpeg_version.as_deref().unwrap_or("?"),
                started.elapsed().as_secs_f32(),
                encoder_names(&caps),
                tonemapper_names(&caps),
                caps.dolby_vision,
                gpu_summary(&caps),
            );
            warn_of_unknown_chip(&caps);
            warn_of_closed_rockchip_devices(&caps);
            hint_at_mali(&caps, tonemap_opencl);
            let file = CacheFile { key, caps: caps.clone(), segment_times_relative: relative, tonemap_opencl };
            if let Ok(json) = serde_json::to_vec_pretty(&file) {
                let _ = std::fs::write(cache_path, json);
            }
        } else {
            tracing::error!("ffmpeg not found or not working at {}", ffmpeg.display());
        }
        Self { ffmpeg, ffprobe, caps, segment_times_relative: relative }
    }

    /// An ffmpeg command with the common flags applied.
    pub fn command(&self) -> Command {
        let mut cmd = util::command(&self.ffmpeg);
        cmd.arg("-hide_banner").arg("-nostdin");
        cmd
    }

    pub fn probe_command(&self) -> Command {
        let mut cmd = util::command(&self.ffprobe);
        cmd.arg("-hide_banner");
        cmd
    }

    /// The software encoder for `codec`; with `main10`, one that encodes
    /// HEVC Main 10.
    pub fn software_encoder_for(&self, codec: VideoCodec, main10: bool) -> Option<&EncoderInfo> {
        self.caps.encoders.iter().find(|e| e.codec == codec && !e.hardware && (e.main10 || !main10))
    }

    /// Choose an encoder for `codec` honoring the requested acceleration.
    /// Returns the encoder plus a warning when the request could not be met.
    pub fn pick_encoder(&self, codec: VideoCodec, accel: HwAccel) -> (Option<&EncoderInfo>, Option<String>) {
        self.pick(codec, accel, false)
    }

    /// [`Ffmpeg::pick_encoder`] among the HEVC encoders that encode Main 10
    /// (transcodes that keep HDR): a hardware one, else the software one.
    pub fn pick_main10_encoder(&self, accel: HwAccel) -> (Option<&EncoderInfo>, Option<String>) {
        self.pick(VideoCodec::Hevc, accel, true)
    }

    fn pick(&self, codec: VideoCodec, accel: HwAccel, main10: bool) -> (Option<&EncoderInfo>, Option<String>) {
        // Vulkan's encoder makes H.264 only: HEVC is encoded as if nothing was asked.
        let accel = if main10 && accel == HwAccel::Vulkan { HwAccel::Auto } else { accel };
        let hardware = |a: Option<HwAccel>| {
            self.caps
                .encoders
                .iter()
                .find(|e| e.codec == codec && e.hardware && (e.main10 || !main10) && a.is_none_or(|a| e.accel == a))
        };
        let software = || self.software_encoder_for(codec, main10);
        match accel {
            HwAccel::None => (software(), None),
            HwAccel::Auto => (hardware(None).or_else(software), None),
            wanted => match hardware(Some(wanted)) {
                Some(enc) => (Some(enc), None),
                None => (
                    software(),
                    Some(format!("hardware encoder for {wanted:?} is not available, using software encoding")),
                ),
            },
        }
    }

    /// Whether `mapper` applies Dolby Vision's reshaping, which profile 5
    /// has no picture without: libplacebo, OpenCL with BT.2390 (Pley's
    /// FFmpeg), NVIDIA's and the Mac's own tone mappers, and the CPU's where
    /// it is Pley's FFmpeg's `tonemapx` ([`reshapes_on_the_cpu`]).
    pub fn reshapes_dolby_vision(&self, mapper: Tonemapper) -> bool {
        match mapper {
            Tonemapper::Libplacebo | Tonemapper::Cuda | Tonemapper::Videotoolbox => true,
            Tonemapper::Opencl => self.caps.opencl_bt2390,
            Tonemapper::Zscale => reshapes_on_the_cpu(&self.caps),
            Tonemapper::QuickSync => false,
        }
    }

    /// The tone mapper of `accel`'s own GPU, where its start-up test passed:
    /// CUDA's on NVIDIA's, Metal's on the Mac's.
    pub fn own_tonemapper(&self, accel: HwAccel) -> Option<Tonemapper> {
        match accel {
            HwAccel::Nvenc if self.caps.cuda_tonemap => Some(Tonemapper::Cuda),
            HwAccel::Videotoolbox if self.caps.vt_tonemap => Some(Tonemapper::Videotoolbox),
            _ => None,
        }
    }

    /// Choose a tone mapper. `dolby_vision_p5` requests a mapper that applies
    /// the Dolby Vision RPU ([`Ffmpeg::reshapes_dolby_vision`]): the first
    /// that does, so libplacebo on a GPU, and on a CPU's Vulkan only where
    /// no other does. With `vaapi` (a VAAPI encoder takes the frames) only
    /// those whose frames reach it are chosen
    /// ([`Capabilities::vaapi_tonemappers`], and the CPU's).
    pub fn pick_tonemapper(
        &self,
        mode: TonemapMode,
        dolby_vision_p5: bool,
        vaapi: bool,
    ) -> (Option<Tonemapper>, Vec<String>) {
        let reaches_encoder =
            |m: &Tonemapper| !vaapi || *m == Tonemapper::Zscale || self.caps.vaapi_tonemappers.contains(m);
        let available: &Vec<Tonemapper> = &self.caps.tonemappers.iter().copied().filter(reaches_encoder).collect();
        let mut warnings = Vec::new();
        let auto = || {
            let reshaping = available.iter().copied().find(|t| self.reshapes_dolby_vision(*t));
            reshaping.filter(|_| dolby_vision_p5).or_else(|| available.first().copied())
        };
        let choice = match mode {
            TonemapMode::None => {
                warnings.push("tone mapping off".into());
                None
            }
            TonemapMode::Auto => auto(),
            specific => {
                let wanted = match specific {
                    TonemapMode::Libplacebo => Tonemapper::Libplacebo,
                    TonemapMode::Opencl => Tonemapper::Opencl,
                    _ => Tonemapper::Zscale,
                };
                if available.contains(&wanted) {
                    Some(wanted)
                } else if self.caps.tonemappers.contains(&wanted) {
                    warnings
                        .push(format!("tone mapper {} can't hand its frames to the VAAPI encoder", wanted.as_str()));
                    auto()
                } else {
                    warnings.push(format!("tone mapper {} is not available", wanted.as_str()));
                    auto()
                }
            }
        };
        if choice.is_none() && mode != TonemapMode::None {
            warnings.push("no tone mapper available".into());
        }
        if dolby_vision_p5 && choice.is_some_and(|t| !self.reshapes_dolby_vision(t)) {
            warnings.push(DOLBY_VISION_P5_OFF_COLORS.into());
        }
        (choice, warnings)
    }
}

fn encoder_names(caps: &Capabilities) -> String {
    caps.encoders
        .iter()
        .map(|e| if e.main10 { format!("{} (main10)", e.name) } else { e.name.clone() })
        .collect::<Vec<_>>()
        .join(", ")
}

/// libplacebo's measured speed and the AMD paths, for the log.
fn gpu_summary(caps: &Capabilities) -> String {
    let mut parts = Vec::new();
    if let Some(s) = caps.tonemap_speed {
        parts.push(format!("libplacebo 4K at {:.0}/{:.0}/{:.0} fps (high/balanced/fast)", s.high, s.balanced, s.fast));
    }
    if caps.amf_upload {
        parts.push("AMF fed from the GPU".to_owned());
    }
    if caps.qsv_opencl_dovi {
        parts.push("Dolby Vision on OpenCL".to_owned());
    }
    if caps.qsv_opencl_hdr10 {
        parts.push("HDR10 on OpenCL".to_owned());
    }
    // What Rockchip's decoder takes, which nothing else says: a codec
    // missing here is decoded on the CPU, and HDR in 10 bits is tone mapped
    // from its decoder only where RGA brings it in P010.
    if let Some(p) = caps.gpu_pipelines.iter().find(|p| p.accel == HwAccel::Rkmpp) {
        // Straight into its encoder only what reaches memory too, as the
        // planner has it (a software encoder standing in gets it that way).
        let zero_copy: Vec<&str> = p.codecs.iter().filter(|c| p.to_memory.contains(c)).map(String::as_str).collect();
        parts.push(format!(
            "Rockchip decodes [{}], straight into its encoder [{}], in 10 bits for tone mapping [{}]",
            p.to_memory.join(", "),
            zero_copy.join(", "),
            p.p010.join(", ")
        ));
    } else if caps.encoders.iter().any(|e| e.hardware && e.accel == HwAccel::Rkmpp) {
        parts.push("Rockchip decodes nothing: no start-up test showed its decoder working".to_owned());
    }
    if caps.rkmpp_opencl {
        parts.push("HDR tone mapped on the Mali GPU".to_owned());
    }
    if caps.rkmpp_opencl_dovi {
        parts.push("Dolby Vision from Rockchip's decoder tone mapped on the Mali GPU".to_owned());
    } else if caps.rkmpp_dovi {
        parts.push("Dolby Vision's metadata from Rockchip's decoder".to_owned());
    }
    if caps.rga_turns {
        parts.push("turned pictures turned by RGA".to_owned());
    }
    parts.iter().map(|p| format!(", {p}")).collect()
}

/// At every start, as long as Rockchip's MPP can't tell the chip
/// ([`Capabilities::rockchip_chip_unknown`]), what that costs and the fix.
/// What hides the chip is asked now, not kept with the capabilities: it
/// changes once one of the two options is given, and the cache's key
/// doesn't.
fn warn_of_unknown_chip(caps: &Capabilities) {
    if caps.rockchip_chip_unknown
        && let Some(cause) = devices::rockchip_chip_hidden()
    {
        tracing::warn!("{}", unknown_chip_warning(cause));
    }
}

/// Rockchip's devices that Pley may not open, said at every start where
/// FFmpeg has Rockchip's decoder: a test by hand as root opens them, and
/// nothing else would say why the CPU decodes
/// ([`devices::rockchip_devices_closed`]).
fn warn_of_closed_rockchip_devices(caps: &Capabilities) {
    if !caps.hwaccels.iter().any(|h| h == "rkmpp") {
        return;
    }
    for device in devices::rockchip_devices_closed() {
        tracing::warn!("{}", closed_device_warning(device));
    }
}

/// [`warn_of_closed_rockchip_devices`]' words for one device: what it
/// keeps from the chip, and how Pley gets it.
fn closed_device_warning(device: &str) -> String {
    const HELP: &str = "(deploy/docker/README.md, Troubleshooting)";
    let (engine, lost) = if device == "/dev/rga" {
        ("RGA", "the CPU decodes video for Rockchip's encoder")
    } else {
        ("MPP", "nothing is decoded or encoded on the chip")
    };
    format!(
        "Pley may not open {device}, Rockchip's {engine}, so {lost}: give the user Pley runs as its group; one in \
         root's group needs a group of its own on the host {HELP}"
    )
}

/// [`warn_of_unknown_chip`]'s words: the Docker option that is missing, by
/// what hides the chip, and the compose add-on that has it.
fn unknown_chip_warning(cause: ChipHidden) -> String {
    let fix = match cause {
        // Docker's mask hides AppArmor's refusal too: naming both options
        // spares a host with AppArmor a second round.
        ChipHidden::Masked => {
            "The file is missing or empty, as where Docker hides it: give the container `security_opt: \
             systempaths=unconfined` (compose.rockchip.yaml), and `apparmor=unconfined` too on a host with AppArmor \
             (compose.rockchip.apparmor.yaml)"
        }
        ChipHidden::Denied => {
            "The file is there but reading it is refused, as AppArmor's profile for Docker does: give the container \
             `security_opt: apparmor=unconfined` (compose.rockchip.apparmor.yaml)"
        }
    };
    format!(
        "Rockchip's MPP can't read the device tree ({}), so it decodes and encodes H.264 but not HEVC, VP9 or AV1. \
         {fix}",
        devices::DEVICE_TREE_CHIP
    )
}

/// Whether the CPU's tone mapper reshapes Dolby Vision profile 5: Pley's
/// own FFmpeg's `tonemapx` (version `…-pley`, deploy/ffmpeg), which keeps
/// one buffer for the metadata (patch 1003). jellyfin-ffmpeg's takes a new
/// one at every frame and keeps them all, some 240 MB an hour: there
/// tonemapx tone maps the rest, its Dolby Vision metadata unread, and
/// profile 5 goes to a tone mapper that reshapes it where there is one,
/// else plays with off colors, as it did with zimg's chain.
pub fn reshapes_on_the_cpu(caps: &Capabilities) -> bool {
    caps.tonemapx && caps.ffmpeg_version.as_deref().is_some_and(|v| v.ends_with("-pley"))
}

/// At every start, as long as a Mali GPU is here but OpenCL doesn't tone
/// map on it with an FFmpeg that has `tonemap_opencl` ([`devices::mali_hint`]),
/// what it needs.
fn hint_at_mali(caps: &Capabilities, tonemap_opencl: bool) {
    let mali = cfg!(target_os = "linux") && Path::new(devices::MALI_DEVICE).exists();
    let works = caps.tonemappers.contains(&Tonemapper::Opencl);
    if let Some(hint) = devices::mali_hint(mali, tonemap_opencl, works) {
        tracing::warn!("{hint}");
    }
}

fn tonemapper_names(caps: &Capabilities) -> String {
    let own = [
        caps.qsv_tonemap.then_some(Tonemapper::QuickSync),
        caps.cuda_tonemap.then_some(Tonemapper::Cuda),
        caps.vt_tonemap.then_some(Tonemapper::Videotoolbox),
    ];
    let name = |t: Tonemapper| match t {
        Tonemapper::Zscale if caps.tonemap_lut => "tonemap_lut",
        Tonemapper::Zscale if caps.tonemapx => "tonemapx",
        t => t.as_str(),
    };
    caps.tonemappers.iter().copied().chain(own.into_iter().flatten()).map(name).collect::<Vec<_>>().join(", ")
}

fn cache_key(ffmpeg: &Path, ffprobe: &Path) -> String {
    let stamp = |p: &Path| {
        std::fs::metadata(p)
            .map(|m| {
                let mtime =
                    m.modified().ok().and_then(|t| t.duration_since(UNIX_EPOCH).ok()).map(|d| d.as_secs()).unwrap_or(0);
                format!("{}:{}:{}", p.display(), m.len(), mtime)
            })
            .unwrap_or_else(|_| format!("{}:missing", p.display()))
    };
    format!(
        "rev{DETECTION_REVISION}|{}|{}|{}|{}",
        env!("CARGO_PKG_VERSION"),
        stamp(ffmpeg),
        stamp(ffprobe),
        devices::stamp()
    )
}

fn read_cache(path: &Path, key: &str) -> Option<CacheFile> {
    let bytes = std::fs::read(path).ok()?;
    let file: CacheFile = serde_json::from_slice(&bytes).ok()?;
    (file.key == key && file.caps.ffmpeg_available).then_some(file)
}

struct Output {
    success: bool,
    text: String,
}

async fn run(program: &Path, args: &[&str], timeout: Duration) -> Option<Output> {
    run_fed(program, args, &[], timeout).await
}

/// [`run`], with `input` on the program's standard input.
async fn run_fed(program: &Path, args: &[&str], input: &[u8], timeout: Duration) -> Option<Output> {
    let mut cmd = util::command(program);
    let stdin = if input.is_empty() { Stdio::null() } else { Stdio::piped() };
    cmd.args(args).stdin(stdin).stdout(Stdio::piped()).stderr(Stdio::piped());
    let mut child = cmd.spawn().ok()?;
    let fed = child.stdin.take();
    let feed = async {
        // A program that stops reading says why itself.
        if let Some(mut stdin) = fed {
            let _ = stdin.write_all(input).await;
        }
    };
    let ran = async { tokio::join!(feed, child.wait_with_output()).1 };
    let output = tokio::time::timeout(timeout, ran).await.ok()?.ok()?;
    let mut text = String::from_utf8_lossy(&output.stdout).into_owned();
    text.push_str(&String::from_utf8_lossy(&output.stderr));
    Some(Output { success: output.status.success(), text })
}

/// What a failed test's FFmpeg said, for the log: its first line, which
/// is usually the cause, and its last two, or that it didn't finish.
fn ffmpeg_said(output: Option<&Output>) -> String {
    let Some(output) = output else { return "it didn't start or didn't finish in time".to_owned() };
    let lines: Vec<&str> = output.text.lines().map(str::trim).filter(|l| !l.is_empty()).collect();
    match lines.as_slice() {
        [] => "FFmpeg said nothing".to_owned(),
        [first, .., before_last, last] if lines.len() > 4 => format!("{first} | … | {before_last} | {last}"),
        _ => lines.join(" | "),
    }
}

/// Encoder candidates in order of preference, with the extra arguments needed
/// to drive a test encode.
fn encoder_candidates() -> Vec<(&'static str, VideoCodec, HwAccel)> {
    let mut list = Vec::new();
    for (codec, prefix, sw) in [(VideoCodec::H264, "h264", "libx264"), (VideoCodec::Hevc, "hevc", "libx265")] {
        if cfg!(any(windows, target_os = "linux")) {
            list.push((leak(format!("{prefix}_nvenc")), codec, HwAccel::Nvenc));
            list.push((leak(format!("{prefix}_qsv")), codec, HwAccel::Qsv));
            list.push((leak(format!("{prefix}_amf")), codec, HwAccel::Amf));
        }
        if cfg!(target_os = "linux") {
            list.push((leak(format!("{prefix}_vaapi")), codec, HwAccel::Vaapi));
            list.push((leak(format!("{prefix}_rkmpp")), codec, HwAccel::Rkmpp));
        }
        if cfg!(target_os = "macos") {
            list.push((leak(format!("{prefix}_videotoolbox")), codec, HwAccel::Videotoolbox));
        }
        list.push((sw, codec, HwAccel::None));
    }
    list
}

fn leak(s: String) -> &'static str {
    Box::leak(s.into_boxed_str())
}

/// What a start-up encode with an encoder of `accel` reads, before its own
/// options: `frames` frames of lavfi's `input`, in 10 bits for `main10`,
/// on the device of the encoder's GPU (uploaded to VAAPI's), as jobs give
/// it its frames.
fn encoder_input(accel: HwAccel, main10: bool, input: &str, frames: u32) -> Vec<String> {
    let mut args: Vec<&str> = vec!["-hide_banner", "-nostdin", "-loglevel", "error"];
    if accel == HwAccel::Vaapi {
        args.extend(["-vaapi_device", devices::vaapi_device()]);
    }
    // On Intel's GPU, as jobs encode.
    let qsv = crate::plan::qsv_vaapi_devices(devices::qsv_device());
    if accel == HwAccel::Qsv && crate::plan::QSV_ON_VAAPI {
        args.extend(qsv.iter().map(String::as_str));
    }
    let frames = frames.to_string();
    args.extend(["-f", "lavfi", "-i", input, "-frames:v", &frames]);
    match (accel, main10) {
        (HwAccel::Vaapi, false) => args.extend(["-vf", "format=nv12,hwupload"]),
        (HwAccel::Vaapi, true) => args.extend(["-vf", "format=p010,hwupload"]),
        (HwAccel::Rkmpp, _) => args.extend(["-pix_fmt", "nv12"]),
        (_, false) => args.extend(["-pix_fmt", "yuv420p"]),
        (_, true) => args.extend(["-pix_fmt", crate::plan::ten_bit_format(accel)]),
    }
    args.into_iter().map(str::to_owned).collect()
}

/// A test encode with `name`; `main10`: 10-bit HEVC (Main 10), as
/// transcodes that keep HDR encode it ([`crate::plan`]'s encoder arguments);
/// `low_power`: Quick Sync's low-power mode, which older Intel GPUs lack.
async fn test_encoder(ffmpeg: &Path, name: &str, accel: HwAccel, main10: bool, low_power: bool) -> bool {
    let input = encoder_input(accel, main10, "color=black:s=320x240:r=25:d=0.2", 3);
    let mut args: Vec<&str> = input.iter().map(String::as_str).collect();
    args.extend(["-c:v", name]);
    if low_power {
        args.extend(crate::plan::QSV_LOW_POWER);
    }
    // Rate control as jobs ask for it: Quick Sync's H.264 in low power
    // without bitrate control per macroblock (see `plan::QSV_VBR`).
    match accel {
        HwAccel::Qsv if low_power && !main10 && name.starts_with("h264") => {
            args.extend(["-b:v", "1000k", "-maxrate", "1000001"]);
        }
        HwAccel::Qsv => args.extend(crate::plan::QSV_VBR.iter().chain(&["-b:v", "1000k", "-maxrate", "1000001"])),
        HwAccel::Vaapi => args.extend(crate::plan::VAAPI_VBR.iter().chain(&["-b:v", "1000k", "-maxrate", "1000k"])),
        HwAccel::Rkmpp => {
            args.extend(crate::plan::RKMPP_VBR.iter().chain(&["-b:v", "1000k", "-maxrate", "1000k"]));
            args.extend(crate::plan::RKMPP_IN_ORDER);
        }
        _ => {}
    }
    if main10 {
        args.extend(["-profile:v", "main10"]);
        // libx265 would write a source's Dolby Vision metadata, which
        // transcodes leave out (FFmpeg 7.1 and later have the option).
        if accel == HwAccel::None {
            args.extend(["-dolbyvision", "0"]);
        }
    }
    if accel == HwAccel::Rkmpp {
        // Into both of the jobs' segment formats, each process's keyframes
        // forced: Rockchip's encoder writes its parameter sets with each
        // keyframe for MPEG-TS, and once, as fMP4's init segment, for fMP4.
        args.extend(["-force_key_frames", "expr:gte(t,n_forced*0.04)"]);
        let fmp4 = [args.as_slice(), &["-f", "mp4", "-movflags", crate::plan::FMP4_MOVFLAGS, "-"]].concat();
        args.extend(["-f", "mpegts", "-"]);
        return passes(ffmpeg, &args).await && passes(ffmpeg, &fmp4).await;
    }
    args.extend(["-f", "null", "-"]);
    passes(ffmpeg, &args).await
}

/// Whether `filter` (`h264_metadata`, `hevc_metadata`) writes a sample
/// aspect ratio into the stream of Rockchip's encoder `name`, as jobs have
/// it written ([`crate::plan::VideoOut::rkmpp_sample_aspect`]): in both
/// segment formats, each frame a forced keyframe.
async fn test_rkmpp_sample_aspect(ffmpeg: &Path, name: &str, filter: &str) -> bool {
    let bsf = format!("{filter}=sample_aspect_ratio=64/45");
    let mut args = vec!["-hide_banner", "-nostdin", "-loglevel", "error", "-f", "lavfi", "-i"];
    args.extend(["color=black:s=320x240:r=25:d=0.2", "-frames:v", "3", "-pix_fmt", "nv12", "-c:v", name]);
    args.extend(crate::plan::RKMPP_VBR);
    args.extend(["-b:v", "1000k", "-maxrate", "1000k"]);
    args.extend(crate::plan::RKMPP_IN_ORDER);
    args.extend(["-force_key_frames", "expr:gte(t,n_forced*0.04)", "-bsf:v", &bsf]);
    let fmp4 = [args.as_slice(), &["-f", "mp4", "-movflags", crate::plan::FMP4_MOVFLAGS, "-"]].concat();
    args.extend(["-f", "mpegts", "-"]);
    passes(ffmpeg, &args).await && passes(ffmpeg, &fmp4).await
}

/// The frame rate of [`measure_reorder`]'s frames.
const REORDER_TEST_RATE: f64 = 25.0;

/// The most frames [`measure_reorder`] believes an encoder holds back:
/// x264's and x265's deepest B-frame pyramids hold back fewer.
const MAX_REORDER_FRAMES: f64 = 8.0;

/// How many frames the encoder that `options` set up (as jobs give them,
/// `-c:v` first) shows a keyframe after it decodes it, with its frames on
/// the device of `accel`: ten frames of a moving picture, a keyframe forced
/// at the start and halfway, as segments force them, timed by FFmpeg's
/// `framecrc`. The segment muxer cuts where a keyframe comes in decoding
/// order, which is where a process restarted there starts its sound
/// ([`crate::plan`]'s reorder delay). `None` where the encode fails, or
/// its times make no sense.
async fn measure_reorder(ffmpeg: &Path, accel: HwAccel, options: &[String]) -> Option<u8> {
    let mut args = encoder_input(accel, false, &format!("testsrc2=s=320x240:r={REORDER_TEST_RATE}"), 10);
    args.extend(options.iter().cloned());
    args.extend(["-force_key_frames", "expr:gte(t,n_forced*0.2)", "-f", "framecrc", "-"].map(String::from));
    let refs: Vec<&str> = args.iter().map(String::as_str).collect();
    let out = run(ffmpeg, &refs, Duration::from_secs(30)).await.filter(|out| out.success)?;
    reorder_frames(&out.text, REORDER_TEST_RATE)
}

/// The most frames a keyframe of a `framecrc` listing of video at `fps`
/// frames a second is shown after it is decoded. `None` without a time
/// base or a keyframe, where a packet has no time or is decoded after it
/// is shown, and past [`MAX_REORDER_FRAMES`].
fn reorder_frames(listing: &str, fps: f64) -> Option<u8> {
    let mut base = None;
    let mut most = None::<f64>;
    for line in listing.lines().map(str::trim) {
        if let Some(tb) = line.strip_prefix("#tb 0:") {
            let (num, den) = tb.trim().split_once('/')?;
            let (num, den) = (num.parse::<i64>().ok()?, den.parse::<i64>().ok()?);
            base = (num > 0 && den > 0).then_some((num as f64, den as f64));
            continue;
        }
        // The stream, decoding and presentation times, duration, size and
        // checksum; then the flags, where they aren't a keyframe's alone.
        let fields: Vec<&str> = line.split(',').map(str::trim).collect();
        let ["0", dts, pts, _, _, _, ref rest @ ..] = fields[..] else { continue };
        let (Ok(dts), Ok(pts)) = (dts.parse::<i64>(), pts.parse::<i64>()) else { continue };
        // FFmpeg writes no time as the least number there is.
        if dts == i64::MIN || pts == i64::MIN || dts > pts {
            return None;
        }
        let flags = match rest.iter().find_map(|field| field.strip_prefix("F=0x")) {
            Some(hex) => u32::from_str_radix(hex, 16).ok()?,
            None => 1,
        };
        if flags & 1 == 0 {
            continue;
        }
        let (num, den) = base?;
        let frames = pts.checked_sub(dts)? as f64 * num / den * fps;
        most = Some(most.map_or(frames, |most| most.max(frames)));
    }
    let frames = most?.round();
    (frames <= MAX_REORDER_FRAMES).then_some(frames as u8)
}

async fn passes(ffmpeg: &Path, args: &[&str]) -> bool {
    matches!(run(ffmpeg, args, Duration::from_secs(30)).await, Some(Output { success: true, .. }))
}

const HDR_TAGS: &str = "setparams=color_trc=smpte2084:color_primaries=bt2020:colorspace=bt2020nc";

/// Frames without color properties, as Dolby Vision profile 5's come:
/// what tone maps them goes by their metadata, or fails.
const UNTAGGED: &str = "setparams=color_trc=unknown:color_primaries=unknown:colorspace=unknown";

/// The tone mappers' start-up tests, on HDR-tagged frames.
fn libplacebo_test_graph() -> String {
    format!(
        "{HDR_TAGS},libplacebo=w=160:h=120:format=yuv420p:colorspace=bt709:color_primaries=bt709:color_trc=bt709:{}:{}",
        crate::plan::PLACEBO_CURVE,
        crate::plan::PLACEBO_STATIC_PEAK
    )
}

/// Whether `tonemapx` (Pley's FFmpeg, jellyfin-ffmpeg) tone maps as
/// transcodes run it, from planar frames and from P010: its loops are
/// picked by what the CPU has, and a build whose own don't run here fails
/// here rather than in a job.
async fn test_tonemapx(ffmpeg: &Path) -> bool {
    let planar = format!("{HDR_TAGS},format=yuv420p10le,{}", crate::plan::tonemapx(Some(1000), false, false));
    let p010 = format!("{HDR_TAGS},format=p010le,{}", crate::plan::tonemapx(None, true, true));
    let (planar, p010) = tokio::join!(test_filter(ffmpeg, &[], &planar), test_filter(ffmpeg, &[], &p010));
    planar && p010
}

/// Whether Pley's FFmpeg's `tonemap_lut` tone maps as transcodes run it:
/// from planar frames at their size, and from P010 into NV12, scaled.
async fn test_tonemap_lut(ffmpeg: &Path) -> bool {
    let planar = format!("{HDR_TAGS},format=yuv420p10le,{}", crate::plan::tonemap_lut(None, false));
    let p010 = format!("{HDR_TAGS},format=p010le,{}", crate::plan::tonemap_lut(Some((80, 60)), true));
    let (planar, p010) = tokio::join!(test_filter(ffmpeg, &[], &planar), test_filter(ffmpeg, &[], &p010));
    planar && p010
}

fn opencl_test_graph() -> String {
    format!(
        "{HDR_TAGS},format=p010,hwupload,tonemap_opencl=tonemap=hable:desat=0:t=bt709:m=bt709:p=bt709:format=nv12,hwdownload,format=nv12"
    )
}

/// Whether a tone mapper's frames reach a VAAPI encoder as transcodes hand
/// them over: the mapper's device (`vulkan=vk`, `opencl=ocl`, named `name`)
/// made from VAAPI's, the frames uploaded back to VAAPI's at the end
/// ([`crate::plan::VAAPI_UPLOAD`]). A plain `hwupload` there would upload
/// to the mapper's device, which the encoder can't take.
async fn test_vaapi_chain(ffmpeg: &Path, device: &str, name: &str, graph: &str) -> bool {
    let vf = format!("{graph},format=nv12,{}", crate::plan::VAAPI_UPLOAD);
    let mut args: Vec<String> = ["-hide_banner", "-nostdin", "-loglevel", "error"].map(String::from).to_vec();
    args.extend(crate::plan::vaapi_filter_devices(device, devices::vaapi_device()));
    args.extend(
        [
            "-filter_hw_device",
            name,
            "-f",
            "lavfi",
            "-i",
            "color=gray:s=320x240:r=25:d=0.2",
            "-vf",
            &vf,
            "-frames:v",
            "3",
        ]
        .map(String::from),
    );
    args.extend(["-c:v", "h264_vaapi", "-f", "null", "-"].map(String::from));
    let refs: Vec<&str> = args.iter().map(String::as_str).collect();
    matches!(run(ffmpeg, &refs, Duration::from_secs(30)).await, Some(Output { success: true, .. }))
}

/// Whether FFmpeg's Vulkan device is a GPU, as far as it says: Mesa's
/// llvmpipe (in every Mesa install, and in the Docker image) is Vulkan on
/// the CPU.
async fn vulkan_on_gpu(ffmpeg: &Path) -> bool {
    let args = [
        "-hide_banner",
        "-nostdin",
        "-loglevel",
        "verbose",
        "-init_hw_device",
        "vulkan=vk",
        "-f",
        "lavfi",
        "-i",
        "nullsrc=s=16x16:d=0.04",
        "-frames:v",
        "1",
        "-f",
        "null",
        "-",
    ];
    run(ffmpeg, &args, Duration::from_secs(30)).await.is_none_or(|out| !software_vulkan(&out.text))
}

/// FFmpeg's verbose log choosing a CPU device: "Device 0 selected: llvmpipe
/// (LLVM 19.1.7, 256 bits) (software) (0x0)".
fn software_vulkan(log: &str) -> bool {
    log.lines().any(|line| line.contains(" selected: ") && line.contains("(software)"))
}

/// Whether AMF encodes frames FFmpeg uploads to the AMD GPU (Direct3D 11),
/// as transcodes that filter in memory send them ([`crate::plan`]).
async fn test_amf_upload(ffmpeg: &Path) -> bool {
    let args = [
        "-hide_banner",
        "-nostdin",
        "-loglevel",
        "error",
        "-init_hw_device",
        crate::plan::AMF_D3D11_DEVICE,
        "-filter_hw_device",
        "dx",
        "-f",
        "lavfi",
        "-i",
        "color=black:s=320x240:r=25:d=0.2",
        "-frames:v",
        "3",
        "-vf",
        "format=nv12,hwupload",
        "-c:v",
        "h264_amf",
        "-f",
        "null",
        "-",
    ];
    matches!(run(ffmpeg, &args, Duration::from_secs(30)).await, Some(Output { success: true, .. }))
}

/// How long measuring libplacebo may take at most: the server waits two
/// minutes for the transcoder to start.
const TONEMAP_MEASURE_BUDGET: Duration = Duration::from_secs(20);

/// libplacebo's speed at each quality ([`TonemapSpeed`]): synthetic 4K PQ
/// frames from memory tone mapped to 4K SDR and back, as transcodes without
/// Vulkan decoding do, timed over 6 and 42 frames so that FFmpeg's and
/// Vulkan's start drop out (fewer frames gave speeds 40 % apart from one run
/// to the next). Measured alone, after the other tests, the cheapest quality
/// first: where a slow GPU runs out of time, the qualities left unmeasured
/// are never taken.
async fn measure_tonemap_speed(ffmpeg: &Path) -> Option<TonemapSpeed> {
    let time = |quality: TonemapQuality, frames: u32| async move {
        let vf = format!(
            "{HDR_TAGS},libplacebo=w=3840:h=2160:format=nv12:colorspace=bt709:color_primaries=bt709:color_trc=bt709:range=tv:{}:{}{}",
            crate::plan::PLACEBO_CURVE,
            crate::plan::PLACEBO_STATIC_PEAK,
            crate::plan::placebo_quality_options(quality, (3840, 2160), (3840, 2160), true)
        );
        let frames = frames.to_string();
        let args = [
            "-hide_banner",
            "-nostdin",
            "-loglevel",
            "error",
            "-init_hw_device",
            "vulkan=vk",
            "-filter_hw_device",
            "vk",
            "-f",
            "lavfi",
            "-i",
            "color=gray:s=3840x2160:r=24,format=p010le",
            "-vf",
            &vf,
            "-frames:v",
            &frames,
            "-f",
            "null",
            "-",
        ];
        let started = Instant::now();
        let ok = matches!(run(ffmpeg, &args, Duration::from_secs(60)).await, Some(Output { success: true, .. }));
        ok.then(|| started.elapsed().as_secs_f64())
    };
    let started = Instant::now();
    // The first libplacebo process starts slower than the rest (Vulkan's
    // and the driver's first start, shaders compiled): timed, its 6 frames
    // took as long as 42 after it, and `fast` read 720 frames a second on an
    // Iris Xe that makes 150. It warms up untimed.
    let _ = time(TonemapQuality::Fast, 6).await;
    let mut speed = TonemapSpeed::default();
    // The qualities whose runs finished, though maybe too fast to time.
    let (mut fast_ran, mut balanced_ran) = (false, false);
    for quality in [TonemapQuality::Fast, TonemapQuality::Balanced, TonemapQuality::High] {
        // Twice where the time allows, the faster short and the faster long
        // run counting, each on its own: other work on the GPU (seek
        // previews being made, say) and a process's start only ever slow a
        // run down. Measured alone, balanced read 37 frames a second beside a
        // library's seek previews against 53 to 56 without. Pairing the runs
        // instead, a slow short run read as a fast quality: `high` at 172
        // and 283 frames a second where it makes 52.
        let (mut short, mut long) = (f64::INFINITY, f64::INFINITY);
        for attempt in 0..2 {
            let limit = if attempt == 0 { TONEMAP_MEASURE_BUDGET } else { TONEMAP_MEASURE_BUDGET * 3 / 4 };
            if started.elapsed() > limit {
                break;
            }
            if let (Some(s), Some(l)) = (time(quality, 6).await, time(quality, 42).await) {
                (short, long) = (short.min(s), long.min(l));
            }
        }
        let ran = short.is_finite() && long.is_finite();
        match quality {
            TonemapQuality::Fast => fast_ran = ran,
            TonemapQuality::Balanced => balanced_ran = ran,
            TonemapQuality::High => {}
        }
        if let Some(fps) = frames_a_second(short, long) {
            let measured = match quality {
                TonemapQuality::Fast => &mut speed.fast,
                TonemapQuality::Balanced => &mut speed.balanced,
                TonemapQuality::High => &mut speed.high,
            };
            *measured = fps;
        }
    }
    // Each quality does less than the one above it: one that read slower was
    // slowed by something else (`fast` read 51 frames a second where
    // `balanced` read 97, the first runs of a start on an Iris Xe). One that
    // ran but measured nothing (too fast to time) is as fast as the one
    // above; one whose runs failed, or that the time left no room for, stays
    // unmeasured and is never used.
    speed.balanced = clamp_to_dearer(speed.balanced, speed.high, balanced_ran);
    speed.fast = clamp_to_dearer(speed.fast, speed.balanced, fast_ran);
    (speed.fast > 0.0 || speed.balanced > 0.0 || speed.high > 0.0).then_some(speed)
}

/// A quality's speed, at least that of the dearer one above it where its
/// own runs finished (`ran`); unmeasured otherwise.
fn clamp_to_dearer(measured: f64, dearer: f64, ran: bool) -> f64 {
    if ran { measured.max(dearer) } else { measured }
}

/// The frames a second the 36 frames between a 6-frame run of `short`
/// seconds and a 42-frame one of `long` show; none where the long run was
/// no slower than the short one, which measured nothing.
fn frames_a_second(short: f64, long: f64) -> Option<f64> {
    (short.is_finite() && long.is_finite() && long > short + 0.05).then_some(36.0 / (long - short))
}

async fn test_filter(ffmpeg: &Path, pre: &[&str], vf: &str) -> bool {
    let mut args: Vec<&str> = vec!["-hide_banner", "-nostdin", "-loglevel", "error"];
    args.extend_from_slice(pre);
    args.extend([
        "-f",
        "lavfi",
        "-i",
        "color=gray:s=320x240:r=25:d=0.1",
        "-vf",
        vf,
        "-frames:v",
        "1",
        "-f",
        "null",
        "-",
    ]);
    matches!(run(ffmpeg, &args, Duration::from_secs(30)).await, Some(Output { success: true, .. }))
}

/// Determine whether `-segment_times` are relative to the first packet. A 6 s
/// source is cut from 2 s with a single split at 2.5: relative semantics end
/// the first segment around 5 s, absolute semantics around 3 s.
async fn test_segment_semantics(ffmpeg: &Path) -> bool {
    let dir = std::env::temp_dir().join(format!("pley-selftest-{}", uuid::Uuid::new_v4().simple()));
    if std::fs::create_dir_all(&dir).is_err() {
        return true;
    }
    let pattern = dir.join("%d.ts");
    let pattern = pattern.to_string_lossy();
    let args = [
        "-hide_banner",
        "-nostdin",
        "-loglevel",
        "error",
        "-ss",
        "2",
        "-f",
        "lavfi",
        "-i",
        "testsrc=size=64x64:rate=10:duration=6",
        "-output_ts_offset",
        "2",
        "-c:v",
        "mpeg2video",
        "-g",
        "1000",
        "-force_key_frames",
        "expr:gte(t,n_forced*1)",
        "-f",
        "segment",
        "-segment_format",
        "mpegts",
        "-segment_times",
        "2.5",
        "-segment_list",
        "pipe:1",
        "-segment_list_type",
        "csv",
        &pattern,
    ];
    let result = run(ffmpeg, &args, Duration::from_secs(30)).await;
    let _ = std::fs::remove_dir_all(&dir);
    let Some(out) = result.filter(|o| o.success) else {
        tracing::warn!("segment muxer self-test failed; assuming relative segment times");
        return true;
    };
    let first_end = out
        .text
        .lines()
        .find(|l| crate::job::parse_list_line(l) == Some(0))
        .and_then(|l| l.split(',').nth(2))
        .and_then(|v| v.trim().parse::<f64>().ok());
    match first_end {
        Some(end) => end > 4.0,
        None => true,
    }
}

/// The keyframes of an open-GOP film alone, 63 pictures apart, in H.264 and
/// HEVC: `ffmpeg -f lavfi -i testsrc2=duration=17:size=64x64:rate=30 -pix_fmt
/// yuv420p -crf 45`, with `-c:v libx264 -x264-params
/// keyint=63:min-keyint=63:scenecut=0:open-gop=1:bframes=3` or `-c:v libx265
/// -x265-params` and the same with `:log2-max-poc-lsb=6:info=0`, then
/// `-c copy -bsf:v "noise=drop=not(key)"`.
const OPEN_GOPS: [&[u8]; 2] =
    [include_bytes!("../assets/open_gop_h264.mkv"), include_bytes!("../assets/open_gop_hevc.mkv")];
/// How many keyframes each of [`OPEN_GOPS`] has.
const OPEN_GOP_KEYFRAMES: usize = 9;

/// Whether FFmpeg, told to decode only keyframes, shows each of an open GOP's,
/// in order. Its H.264 and HEVC decoders otherwise place each by the pictures
/// left out before it, and drop or swap some: only Pley's FFmpeg (patch 1012)
/// resets them at each.
pub(crate) async fn test_keyframes_alone(ffmpeg: &Path) -> bool {
    let mut args = vec!["-hide_banner", "-nostdin", "-loglevel", "error", "-skip_frame", "nokey"];
    args.extend(["-f", "matroska", "-i", "pipe:0", "-fps_mode", "passthrough", "-f", "framecrc", "-"]);
    let shown = OPEN_GOPS.map(|clip| run_fed(ffmpeg, &args, clip, Duration::from_secs(30)));
    futures::future::join_all(shown).await.into_iter().all(|output| {
        let Some(output) = output.filter(|o| o.success) else { return false };
        // A line a picture: its stream, dts, pts...
        let lines = output.text.lines().filter(|line| !line.starts_with('#'));
        let times: Vec<Option<i64>> = lines.map(|line| line.split(',').nth(2)?.trim().parse().ok()).collect();
        times.len() == OPEN_GOP_KEYFRAMES
            && times.iter().all(Option::is_some)
            && times.is_sorted_by(|earlier, later| earlier < later)
    })
}

/// The capabilities, whether `-segment_times` are relative, and whether
/// FFmpeg has `tonemap_opencl` at all ([`hint_at_mali`]).
async fn detect_capabilities(ffmpeg: &Path, ffprobe: &Path) -> (Capabilities, bool, bool) {
    let mut caps = Capabilities {
        ffmpeg_path: ffmpeg.display().to_string(),
        ffprobe_path: ffprobe.display().to_string(),
        ..Default::default()
    };
    let timeout = Duration::from_secs(30);
    let (version, probe, encoders, hwaccels, filters, muxers, bsfs, placebo_help, opencl_help, lut_help) = tokio::join!(
        run(ffmpeg, &["-hide_banner", "-version"], timeout),
        run(ffprobe, &["-hide_banner", "-version"], timeout),
        run(ffmpeg, &["-hide_banner", "-encoders"], timeout),
        run(ffmpeg, &["-hide_banner", "-hwaccels"], timeout),
        run(ffmpeg, &["-hide_banner", "-filters"], timeout),
        run(ffmpeg, &["-hide_banner", "-muxers"], timeout),
        run(ffmpeg, &["-hide_banner", "-bsfs"], timeout),
        run(ffmpeg, &["-hide_banner", "-h", "filter=libplacebo"], timeout),
        run(ffmpeg, &["-hide_banner", "-h", "filter=tonemap_opencl"], timeout),
        run(ffmpeg, &["-hide_banner", "-h", "filter=tonemap_lut"], timeout),
    );
    let Some(version) = version.filter(|o| o.success) else {
        return (caps, true, false);
    };
    caps.ffmpeg_available = true;
    caps.ffprobe_available = probe.is_some_and(|o| o.success);
    caps.ffmpeg_version = version
        .text
        .lines()
        .next()
        .and_then(|line| line.strip_prefix("ffmpeg version "))
        .and_then(|rest| rest.split_whitespace().next())
        .map(str::to_owned);

    let encoder_names = second_column(encoders.map(|o| o.text).unwrap_or_default());
    let filter_names = second_column(filters.map(|o| o.text).unwrap_or_default());
    caps.chromaprint = second_column(muxers.map(|o| o.text).unwrap_or_default()).contains("chromaprint");
    // `-bsfs` lists one name a line.
    let has_bsf = |name: &str| bsfs.as_ref().is_some_and(|o| o.text.lines().any(|l| l.trim() == name));
    caps.h264_metadata = has_bsf("h264_metadata");
    caps.hevc_metadata = has_bsf("hevc_metadata");
    caps.hwaccels = hwaccels
        .map(|o| o.text)
        .unwrap_or_default()
        .lines()
        .skip_while(|l| !l.starts_with("Hardware acceleration methods"))
        .skip(1)
        .map(str::trim)
        .filter(|l| !l.is_empty())
        .map(str::to_owned)
        .collect();
    caps.rockchip_chip_unknown =
        caps.hwaccels.iter().any(|h| h == "rkmpp") && devices::rockchip_chip_hidden().is_some();

    // Run the (slow) test encodes concurrently, a few at a time.
    let limiter = Arc::new(Semaphore::new(6));
    let candidates: Vec<_> =
        encoder_candidates().into_iter().filter(|(name, ..)| encoder_names.contains(*name)).collect();
    let encoder_tests = futures::future::join_all(candidates.iter().map(|(name, codec, accel)| {
        let limiter = limiter.clone();
        async move {
            let _permit = limiter.acquire().await.ok();
            let ok = test_encoder(ffmpeg, name, *accel, false, false).await;
            // Rockchip's encoders take 8 bits only: FFmpeg would convert a
            // test's 10-bit frames for them, and the test pass in 8 bits.
            let main10 = ok
                && *codec == VideoCodec::Hevc
                && *accel != HwAccel::Rkmpp
                && test_encoder(ffmpeg, name, *accel, true, false).await;
            // Low power where every mode jobs use passes in it, Main 10 included.
            let low_power = ok
                && *accel == HwAccel::Qsv
                && test_encoder(ffmpeg, name, *accel, false, true).await
                && (!main10 || test_encoder(ffmpeg, name, *accel, true, true).await);
            let info = EncoderInfo {
                name: (*name).to_owned(),
                codec: *codec,
                hardware: *accel != HwAccel::None,
                accel: *accel,
                main10,
                low_power,
                reorder_frames: None,
            };
            // The frames a hardware encoder holds back, which its driver
            // decides, with the options jobs give it (low power included);
            // the software encoders' are known.
            let reorder_frames = if ok && info.hardware {
                let options = crate::plan::encoder_options(&info, *codec, 1000, None, "veryfast", false);
                let frames = measure_reorder(ffmpeg, *accel, &options).await;
                if frames.is_none() {
                    tracing::debug!("{name}'s reorder delay couldn't be measured: counted as none");
                }
                frames
            } else {
                None
            };
            (EncoderInfo { reorder_frames, ..info }, ok)
        }
    }));

    let has = |f: &str| filter_names.contains(f);
    // Whether libplacebo works, and on a GPU.
    let libplacebo_test = async {
        if !has("libplacebo") {
            return (false, false);
        }
        let vf = libplacebo_test_graph();
        tokio::join!(
            test_filter(ffmpeg, &["-init_hw_device", "vulkan=vk", "-filter_hw_device", "vk"], &vf),
            vulkan_on_gpu(ffmpeg)
        )
    };
    let opencl_test = async {
        if !has("tonemap_opencl") {
            return false;
        }
        test_filter(ffmpeg, &["-init_hw_device", "opencl=ocl", "-filter_hw_device", "ocl"], &opencl_test_graph()).await
    };
    let zscale_test = async {
        if !(has("zscale") && has("tonemap")) {
            return false;
        }
        let vf = format!("{HDR_TAGS},{}", crate::plan::ZSCALE_TONEMAP);
        test_filter(ffmpeg, &[], &vf).await
    };
    let tonemapx_test = async { has("tonemapx") && test_tonemapx(ffmpeg).await };
    // The table tone maps on the CPU on a Mac only, where it is the faster
    // and its GPU reads the same table: on x86, tonemapx's AVX2 does a frame
    // in a quarter to three quarters of the table's CPU time.
    let tonemap_lut_test = async { cfg!(target_os = "macos") && has("tonemap_lut") && test_tonemap_lut(ffmpeg).await };
    // Whether -readrate works, and -readrate_catchup with it (FFmpeg 8).
    let readrate_test = async {
        let reads = |catchup: &'static [&'static str]| {
            let mut args = vec!["-hide_banner", "-nostdin", "-loglevel", "error", "-readrate", "50"];
            args.extend_from_slice(catchup);
            args.extend_from_slice(&[
                "-readrate_initial_burst",
                "1",
                "-f",
                "lavfi",
                "-i",
                "color=black:s=64x64:r=25:d=0.1",
                "-frames:v",
                "1",
                "-f",
                "null",
                "-",
            ]);
            async move { matches!(run(ffmpeg, &args, timeout).await, Some(Output { success: true, .. })) }
        };
        let readrate = reads(&[]).await;
        (readrate, readrate && reads(&["-readrate_catchup", "60"]).await)
    };
    let amf_upload_test = async {
        cfg!(windows) && encoder_names.contains("h264_amf") && hwaccel_listed(&caps, "d3d11va") && {
            test_amf_upload(ffmpeg).await
        }
    };

    let (
        encoder_results,
        (libplacebo, libplacebo_on_gpu),
        opencl,
        (zscale, tonemapx, tonemap_lut),
        (readrate, catchup),
        relative,
        amf_upload,
        keyframes_alone,
    ) = tokio::join!(
        encoder_tests,
        libplacebo_test,
        opencl_test,
        async { tokio::join!(zscale_test, tonemapx_test, tonemap_lut_test) },
        readrate_test,
        test_segment_semantics(ffmpeg),
        amf_upload_test,
        test_keyframes_alone(ffmpeg),
    );
    caps.keyframes_alone = keyframes_alone;

    // Hardware encoders first (in candidate order), then software.
    let working: Vec<EncoderInfo> = encoder_results.into_iter().filter(|(_, ok)| *ok).map(|(e, _)| e).collect();
    caps.encoders =
        working.iter().filter(|e| e.hardware).cloned().chain(working.iter().filter(|e| !e.hardware).cloned()).collect();
    caps.hdr_transcode = caps.encoders.iter().any(|e| e.main10);

    // Rockchip's encoders write no sample aspect ratio: FFmpeg's metadata
    // filters write it after them, where they rewrote their stream here.
    // Other computers keep what FFmpeg lists.
    let rkmpp = |name: &str| caps.encoders.iter().any(|e| e.name == name);
    let (try_h264, try_hevc) = (caps.h264_metadata && rkmpp("h264_rkmpp"), caps.hevc_metadata && rkmpp("hevc_rkmpp"));
    let (h264_writes, hevc_writes) = tokio::join!(
        async { !try_h264 || test_rkmpp_sample_aspect(ffmpeg, "h264_rkmpp", "h264_metadata").await },
        async { !try_hevc || test_rkmpp_sample_aspect(ffmpeg, "hevc_rkmpp", "hevc_metadata").await },
    );
    caps.h264_metadata &= h264_writes;
    caps.hevc_metadata &= hevc_writes;

    // libplacebo on a CPU's Vulkan (Mesa's llvmpipe) tone maps several
    // times slower than zscale: it comes last then, for Dolby Vision
    // profile 5 where nothing else reshapes it. The CPU's tone mapper is
    // tonemapx where it passed, else zimg's chain.
    let cpu = zscale || tonemapx;
    let mappers = if libplacebo_on_gpu {
        [(libplacebo, Tonemapper::Libplacebo), (opencl, Tonemapper::Opencl), (cpu, Tonemapper::Zscale)]
    } else {
        [(opencl, Tonemapper::Opencl), (cpu, Tonemapper::Zscale), (libplacebo, Tonemapper::Libplacebo)]
    };
    for (ok, mapper) in mappers {
        if ok {
            caps.tonemappers.push(mapper);
        }
    }
    caps.tonemapx = tonemapx;
    // Only beside tonemapx, which profile 5 and NVIDIA's GPU still need.
    caps.tonemap_lut = tonemapx && tonemap_lut;
    // Pley's FFmpeg from 9.1 (patch 1010): the table, the CPU's and the
    // Mac's GPU's, reads Dolby Vision's and HDR10+'s metadata.
    caps.tonemap_lut_metadata =
        caps.tonemap_lut && lut_help.as_ref().is_some_and(|o| lists_option(&o.text, "apply_dovi"));
    caps.dolby_vision = libplacebo || reshapes_on_the_cpu(&caps);
    caps.placebo_software = libplacebo && !libplacebo_on_gpu;
    // FFmpeg 7.1 (Debian 13's) has no `shader_cache`, and a graph naming
    // it fails: the tests above leave it out, so they can't tell.
    caps.placebo_shader_cache =
        libplacebo && placebo_help.as_ref().is_some_and(|o| lists_option(&o.text, "shader_cache"));
    // Pley's FFmpeg (patch 1002): a peak for HDR10 that says none.
    caps.placebo_fallback_peak =
        libplacebo && placebo_help.as_ref().is_some_and(|o| lists_option(&o.text, "fallback_peak"));
    // jellyfin-ffmpeg's tonemap_opencl (Pley's FFmpeg carries it) lists
    // BT.2390 among its curves; FFmpeg's own doesn't.
    caps.opencl_bt2390 = opencl_help.is_some_and(|o| lists_option(&o.text, "bt2390"));
    caps.subtitle_burn_image = has("overlay");
    caps.subtitle_burn_text = has("subtitles");
    caps.readrate = readrate;
    caps.readrate_catchup = catchup;
    caps.amf_upload = amf_upload && caps.encoders.iter().any(|e| e.name == "h264_amf");

    // The GPU tone mappers whose frames reach VAAPI's encoder (Linux).
    if caps.encoders.iter().any(|e| e.name == "h264_vaapi") {
        let (placebo, ocl) = tokio::join!(
            async { libplacebo && test_vaapi_chain(ffmpeg, "vulkan=vk", "vk", &libplacebo_test_graph()).await },
            async { opencl && test_vaapi_chain(ffmpeg, "opencl=ocl", "ocl", &opencl_test_graph()).await },
        );
        caps.vaapi_tonemappers = caps
            .tonemappers
            .iter()
            .copied()
            .filter(|m| match m {
                Tonemapper::Libplacebo => placebo,
                Tonemapper::Opencl => ocl,
                Tonemapper::Zscale => true,
                Tonemapper::QuickSync | Tonemapper::Cuda | Tonemapper::Videotoolbox => false,
            })
            .collect();
    }

    let gpu = detect_gpu_pipelines(ffmpeg, &encoder_names, &filter_names, &caps, libplacebo && libplacebo_on_gpu).await;
    caps.vulkan_decode = gpu.vulkan_decode;
    caps.vaapi_vulkan_decode = gpu.vaapi_vulkan_decode;
    caps.vulkan_encode = gpu.vulkan_encode;
    caps.gpu_pipelines = gpu.pipelines;
    caps.qsv_tonemap = gpu.qsv_tonemap;
    caps.qsv_overlay = gpu.qsv_overlay;
    caps.cuda_tonemap = gpu.cuda_tonemap;
    caps.cuda_overlay = gpu.cuda_overlay;
    caps.cuda_subtitles = gpu.cuda_subtitles;
    caps.vt_tonemap = gpu.vt_tonemap;
    caps.vt_overlay = gpu.vt_overlay;
    caps.vt_subtitles = gpu.vt_subtitles;
    caps.qsv_opencl_dovi = gpu.qsv_opencl_dovi;
    caps.qsv_opencl_hdr10 = gpu.qsv_opencl_hdr10;
    caps.rkmpp_opencl = gpu.rkmpp_opencl;
    caps.rkmpp_dovi = gpu.rkmpp_dovi;
    caps.rkmpp_opencl_dovi = gpu.rkmpp_opencl_dovi;
    caps.rga_turns = gpu.rga_turns;
    if libplacebo && libplacebo_on_gpu {
        caps.tonemap_speed = measure_tonemap_speed(ffmpeg).await;
    }
    (caps, relative, filter_names.contains("tonemap_opencl"))
}

fn hwaccel_listed(caps: &Capabilities, name: &str) -> bool {
    caps.hwaccels.iter().any(|h| h == name)
}

#[derive(Default)]
struct GpuDetection {
    vulkan_decode: Vec<String>,
    vaapi_vulkan_decode: Vec<String>,
    vulkan_encode: bool,
    pipelines: Vec<GpuPipeline>,
    qsv_tonemap: bool,
    qsv_overlay: bool,
    qsv_opencl_dovi: bool,
    qsv_opencl_hdr10: bool,
    rkmpp_opencl: bool,
    cuda_tonemap: bool,
    cuda_overlay: bool,
    cuda_subtitles: bool,
    vt_tonemap: bool,
    vt_overlay: bool,
    vt_subtitles: bool,
    rkmpp_dovi: bool,
    rkmpp_opencl_dovi: bool,
    rga_turns: bool,
}

/// The test clips' size on a Rockchip board, and the size its tests scale
/// them to: 720p made 360p, as jobs ask of MPP's decoder, RGA and MPP's
/// encoder, rather than the others' 320x240 made 160x120, which none does.
const RK_CLIP_SIZE: &str = "1280x720";
const RK_TEST_SIZE: (i64, i64) = (640, 360);

/// x265's options for the 10-bit test clip: a 1000-nit P3 mastering display
/// and the content's light levels, HDR10's static metadata.
const HDR10_TEST_PARAMS: &str = "log-level=error:max-cll=1000,400:\
    master-display=G(13250,34500)B(7500,3000)R(34000,16000)WP(15635,16450)L(10000000,1)";

/// Encoder arguments for the tiny clips used to probe hardware decoding,
/// keyed like [`pley_transcoder_api::decode_key`].
fn test_clip_specs(encoders: &HashSet<String>) -> Vec<(&'static str, Vec<&'static str>)> {
    let mut specs = Vec::new();
    if encoders.contains("libx264") {
        specs.push(("h264", vec!["-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p"]));
    }
    if encoders.contains("libx265") {
        let x265 = ["-c:v", "libx265", "-preset", "ultrafast", "-x265-params", "log-level=error"];
        specs.push(("hevc", [x265.as_slice(), &["-pix_fmt", "yuv420p"]].concat()));
        // With HDR10's static metadata, as HDR10 video carries it: Quick
        // Sync's scaler tone maps only frames that have it, and passes the
        // others through, which would test nothing.
        let hdr10 = ["-c:v", "libx265", "-preset", "ultrafast", "-x265-params", HDR10_TEST_PARAMS];
        specs.push(("hevc10", [hdr10.as_slice(), &["-pix_fmt", "yuv420p10le"]].concat()));
        // What cameras record: some GPUs decode it (Intel's), others don't.
        specs.push(("hevc10-yuv422p10le", [x265.as_slice(), &["-pix_fmt", "yuv422p10le"]].concat()));
    }
    if encoders.contains("libsvtav1") {
        specs.push(("av1", vec!["-c:v", "libsvtav1", "-preset", "12", "-pix_fmt", "yuv420p10le"]));
    } else if encoders.contains("libaom-av1") {
        specs.push(("av1", vec!["-c:v", "libaom-av1", "-cpu-used", "8", "-pix_fmt", "yuv420p"]));
    }
    if encoders.contains("libvpx-vp9") {
        specs.push((
            "vp9",
            vec!["-c:v", "libvpx-vp9", "-deadline", "realtime", "-cpu-used", "8", "-pix_fmt", "yuv420p"],
        ));
    }
    specs.push(("mpeg2video", vec!["-c:v", "mpeg2video", "-pix_fmt", "yuv420p"]));
    specs
}

/// Self-test zero-copy GPU pipelines per input codec. A pipeline only counts
/// for a codec if decoding, filtering and encoding all stay on the GPU; when
/// the decoder cannot handle a codec, ffmpeg falls back to system-memory
/// frames and the GPU-only filter fails, so the test is conservative.
/// libplacebo takes frames from memory too: Vulkan decoding counts only when
/// FFmpeg says the frames reached it in Vulkan's.
async fn detect_gpu_pipelines(
    ffmpeg: &Path,
    encoders: &HashSet<String>,
    filters: &HashSet<String>,
    caps: &Capabilities,
    libplacebo: bool,
) -> GpuDetection {
    let working = |name: &str| caps.encoders.iter().any(|e| e.name == name);
    let hwaccel = |name: &str| caps.hwaccels.iter().any(|h| h == name);
    // Quick Sync's frames on the GPU: on Linux on Intel's render node, its
    // device made from VAAPI's, as jobs make it.
    let qsv_gpu = crate::plan::qsv_gpu_devices(&crate::plan::QSV_DECODE, devices::qsv_device());
    let qsv_gpu: Vec<&str> = qsv_gpu.iter().map(String::as_str).collect();
    let qsv_overlay_devices = crate::plan::qsv_gpu_devices(&crate::plan::QSV_D3D11_DEVICES, devices::qsv_device());
    let qsv_overlay_devices: Vec<&str> = qsv_overlay_devices.iter().map(String::as_str).collect();
    let mut candidates: Vec<(HwAccel, Vec<&str>, &str, Vec<&str>)> = Vec::new();
    if working("h264_nvenc") && hwaccel("cuda") && filters.contains("scale_cuda") {
        candidates.push((
            HwAccel::Nvenc,
            vec!["-hwaccel", "cuda", "-hwaccel_output_format", "cuda", "-extra_hw_frames", "4"],
            "scale_cuda=160:120:format=nv12",
            vec!["-c:v", "h264_nvenc"],
        ));
    }
    if cfg!(target_os = "linux") && working("h264_vaapi") && hwaccel("vaapi") && filters.contains("scale_vaapi") {
        candidates.push((
            HwAccel::Vaapi,
            vec!["-hwaccel", "vaapi", "-hwaccel_device", devices::vaapi_device(), "-hwaccel_output_format", "vaapi"],
            "scale_vaapi=w=160:h=120:format=nv12",
            vec!["-c:v", "h264_vaapi"],
        ));
    }
    if working("h264_qsv") && hwaccel("qsv") && filters.contains("vpp_qsv") {
        candidates.push((HwAccel::Qsv, qsv_gpu.clone(), "vpp_qsv=w=160:h=120:format=nv12", vec!["-c:v", "h264_qsv"]));
    }
    // Rockchip: MPP's decoder into RGA's scaler into MPP's encoder, at a
    // size its jobs have (RK_TEST_SIZE).
    let rkmpp_nv12 = crate::plan::rkmpp_scale(RK_TEST_SIZE.0, RK_TEST_SIZE.1, "nv12");
    let rkmpp =
        cfg!(target_os = "linux") && working("h264_rkmpp") && hwaccel("rkmpp") && filters.contains("scale_rkrga");
    if rkmpp {
        candidates.push((
            HwAccel::Rkmpp,
            crate::plan::RKMPP_DECODE.to_vec(),
            rkmpp_nv12.as_str(),
            vec!["-c:v", "h264_rkmpp"],
        ));
    }
    if cfg!(target_os = "macos")
        && working("h264_videotoolbox")
        && hwaccel("videotoolbox")
        && filters.contains("scale_vt")
    {
        candidates.push((
            HwAccel::Videotoolbox,
            vec!["-hwaccel", "videotoolbox", "-hwaccel_output_format", "videotoolbox_vld"],
            "scale_vt=w=160:h=120",
            vec!["-c:v", "h264_videotoolbox"],
        ));
    }
    // AMD on Windows: Direct3D 11 frames from the decoder to AMF. Upstream
    // FFmpeg 9.0's scale_d3d11 makes no textures AMF takes on Vega; patched
    // builds' does, for 8-bit video.
    const D3D11: [&str; 12] = [
        "-init_hw_device",
        crate::plan::AMF_D3D11_DEVICE,
        "-filter_hw_device",
        "dx",
        "-hwaccel",
        "d3d11va",
        "-hwaccel_device",
        "dx",
        "-hwaccel_output_format",
        "d3d11",
        "-extra_hw_frames",
        "8",
    ];
    let amf = cfg!(windows) && working("h264_amf") && hwaccel("d3d11va") && filters.contains("scale_d3d11");
    if amf {
        candidates.push((
            HwAccel::Amf,
            D3D11.to_vec(),
            "scale_d3d11=width=160:height=120:format=nv12",
            vec!["-c:v", "h264_amf"],
        ));
    }
    let vulkan = libplacebo && hwaccel("vulkan");
    if candidates.is_empty() && !vulkan {
        return GpuDetection::default();
    }

    let dir = std::env::temp_dir().join(format!("pley-gpu-selftest-{}", uuid::Uuid::new_v4().simple()));
    if let Err(err) = std::fs::create_dir_all(&dir) {
        tracing::warn!("no GPU pipeline tested: {} can't be made ({err})", dir.display());
        return GpuDetection::default();
    }
    // The test clips: on a Rockchip board at a size like a job's, as MPP
    // and RGA see few videos as small as the others' clips.
    let clip_size = if rkmpp { RK_CLIP_SIZE } else { "320x240" };
    const AT_ONCE: u32 = 6;
    let limiter = Arc::new(Semaphore::new(AT_ONCE as usize));
    let passed = |output: &Option<Output>| matches!(output, Some(Output { success: true, .. }));
    let source = format!("testsrc2=size={clip_size}:rate=25:duration=0.4");
    let clips: Vec<(&str, PathBuf)> =
        futures::future::join_all(test_clip_specs(encoders).into_iter().map(|(key, args)| {
            let dir = dir.clone();
            let limiter = limiter.clone();
            let source = &source;
            async move {
                let _permit = limiter.acquire().await.ok();
                let out = dir.join(format!("{key}.mkv"));
                let out_arg = out.to_string_lossy().into_owned();
                let mut cmd =
                    vec!["-hide_banner", "-nostdin", "-loglevel", "error", "-y", "-f", "lavfi", "-i", &source];
                cmd.extend(args);
                cmd.push(&out_arg);
                let output = run(ffmpeg, &cmd, Duration::from_secs(60)).await;
                if !passed(&output) {
                    // Its codec then goes untested, which would leave a GPU
                    // that decodes it unused without a word.
                    tracing::info!(
                        "no {key} test clip, so no GPU is tested decoding it: {}",
                        ffmpeg_said(output.as_ref())
                    );
                }
                passed(&output).then_some((key, out))
            }
        }))
        .await
        .into_iter()
        .flatten()
        .collect();

    let run_logged = |args: Vec<String>| {
        let limiter = limiter.clone();
        async move {
            let _permit = limiter.acquire().await.ok();
            let refs: Vec<&str> = args.iter().map(String::as_str).collect();
            run(ffmpeg, &refs, Duration::from_secs(30)).await
        }
    };
    let run_test = |args: Vec<String>| {
        let output = run_logged(args);
        async move { passed(&output.await) }
    };
    // A Rockchip test that fails is tried once more alone, nothing else
    // running, and what FFmpeg said is logged where it fails again: what
    // these pass decides whether jobs decode a codec on the chip or on the
    // CPU, which can't keep up with 4K HDR, and nothing else would say why.
    // Not one that didn't finish: tried alone, each that hangs would hold
    // the start up for its whole timeout. Nor where Pley may not open MPP's
    // or RGA's device, which the start-up log names: every test fails again.
    let rockchip_closed = !devices::rockchip_devices_closed().is_empty();
    // One that runs through passes where `check` finds what it looks for
    // in FFmpeg's log.
    let run_rockchip_check = |args: Vec<String>, what: String, check: fn(&str) -> bool| {
        let first = run_logged(args.clone());
        let limiter = limiter.clone();
        let ok = move |output: &Option<Output>| output.as_ref().is_some_and(|o| o.success && check(&o.text));
        let said = |output: Option<&Output>| match output {
            Some(o) if o.success => "FFmpeg's log didn't show what the test looks for".to_owned(),
            other => ffmpeg_said(other),
        };
        async move {
            let first = first.await;
            if ok(&first) {
                return true;
            }
            if first.is_none() || rockchip_closed {
                tracing::info!("Rockchip's test of {what} failed: {}", said(first.as_ref()));
                return false;
            }
            let again = {
                let _alone = limiter.acquire_many(AT_ONCE).await.ok();
                let refs: Vec<&str> = args.iter().map(String::as_str).collect();
                run(ffmpeg, &refs, Duration::from_secs(30)).await
            };
            if ok(&again) {
                tracing::info!("Rockchip's test of {what} passed when tried again alone");
                return true;
            }
            tracing::info!("Rockchip's test of {what} failed: {}", said(again.as_ref()));
            false
        }
    };
    let run_rockchip_test = |args: Vec<String>, what: String| run_rockchip_check(args, what, |_| true);
    let base = |loglevel: &str, pre: &[&str], clip: &Path| -> Vec<String> {
        let mut v: Vec<String> =
            ["-hide_banner", "-nostdin", "-loglevel", loglevel].iter().map(|s| s.to_string()).collect();
        v.extend(pre.iter().map(|s| s.to_string()));
        v.push("-i".into());
        v.push(clip.to_string_lossy().into_owned());
        v
    };

    // Vulkan decode → libplacebo (HDR/Dolby Vision tone mapping path).
    const VK: [&str; 10] = [
        "-init_hw_device",
        "vulkan=vk",
        "-filter_hw_device",
        "vk",
        "-hwaccel",
        "vulkan",
        "-hwaccel_device",
        "vk",
        "-hwaccel_output_format",
        "vulkan",
    ];
    let vulkan_tests = futures::future::join_all(clips.iter().filter(|_| vulkan).map(|(key, clip)| {
        let mut args = base("verbose", &VK, clip);
        args.extend(
            ["-vf", "libplacebo=w=160:h=120:format=nv12,hwdownload,format=nv12", "-f", "null", "-"].map(String::from),
        );
        let test = run_logged(args);
        async move {
            let ok = test.await.is_some_and(|o| o.success && frames_arrive_in(&o.text, "vulkan"));
            (key.to_string(), ok)
        }
    }));
    // The same before a VAAPI encoder: Vulkan's device made from VAAPI's,
    // the frames uploaded back to VAAPI's.
    let mut vk_va: Vec<String> = crate::plan::vaapi_filter_devices("vulkan=vk", devices::vaapi_device()).to_vec();
    vk_va.extend(VK[2..].iter().map(|s| s.to_string()));
    let vk_va: Vec<&str> = vk_va.iter().map(String::as_str).collect();
    let vaapi_vulkan = vulkan && working("h264_vaapi");
    let vaapi_vulkan_tests = futures::future::join_all(clips.iter().filter(|_| vaapi_vulkan).map(|(key, clip)| {
        let mut args = base("verbose", &vk_va, clip);
        let vf = format!("libplacebo=w=160:h=120:format=nv12,hwdownload,format=nv12,{}", crate::plan::VAAPI_UPLOAD);
        args.extend(["-vf".to_string(), vf]);
        args.extend(["-c:v", "h264_vaapi", "-f", "null", "-"].map(String::from));
        let test = run_logged(args);
        async move {
            let ok = test.await.is_some_and(|o| o.success && frames_arrive_in(&o.text, "vulkan"));
            (key.to_string(), ok)
        }
    }));
    let vulkan_encode_test = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "hevc10").or(clips.first()) else { return false };
        if !(vulkan && encoders.contains("h264_vulkan")) {
            return false;
        }
        let mut args = base("error", &VK, clip);
        args.extend(
            [
                "-vf",
                "libplacebo=w=160:h=120:format=nv12",
                "-c:v",
                "h264_vulkan",
                "-rc_mode",
                "vbr",
                "-b:v",
                "1M",
                "-force_key_frames",
                "expr:gte(t,n_forced*0.2)",
                "-f",
                "null",
                "-",
            ]
            .map(String::from),
        );
        run_test(args).await
    };
    let pipeline_tests = futures::future::join_all(candidates.iter().map(|(accel, pre, vf, enc)| {
        let tests = futures::future::join_all(clips.iter().map(|(key, clip)| {
            let mut args = base("error", pre, clip);
            args.extend(["-vf".to_string(), vf.to_string()]);
            args.extend(enc.iter().map(|s| s.to_string()));
            args.extend(["-f", "null", "-"].map(String::from));
            let test = match accel {
                HwAccel::Rkmpp => Either::Left(run_rockchip_test(args, format!("{key} into its encoder"))),
                _ => Either::Right(run_test(args)),
            };
            async move { (key.to_string(), test.await) }
        }));
        async move { (*accel, tests.await) }
    }));
    // HDR kept on Quick Sync: the 10-bit sources' frames stay in 10 bits
    // from its decoder through its scaler into its HEVC Main 10 encoder.
    let qsv_main10 = candidates.iter().any(|(accel, ..)| *accel == HwAccel::Qsv)
        && caps.encoders.iter().any(|e| e.name == "hevc_qsv" && e.main10);
    let main10_tests = futures::future::join_all(
        clips.iter().filter(|(key, _)| qsv_main10 && MAIN10_KEYS.contains(key)).map(|(key, clip)| {
            let mut args = base("error", &qsv_gpu, clip);
            args.extend(
                [
                    "-vf",
                    "vpp_qsv=w=160:h=120:format=p010le",
                    "-c:v",
                    "hevc_qsv",
                    "-profile:v",
                    "main10",
                    "-f",
                    "null",
                    "-",
                ]
                .map(String::from),
            );
            let test = run_test(args);
            async move { (key.to_string(), test.await) }
        }),
    );
    // Rockchip's frames brought to memory by RGA, as jobs bring them for
    // the CPU's filters and encoders: in 8 bits, and in 10 (P010, RGA3's
    // alone) for the tone mapper, from every clip, as HDR comes in 8 bits
    // too.
    let rkmpp_memory_tests = futures::future::join_all(clips.iter().filter(|_| rkmpp).map(|(key, clip)| {
        let download = |format: &str| {
            let mut args = base("error", &crate::plan::RKMPP_DECODE, clip);
            let (w, h) = RK_TEST_SIZE;
            let vf = format!("{},hwdownload,format={format}", crate::plan::rkmpp_scale(w, h, format));
            args.extend(["-vf".to_string(), vf, "-f".into(), "null".into(), "-".into()]);
            args
        };
        let nv12 = run_rockchip_test(download("nv12"), format!("{key} to memory in nv12"));
        // An 8-bit clip's P010, for the little HDR stored in 8 bits, is
        // tried once and not logged: RGA2 refuses every clip's.
        let p010 = if MAIN10_KEYS.contains(key) {
            Either::Left(run_rockchip_test(download("p010le"), format!("{key} to memory in p010le")))
        } else {
            Either::Right(run_test(download("p010le")))
        };
        async move {
            let nv12 = nv12.await;
            (key.to_string(), nv12, nv12 && p010.await)
        }
    }));
    // A picture shown turned, turned by RGA as it scales (`vpp_rkrga`'s
    // `transpose`), the stream's display matrix set aside as jobs set it
    // aside, so that FFmpeg doesn't turn the frames again: from H.264 in 8
    // bits, and from 10-bit HEVC in P010 for the tone mapper, into memory.
    let rga_turns_tests = futures::future::join_all(
        [("h264", "nv12"), ("hevc10", "p010le")]
            .into_iter()
            .filter(|_| rkmpp && filters.contains("vpp_rkrga"))
            .filter_map(|(key, format)| clips.iter().find(|(k, _)| *k == key).map(|(_, clip)| (key, format, clip)))
            .map(|(key, format, clip)| {
                let unturned = crate::plan::unturned(0);
                let pre: Vec<&str> =
                    crate::plan::RKMPP_DECODE.iter().copied().chain(unturned.iter().map(String::as_str)).collect();
                let mut args = base("error", &pre, clip);
                // A landscape clip shown as portrait.
                let (w, h) = RK_TEST_SIZE;
                let vf = format!("{},hwdownload,format={format}", crate::plan::rga_turn(h, w, format, "clock"));
                args.extend(["-vf".to_string(), vf, "-f".into(), "null".into(), "-".into()]);
                let test = run_rockchip_test(args, format!("{key} turned to memory in {format}"));
                async move { (key, test.await) }
            }),
    );
    // Quick Sync into its H.264 encoder: what the next three tests need.
    let qsv_h264 = candidates.iter().any(|(accel, ..)| *accel == HwAccel::Qsv) && working("h264_qsv");
    // HDR10 tone mapped by Quick Sync's scaler (VAAPI's on Linux), from its
    // decoder into its H.264 encoder (see `Tonemapper::QuickSync`).
    let qsv_tonemap_test = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "hevc10") else { return false };
        if !qsv_h264 {
            return false;
        }
        let mut args = base("error", &qsv_gpu, clip);
        let vf = format!("{HDR_TAGS},{}", crate::plan::qsv_tonemap(160, 120));
        args.extend(["-vf".to_string(), vf]);
        args.extend(["-c:v", "h264_qsv", "-f", "null", "-"].map(String::from));
        run_test(args).await
    };
    // Picture subtitles laid on by Quick Sync: a translucent picture
    // uploaded to its device, made from Direct3D 11's (VAAPI's on Linux).
    let qsv_overlay_test = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "h264") else { return false };
        if !qsv_h264 {
            return false;
        }
        let mut args = base("error", &qsv_overlay_devices, clip);
        args.extend(
            [
                "-f",
                "lavfi",
                "-i",
                "color=c=white@0.5:s=160x40:r=25:d=0.4",
                "-filter_complex",
                "[1:0]format=bgra,hwupload=extra_hw_frames=16[subs];[0:0][subs]overlay_qsv=y=main_h-overlay_h[v]",
                "-map",
                "[v]",
                "-c:v",
                "h264_qsv",
                "-f",
                "null",
                "-",
            ]
            .map(String::from),
        );
        run_test(args).await
    };
    // Dolby Vision tone mapped by OpenCL between FFmpeg's decoder on
    // Direct3D 11 and Quick Sync's encoder, the frames mapped all the way
    // (Windows; see `plan::qsv_opencl_tonemap`). Its clip carries a profile
    // 5 RPU on every frame, and its frames come untagged, as profile 5's
    // do: OpenCL's tone mapper refuses such frames without the metadata, so
    // the test passes only where it arrives. FFmpeg's own builds aren't
    // tried: their tone mapper has no BT.2390 and reads no Dolby Vision, and
    // they map no 10-bit Quick Sync frames to OpenCL. HDR10 on the same
    // route with its own curve, on ICtCp's intensity (a kernel of its own),
    // is tried apart on the plain clip tagged HDR10, as jobs pass it, so
    // that one failing leaves the other.
    let qsv_opencl_tests = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "hevc10") else { return (false, false) };
        if !(cfg!(windows) && qsv_h264 && caps.opencl_bt2390 && hwaccel("d3d11va")) {
            return (false, false);
        }
        let route = |input: &Path, tags: &str, curve: &str| {
            let mut args = base("error", &crate::plan::QSV_OPENCL_DEVICES, input);
            let vf = format!("{tags},{}", crate::plan::qsv_opencl_tonemap(160, 120, curve, true));
            args.extend(["-vf".to_string(), vf]);
            args.extend(["-c:v", "h264_qsv", "-f", "null", "-"].map(String::from));
            args
        };
        let hdr10_curve = format!("{}:apply_dovi=0", crate::plan::OPENCL_BT2390_HDR10);
        let dovi = async {
            match dolby_vision_clip(ffmpeg, clip, &dir).await {
                Some(dovi) => run_test(route(&dovi, UNTAGGED, crate::plan::OPENCL_BT2390)).await,
                None => false,
            }
        };
        tokio::join!(dovi, run_test(route(clip, HDR_TAGS, &hdr10_curve)))
    };
    // HDR10 tone mapped by OpenCL on a Rockchip board's Mali GPU, from
    // Rockchip's decoder through RGA into its encoder, the frames mapped
    // rather than copied, on the route and with the rate control jobs use
    // (see `plan::rkmpp_opencl_tonemap`). Its process is stopped at the
    // timeout: a GPU whose firmware doesn't match its driver can hang. Only
    // where OpenCL tone maps from memory too, which takes over where this
    // fails, and with BT.2390's curve (Pley's FFmpeg, jellyfin-ffmpeg),
    // whose builds have Arm's import of DMA buffers and the mapping back.
    let rkmpp_opencl_test = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "hevc10") else { return false };
        let opencl = caps.tonemappers.contains(&Tonemapper::Opencl) && caps.opencl_bt2390;
        if !(rkmpp && opencl && filters.contains("hwmap")) {
            return false;
        }
        let mut args = base("error", &crate::plan::RKMPP_DECODE, clip);
        let (w, h) = RK_TEST_SIZE;
        let vf = format!("{HDR_TAGS},{}", crate::plan::rkmpp_opencl_tonemap(w, h, crate::plan::OPENCL_BT2390));
        args.extend(["-vf".to_string(), vf, "-c:v".into(), "h264_rkmpp".into()]);
        args.extend(crate::plan::RKMPP_VBR.map(String::from));
        args.extend(["-b:v", "1000k", "-maxrate", "1000k"].map(String::from));
        args.extend(crate::plan::RKMPP_IN_ORDER.map(String::from));
        args.extend(["-f", "null", "-"].map(String::from));
        run_rockchip_test(args, "hevc10 tone mapped on the Mali GPU".into()).await
    }
    .shared();
    let mali_route = rkmpp_opencl_test.clone();
    // Dolby Vision from Rockchip's decoder, which reads its metadata from
    // HEVC's RPUs: first that RGA brings every frame to memory with it
    // (`showinfo` names it), for the tone mappers that read it from
    // there; then OpenCL tone mapping it on the Mali GPU's route, from
    // frames as untagged as profile 5's, which it refuses without the
    // metadata. Each only where the route before it passed.
    let rkmpp_dovi_tests = async {
        let Some((_, clip)) = clips.iter().find(|(k, _)| *k == "hevc10") else { return (false, false) };
        if !(rkmpp && filters.contains("showinfo")) {
            return (false, false);
        }
        let Some(clip) = rockchip_dolby_vision_clip(ffmpeg, clip, &dir).await else {
            tracing::info!("Rockchip's Dolby Vision tests didn't run: their clip couldn't be made (libx265)");
            return (false, false);
        };
        let (w, h) = RK_TEST_SIZE;
        let mut args = base("info", &crate::plan::RKMPP_DECODE, &clip);
        let vf = format!("{},hwdownload,format=p010le,showinfo", crate::plan::rkmpp_scale(w, h, "p010le"));
        args.extend(["-vf".to_string(), vf, "-f".into(), "null".into(), "-".into()]);
        let what = "Dolby Vision's metadata to memory".to_owned();
        if !run_rockchip_check(args, what, dovi_on_every_frame).await {
            return (false, false);
        }
        if !mali_route.clone().await {
            return (true, false);
        }
        let mut args = base("error", &crate::plan::RKMPP_DECODE, &clip);
        let vf = format!("{UNTAGGED},{}", crate::plan::rkmpp_opencl_tonemap(w, h, crate::plan::OPENCL_BT2390));
        args.extend(["-vf".to_string(), vf, "-c:v".into(), "h264_rkmpp".into()]);
        args.extend(crate::plan::RKMPP_VBR.map(String::from));
        args.extend(["-b:v", "1000k", "-maxrate", "1000k"].map(String::from));
        args.extend(crate::plan::RKMPP_IN_ORDER.map(String::from));
        args.extend(["-f", "null", "-"].map(String::from));
        (true, run_rockchip_test(args, "Dolby Vision tone mapped on the Mali GPU".into()).await)
    };
    // NVIDIA's GPU and the Mac's on their own, from their decoders into
    // their H.264 encoders as jobs go (see `Plan::filter_graph`): HDR10 tone
    // mapped, a translucent picture laid on, and text drawn.
    let has_pipeline = |accel: HwAccel| candidates.iter().any(|(a, ..)| *a == accel);
    let nvenc = has_pipeline(HwAccel::Nvenc) && working("h264_nvenc");
    let vt = has_pipeline(HwAccel::Videotoolbox) && working("h264_videotoolbox");
    let subtitles_file = dir.join("test.ass");
    let subtitles_ok = std::fs::write(&subtitles_file, TEST_SUBTITLES).is_ok();
    let subtitles_path = crate::plan::filter_path(&subtitles_file);
    // Each where FFmpeg has its filters (`with`).
    let own_gpu_test =
        |accel: HwAccel, with: &[&str], clip_key: &str, pre: &[&str], extra_input: Option<&str>, graph: String| {
            let clip = clips.iter().find(|(k, _)| *k == clip_key).map(|(_, c)| c.clone());
            let enabled = with.iter().all(|f| filters.contains(*f))
                && match accel {
                    HwAccel::Nvenc => nvenc,
                    _ => vt,
                };
            let encoder = if accel == HwAccel::Nvenc { "h264_nvenc" } else { "h264_videotoolbox" };
            let args = clip.filter(|_| enabled).map(|clip| {
                let mut args = base("error", pre, &clip);
                if let Some(input) = extra_input {
                    args.extend(["-f", "lavfi", "-i", input].map(String::from));
                }
                args.extend(["-filter_complex".to_string(), graph, "-map".into(), "[vout]".into()]);
                args.extend(["-c:v", encoder, "-f", "null", "-"].map(String::from));
                args
            });
            async move {
                match args {
                    Some(args) => run_test(args).await,
                    None => false,
                }
            }
        };
    const CUDA_DECODE: [&str; 6] = ["-hwaccel", "cuda", "-hwaccel_output_format", "cuda", "-extra_hw_frames", "4"];
    const VT_DECODE: [&str; 4] = ["-hwaccel", "videotoolbox", "-hwaccel_output_format", "videotoolbox_vld"];
    let vt_upload: Vec<&str> =
        ["-init_hw_device", "videotoolbox=vt", "-filter_hw_device", "vt"].into_iter().chain(VT_DECODE).collect();
    // Translucent, as subtitles' outlines are.
    const PICTURE: &str = "color=c=white@0.5:s=160x40:r=25:d=0.4,format=rgba";
    let curve = "tonemap=bt2390:tonemap_mode=max:desat=0";
    let cuda_tonemap_test = own_gpu_test(
        HwAccel::Nvenc,
        &["tonemap_cuda"],
        "hevc10",
        &CUDA_DECODE,
        None,
        format!("[0:0]{HDR_TAGS},{}[vout]", crate::plan::cuda_tonemap(160, 120, curve)),
    );
    let cuda_overlay_test = own_gpu_test(
        HwAccel::Nvenc,
        &["overlay_cuda"],
        "h264",
        &crate::plan::CUDA_UPLOAD_DECODE,
        Some(PICTURE),
        "[1:0]format=yuva420p,hwupload=extra_hw_frames=16[subs];[0:0]scale_cuda=w=160:h=120:format=nv12[base];\
         [base][subs]overlay_cuda=x=0:y=main_h-overlay_h:eof_action=pass:repeatlast=0[vout]"
            .to_owned(),
    );
    let cuda_subtitles_test = own_gpu_test(
        HwAccel::Nvenc,
        if subtitles_ok { &["subtitles_cuda"] } else { &["no subtitles file"] },
        "h264",
        &CUDA_DECODE,
        None,
        format!("[0:0]scale_cuda=w=160:h=120:format=nv12,subtitles_cuda=filename={subtitles_path}[vout]"),
    );
    let vt_tonemap_test = own_gpu_test(
        HwAccel::Videotoolbox,
        &["tonemap_videotoolbox"],
        "hevc10",
        &VT_DECODE,
        None,
        format!("[0:0]{HDR_TAGS},{}[vout]", crate::plan::vt_tonemap(160, 120, crate::plan::VT_LUT)),
    );
    let vt_overlay_test = own_gpu_test(
        HwAccel::Videotoolbox,
        &["overlay_videotoolbox"],
        "h264",
        &vt_upload,
        Some(PICTURE),
        "[1:0]format=bgra,pad=160:120:0:'oh-ih':color=black@0,hwupload[subs];\
         [0:0]scale_vt=w=160:h=120:format=nv12[base];[base][subs]overlay_videotoolbox=eof_action=pass:repeatlast=0[vout]"
            .to_owned(),
    );
    let vt_subtitles_test = own_gpu_test(
        HwAccel::Videotoolbox,
        if subtitles_ok { &["subtitles_videotoolbox"] } else { &["no subtitles file"] },
        "h264",
        &VT_DECODE,
        None,
        format!("[0:0]scale_vt=w=160:h=120:format=nv12,subtitles_videotoolbox=filename={subtitles_path}[vout]"),
    );
    let (cuda_tonemap, cuda_overlay, cuda_subtitles, vt_tonemap, vt_overlay, vt_subtitles) = tokio::join!(
        cuda_tonemap_test,
        cuda_overlay_test,
        cuda_subtitles_test,
        vt_tonemap_test,
        vt_overlay_test,
        vt_subtitles_test,
    );
    let (
        vulkan_results,
        vaapi_vulkan_results,
        vulkan_encode,
        pipeline_results,
        main10_results,
        rkmpp_memory_results,
        rga_turns_results,
        qsv_tonemap,
        qsv_overlay,
        (qsv_opencl_dovi, qsv_opencl_hdr10),
        rkmpp_opencl,
        (rkmpp_dovi, rkmpp_opencl_dovi),
    ) = tokio::join!(
        vulkan_tests,
        vaapi_vulkan_tests,
        vulkan_encode_test,
        pipeline_tests,
        main10_tests,
        rkmpp_memory_tests,
        rga_turns_tests,
        qsv_tonemap_test,
        qsv_overlay_test,
        qsv_opencl_tests,
        rkmpp_opencl_test,
        rkmpp_dovi_tests
    );
    let _ = std::fs::remove_dir_all(&dir);

    let ok_keys =
        |results: Vec<(String, bool)>| results.into_iter().filter(|(_, ok)| *ok).map(|(k, _)| k).collect::<Vec<_>>();
    let main10 = ok_keys(main10_results);
    let rkmpp_memory: Vec<String> =
        rkmpp_memory_results.iter().filter(|(_, nv12, _)| *nv12).map(|r| r.0.clone()).collect();
    let rkmpp_p010: Vec<String> = rkmpp_memory_results.iter().filter(|(.., p010)| *p010).map(|r| r.0.clone()).collect();
    // Turned by RGA where both turns passed, in P010 only where RGA makes
    // none for any clip.
    let turned = |key: &str| rga_turns_results.iter().any(|(k, ok)| *k == key && *ok);
    let rga_turns = turned("h264") && (turned("hevc10") || rkmpp_p010.is_empty());
    GpuDetection {
        vulkan_decode: ok_keys(vulkan_results),
        vaapi_vulkan_decode: ok_keys(vaapi_vulkan_results),
        vulkan_encode,
        pipelines: pipeline_results
            .into_iter()
            .map(|(accel, results)| {
                let codecs = ok_keys(results);
                let main10 = match accel {
                    HwAccel::Qsv => main10.iter().filter(|k| codecs.contains(k)).cloned().collect(),
                    _ => Vec::new(),
                };
                // Rockchip's frames come to memory through RGA for every job
                // that isn't zero-copy, the CPU's tone mapping and OpenCL's
                // among them: tested apart, so that a codec its decoder
                // takes to memory is decoded on the chip even where it
                // failed the test straight into the encoder.
                let (to_memory, p010) = match accel {
                    HwAccel::Rkmpp => (rkmpp_memory.clone(), rkmpp_p010.clone()),
                    _ => (Vec::new(), Vec::new()),
                };
                GpuPipeline { accel, codecs, main10, p010, to_memory }
            })
            .filter(|p| !p.codecs.is_empty() || !p.to_memory.is_empty())
            .collect(),
        qsv_tonemap,
        qsv_overlay,
        qsv_opencl_dovi,
        qsv_opencl_hdr10,
        rkmpp_opencl,
        cuda_tonemap,
        cuda_overlay,
        cuda_subtitles,
        vt_tonemap,
        vt_overlay,
        vt_subtitles,
        rkmpp_dovi,
        rkmpp_opencl_dovi,
        rga_turns,
    }
}

/// The subtitles the start-up tests draw: one line over the whole clip.
const TEST_SUBTITLES: &str = "[Script Info]\nScriptType: v4.00+\nPlayResX: 160\nPlayResY: 120\n\n[V4+ Styles]\n\
    Format: Name, Fontsize, PrimaryColour, Outline, Alignment\nStyle: Default,16,&H00FFFFFF,1,2\n\n[Events]\n\
    Format: Layer, Start, End, Style, Text\nDialogue: 0,0:00:00.00,0:00:01.00,Default,Pley\n";

/// `clip` (HEVC in Matroska) as a bare stream in `dir`, a Dolby Vision
/// profile 5 RPU after each of its frames ([`crate::dovi::test_rpu`]):
/// FFmpeg's encoders write RPUs only from metadata a decoder read, so a
/// clip made from nothing gets its own. FFmpeg tells the profile from the
/// RPUs where a stream has no Dolby Vision configuration.
async fn dolby_vision_clip(ffmpeg: &Path, clip: &Path, dir: &Path) -> Option<PathBuf> {
    with_test_rpus(ffmpeg, clip, dir, "dolby-vision", &["-c:v", "copy"]).await
}

/// [`dolby_vision_clip`] for Rockchip's decoder, encoded anew without
/// B-frames. A bare stream has no timestamps, and MPP's decoder, which
/// matches each frame's metadata to it by timestamp, makes them up in
/// decoding order: frames shown out of that order would lose theirs.
async fn rockchip_dolby_vision_clip(ffmpeg: &Path, clip: &Path, dir: &Path) -> Option<PathBuf> {
    let params = format!("{HDR10_TEST_PARAMS}:bframes=0");
    let encode = ["-c:v", "libx265", "-preset", "ultrafast", "-x265-params", &params, "-pix_fmt", "yuv420p10le"];
    with_test_rpus(ffmpeg, clip, dir, "rockchip-dolby-vision", &encode).await
}

/// `clip`'s video, copied or encoded by `video`'s options, as a bare HEVC
/// stream `name`.hevc in `dir` with [`crate::dovi::test_rpu`] after each
/// frame.
async fn with_test_rpus(ffmpeg: &Path, clip: &Path, dir: &Path, name: &str, video: &[&str]) -> Option<PathBuf> {
    let (plain, out) = (dir.join(format!("{name}-plain.hevc")), dir.join(format!("{name}.hevc")));
    let (from, to) = (clip.to_string_lossy(), plain.to_string_lossy());
    let mut args = vec!["-hide_banner", "-nostdin", "-loglevel", "error", "-y", "-i", &from];
    args.extend(video);
    args.extend(["-f", "hevc", &to]);
    run(ffmpeg, &args, Duration::from_secs(30)).await.filter(|o| o.success)?;
    let stream = tokio::fs::read(&plain).await.ok()?;
    let rpu = crate::dovi::test_rpu().ok()?;
    tokio::fs::write(&out, crate::dovi::with_rpus(&stream, &rpu)).await.ok()?;
    Some(out)
}

/// Whether every frame `showinfo` logged came with Dolby Vision's
/// metadata, and one came.
fn dovi_on_every_frame(log: &str) -> bool {
    let frames = log.lines().filter(|l| l.contains("Parsed_showinfo") && l.contains(" pts_time:")).count();
    let metadata = log.lines().filter(|l| l.contains("Dolby Vision Metadata")).count();
    frames > 0 && metadata == frames
}

/// The test clips HDR comes in: 10-bit HEVC and AV1 (10 bits from SVT-AV1).
pub(crate) const MAIN10_KEYS: [&str; 2] = ["hevc10", "av1"];

/// Whether every frame came to the filters in `format`, by an FFmpeg log at
/// `-loglevel verbose` (each filter graph input names its frames' format as
/// it is set up). FFmpeg decodes in software when the hardware decoder asked
/// for can't, saying so for one that fails to start ([`hardware_decoder_failed`])
/// and nothing for a codec it has none for.
fn frames_arrive_in(log: &str, format: &str) -> bool {
    let formats: Vec<&str> = log
        .lines()
        .filter_map(|line| line.split_whitespace().find_map(|w| w.strip_prefix("pixfmt:")))
        .filter(|f| !f.is_empty())
        .collect();
    !formats.is_empty() && formats.iter().all(|f| *f == format)
}

/// An FFmpeg error line saying a hardware decoder couldn't start: FFmpeg
/// goes on, decoding in software.
pub fn hardware_decoder_failed(line: &str) -> bool {
    line.contains("Failed setup for format") || line.contains("Invalid setup for format")
}

/// Names in the second whitespace-separated column of `ffmpeg -encoders` /
/// `-filters` / `-muxers` output.
fn second_column(text: String) -> HashSet<String> {
    text.lines()
        .filter_map(|line| {
            let mut parts = line.split_whitespace();
            let flags = parts.next()?;
            let name = parts.next()?;
            (flags.len() <= 7 && flags.chars().all(|c| c == '.' || c.is_ascii_uppercase())).then(|| name.to_owned())
        })
        .collect()
}

/// Whether `ffmpeg -h filter=…` output lists the option `name`: one line
/// an option, its name first.
fn lists_option(help: &str, name: &str) -> bool {
    help.lines().any(|line| line.split_whitespace().next() == Some(name))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_unknown_chip_warning_names_the_option_that_is_missing() {
        let masked = unknown_chip_warning(ChipHidden::Masked);
        let denied = unknown_chip_warning(ChipHidden::Denied);
        for warning in [&masked, &denied] {
            // deploy/docker/README.md's troubleshooting quotes these words.
            assert!(warning.starts_with("Rockchip's MPP can't read the device tree (/proc/device-tree/compatible)"));
            assert!(warning.contains("apparmor=unconfined"), "{warning}");
            assert!(warning.contains("(compose.rockchip.apparmor.yaml)"), "{warning}");
        }
        // Docker's mask hides whether AppArmor refuses too: both options.
        assert!(masked.contains("`security_opt: systempaths=unconfined` (compose.rockchip.yaml)"), "{masked}");
        // The file is shown already: AppArmor's option alone.
        assert!(!denied.contains("systempaths") && !denied.contains("compose.rockchip.yaml"), "{denied}");
    }

    #[test]
    fn a_rockchip_device_pley_may_not_open_says_what_it_keeps_from_the_chip() {
        let rga = closed_device_warning("/dev/rga");
        assert!(rga.starts_with("Pley may not open /dev/rga, Rockchip's RGA, so the CPU decodes video"), "{rga}");
        let mpp = closed_device_warning("/dev/mpp_service");
        assert!(mpp.contains("Rockchip's MPP, so nothing is decoded or encoded on the chip"), "{mpp}");
        for warning in [&rga, &mpp] {
            // deploy/docker/README.md's troubleshooting is named.
            assert!(warning.contains("root's group") && warning.contains("Troubleshooting"), "{warning}");
        }
    }

    #[test]
    fn the_start_says_what_rockchips_decoder_takes() {
        let mut caps = Capabilities { encoders: vec![enc("h264_rkmpp", HwAccel::Rkmpp)], ..Default::default() };
        // Every test of its decoder failed: said, rather than left out.
        assert_eq!(gpu_summary(&caps), ", Rockchip decodes nothing: no start-up test showed its decoder working");
        caps.gpu_pipelines = vec![GpuPipeline {
            accel: HwAccel::Rkmpp,
            codecs: vec!["hevc".into()],
            p010: vec!["hevc10".into()],
            to_memory: vec!["hevc".into(), "hevc10".into()],
            ..Default::default()
        }];
        caps.rkmpp_opencl = true;
        assert_eq!(
            gpu_summary(&caps),
            ", Rockchip decodes [hevc, hevc10], straight into its encoder [hevc], in 10 bits for tone mapping \
             [hevc10], HDR tone mapped on the Mali GPU"
        );
        // A codec that reached its encoder and not memory isn't listed.
        caps.gpu_pipelines[0].codecs.push("vp9".into());
        assert!(gpu_summary(&caps).contains("straight into its encoder [hevc],"));
        caps.gpu_pipelines[0].codecs.pop();
        // RGA2 makes no P010.
        caps.gpu_pipelines[0].p010.clear();
        caps.rkmpp_opencl = false;
        assert_eq!(
            gpu_summary(&caps),
            ", Rockchip decodes [hevc, hevc10], straight into its encoder [hevc], in 10 bits for tone mapping []"
        );
        // Dolby Vision from its decoder, and pictures RGA turns.
        caps.rkmpp_dovi = true;
        caps.rga_turns = true;
        assert!(
            gpu_summary(&caps)
                .ends_with(", Dolby Vision's metadata from Rockchip's decoder, turned pictures turned by RGA")
        );
        (caps.rkmpp_opencl, caps.rkmpp_opencl_dovi) = (true, true);
        assert!(gpu_summary(&caps).contains(
            "HDR tone mapped on the Mali GPU, Dolby Vision from Rockchip's decoder tone mapped on the Mali GPU,"
        ));
        // Elsewhere, nothing of it.
        assert_eq!(gpu_summary(&Capabilities::default()), "");
    }

    #[test]
    fn dolby_visions_test_finds_its_metadata_on_every_frame() {
        let frame = |n: u32| {
            format!("[Parsed_showinfo_3 @ 0x1] n:   {n} pts:      0 pts_time:0       duration:  48000 fmt:p010le\n")
        };
        let metadata = "[Parsed_showinfo_3 @ 0x1]   side data - Dolby Vision Metadata: rpu_type=2\n";
        let config = "[Parsed_showinfo_3 @ 0x1] config in time_base: 1/1200000, frame_rate: 25/1\n";
        let every = format!("{config}{}{metadata}{}{metadata}", frame(0), frame(1));
        assert!(dovi_on_every_frame(&every));
        // A frame without it, or no frame at all, isn't.
        assert!(!dovi_on_every_frame(&format!("{config}{}{metadata}{}", frame(0), frame(1))));
        assert!(!dovi_on_every_frame(config));
    }

    #[test]
    fn a_failed_test_quotes_ffmpegs_first_and_last_lines() {
        let said = |text: &str| ffmpeg_said(Some(&Output { success: false, text: text.into() }));
        assert_eq!(said("a\nb\n\nc\nd\n"), "a | b | c | d");
        // The first line, usually the cause, and the last two.
        assert_eq!(said("cause\nb\nc\nd\nend\n"), "cause | … | d | end");
        assert_eq!(said("  only  \n"), "only");
        assert_eq!(said(""), "FFmpeg said nothing");
        assert_eq!(ffmpeg_said(None), "it didn't start or didn't finish in time");
    }

    #[test]
    fn a_quality_whose_runs_failed_stays_unmeasured() {
        // Slowed by something else: as fast as the dearer one.
        assert_eq!(clamp_to_dearer(51.0, 97.0, true), 97.0);
        // Too fast to time, its runs finished: as fast as the dearer one.
        assert_eq!(clamp_to_dearer(0.0, 97.0, true), 97.0);
        // Its runs failed, or weren't made: never used.
        assert_eq!(clamp_to_dearer(0.0, 97.0, false), 0.0);
    }

    #[test]
    fn tone_mapping_speed_takes_the_fastest_short_and_long_runs() {
        // Runs paired as they came, the slow short one would read 36 / 0.2.
        let (shorts, longs) = ([0.9_f64, 0.6], [1.1_f64, 1.3]);
        let short = shorts.iter().copied().fold(f64::INFINITY, f64::min);
        let long = longs.iter().copied().fold(f64::INFINITY, f64::min);
        let fps = frames_a_second(short, long).unwrap();
        assert!((fps - 72.0).abs() < 1e-9, "{fps}");
        // A long run no slower than the short one, or none at all: nothing.
        assert_eq!(frames_a_second(0.6, 0.62), None);
        assert_eq!(frames_a_second(f64::INFINITY, f64::INFINITY), None);
    }

    #[test]
    fn tells_a_tonemap_opencl_with_bt2390() {
        // jellyfin-ffmpeg's (and Pley's) `-h filter=tonemap_opencl`, cut down.
        let patched = "tonemap_opencl AVOptions:\n   tonemap           <int>        ..FV....... Tonemap algorithm selection (from 0 to 7) (default bt2390)\n     \
            mobius          6            ..FV.......\n     bt2390          7            ..FV.......\n";
        assert!(lists_option(patched, "bt2390"));
        let own = "tonemap_opencl AVOptions:\n   tonemap           <int>        ..FV....... tonemap algorithm selection (from 0 to 6) (default none)\n     \
            mobius          6            ..FV.......\n";
        assert!(!lists_option(own, "bt2390"));
    }

    #[test]
    fn finds_libplacebo_options() {
        // FFmpeg 8's `-h filter=libplacebo`, cut down.
        let eight = "Filter libplacebo\n  Apply various GPU filters from libplacebo\n\
            libplacebo AVOptions:\n   extra_opts        <dictionary> ..FV....... Pass extra libplacebo-specific options\n   \
            shader_cache      <string>     ..FV....... Set shader cache path\n   peak_detect       <boolean>    ..FV.......\n";
        assert!(lists_option(eight, "shader_cache"));
        assert!(lists_option(eight, "peak_detect"));
        // FFmpeg 7.1's has none, though another option's help may name it.
        let seven = "libplacebo AVOptions:\n   extra_opts        <dictionary> ..FV....... unlike shader_cache\n";
        assert!(!lists_option(seven, "shader_cache"));
        assert!(!lists_option("Unknown filter 'libplacebo'.\n", "shader_cache"));
    }

    #[test]
    fn parses_encoder_list() {
        let text = " V....D libx264              libx264 H.264\n V....D h264_nvenc           NVIDIA NVENC\n ------\n A....D aac  AAC\n".to_owned();
        let names = second_column(text);
        assert!(names.contains("libx264"));
        assert!(names.contains("h264_nvenc"));
        assert!(names.contains("aac"));
    }

    #[test]
    fn vulkan_decoding_counts_only_with_frames_in_vulkan_memory() {
        // FFmpeg 9's verbose log, cut down: the decoder's line, then the graph's.
        let on_gpu = "[hevc @ 0000011743e6fe40] Chosen frame pixfmt: p010le (Vulkan ID: 1000156013)\n\
            [graph -1 input from stream 0:0 @ 000001174404c480] w:320 h:240 pixfmt:vulkan tb:1/1000 fr:25/1 sar:1/1 csp:unknown\n";
        assert!(frames_arrive_in(on_gpu, "vulkan"));
        // A GPU without Vulkan video decoding.
        let fell_back = "[hevc @ 000001c1] Failed setup for format vulkan: hwaccel initialisation returned error.\n\
            [graph -1 input from stream 0:0 @ 000001c2] w:320 h:240 pixfmt:p010le tb:1/1000 fr:25/1 sar:1/1 csp:unknown\n";
        assert!(!frames_arrive_in(fell_back, "vulkan"));
        assert!(fell_back.lines().any(hardware_decoder_failed));
        // A codec FFmpeg has no Vulkan decoder for: silently in software.
        let none = "[graph -1 input from stream 0:0 @ 000001fc] w:320 h:240 pixfmt:yuv420p tb:1/1000 fr:25/1 sar:1/1\n";
        assert!(!frames_arrive_in(none, "vulkan"));
        assert!(!none.lines().any(hardware_decoder_failed));
        // Nothing said: not counted.
        assert!(!frames_arrive_in("", "vulkan"));
    }

    #[test]
    fn parses_muxer_list() {
        let text = "File formats:\n D. = Demuxing supported\n .E = Muxing supported\n ---\n  E chromaprint     Chromaprint\n  E mp4             MP4 (MPEG-4 Part 14)\n".to_owned();
        let names = second_column(text);
        assert!(names.contains("chromaprint"));
        assert!(names.contains("mp4"));
    }

    #[test]
    fn parses_filter_list() {
        let text = " ... libplacebo        N->N       Apply various GPU filters\n TSC zscale            V->V       Apply resizing\n".to_owned();
        let names = second_column(text);
        assert!(names.contains("libplacebo"));
        assert!(names.contains("zscale"));
    }

    fn fake(encoders: Vec<EncoderInfo>, tonemappers: Vec<Tonemapper>) -> Ffmpeg {
        Ffmpeg {
            ffmpeg: "ffmpeg".into(),
            ffprobe: "ffprobe".into(),
            caps: Capabilities { encoders, tonemappers, ..Default::default() },
            segment_times_relative: true,
        }
    }

    fn enc(name: &str, accel: HwAccel) -> EncoderInfo {
        EncoderInfo {
            name: name.into(),
            codec: VideoCodec::H264,
            hardware: accel != HwAccel::None,
            accel,
            main10: false,
            low_power: false,
            reorder_frames: None,
        }
    }

    fn hevc(name: &str, accel: HwAccel, main10: bool) -> EncoderInfo {
        EncoderInfo { codec: VideoCodec::Hevc, main10, ..enc(name, accel) }
    }

    #[test]
    fn encoder_selection() {
        let ff = fake(vec![enc("h264_nvenc", HwAccel::Nvenc), enc("libx264", HwAccel::None)], vec![]);
        assert_eq!(ff.pick_encoder(VideoCodec::H264, HwAccel::Auto).0.unwrap().name, "h264_nvenc");
        assert_eq!(ff.pick_encoder(VideoCodec::H264, HwAccel::None).0.unwrap().name, "libx264");
        let (enc, warning) = ff.pick_encoder(VideoCodec::H264, HwAccel::Qsv);
        assert_eq!(enc.unwrap().name, "libx264");
        assert!(warning.is_some());
    }

    #[test]
    fn main10_encoders_for_hdr() {
        // An 8-bit only hardware encoder doesn't count: x265 does.
        let ff = fake(vec![hevc("hevc_qsv", HwAccel::Qsv, false), hevc("libx265", HwAccel::None, true)], vec![]);
        assert_eq!(ff.pick_main10_encoder(HwAccel::Auto).0.unwrap().name, "libx265");
        assert_eq!(ff.pick_encoder(VideoCodec::Hevc, HwAccel::Auto).0.unwrap().name, "hevc_qsv");
        let ff = fake(vec![hevc("hevc_nvenc", HwAccel::Nvenc, true), hevc("libx265", HwAccel::None, true)], vec![]);
        assert_eq!(ff.pick_main10_encoder(HwAccel::Auto).0.unwrap().name, "hevc_nvenc");
        // Vulkan encodes only H.264: as if nothing was asked, and no warning.
        assert_eq!(ff.pick_main10_encoder(HwAccel::Vulkan), (ff.caps.encoders.first(), None));
        assert_eq!(ff.pick_main10_encoder(HwAccel::None).0.unwrap().name, "libx265");
        assert_eq!(ff.software_encoder_for(VideoCodec::Hevc, true).unwrap().name, "libx265");
        // None at all.
        let ff = fake(vec![hevc("libx265", HwAccel::None, false)], vec![]);
        assert_eq!(ff.pick_main10_encoder(HwAccel::Auto).0, None);
        assert_eq!(ff.software_encoder_for(VideoCodec::Hevc, true), None);
        assert!(ff.software_encoder_for(VideoCodec::Hevc, false).is_some());
    }

    /// What FFmpeg 9.0's `framecrc` lists of x264's ten frames at 25 a
    /// second, keyframes forced at 0 and 5 (they say no `F=`), with its
    /// B-frames two deep.
    const X264_FRAMECRC: &str = "#software: Lavf63.1.102\n#tb 0: 1/25\n#media_type 0: video\n#codec_id 0: h264\n\
        #dimensions 0: 320x240\n#sar 0: 1/1\n\
        0,         -2,          0,        1,     5254, 0x3951c295, S=1, Quality stats,        8, 0x08310108\n\
        0,         -1,          4,        1,     2404, 0x94a8aaef, F=0x0, S=1, Quality stats,        8, 0x08350109\n\
        0,          0,          2,        1,     1504, 0x5e90e704, F=0x0, S=1, Quality stats,        8, 0x0839010a\n\
        0,          1,          1,        1,     1049, 0xa1ca0ef4, F=0x0, S=1, Quality stats,        8, 0x0839010a\n\
        0,          2,          3,        1,     1114, 0x2b992290, F=0x0, S=1, Quality stats,        8, 0x164a038a\n\
        0,          3,          5,        1,     5352, 0xbc9d4cc9, S=1, Quality stats,        8, 0x16420388\n\
        0,          4,          9,        1,     1853, 0x33dcaf83, F=0x0, S=1, Quality stats,        8, 0x16460389\n";

    #[test]
    fn a_keyframes_reorder_delay_is_read_from_framecrc() {
        assert_eq!(reorder_frames(X264_FRAMECRC, 25.0), Some(2));
        // In a time base of its own; the larger keyframe's counts.
        let listing = "#tb 0: 1/90000\n0, 0, 3600, 3600, 10, 0x1\n0, 3600, 14400, 3600, 10, 0x2, F=0x5\n\
            0, 7200, 7200, 3600, 10, 0x3, F=0x10\n";
        assert_eq!(reorder_frames(listing, 25.0), Some(3));
        // None held back.
        assert_eq!(reorder_frames("#tb 0: 1/25\n0, 0, 0, 1, 10, 0x1\n0, 1, 1, 1, 10, 0x2, F=0x0\n", 25.0), Some(0));
        // A frame decoded after it is shown, a packet without a time, more
        // than is believed, no keyframe, no time base, nothing.
        for listing in [
            "#tb 0: 1/25\n0, 0, 0, 1, 10, 0x1\n0, 2, 1, 1, 10, 0x2, F=0x0\n",
            "#tb 0: 1/25\n0, -9223372036854775808, 0, 1, 10, 0x1\n",
            "#tb 0: 1/25\n0, -9, 0, 1, 10, 0x1\n",
            "#tb 0: 1/25\n0, 0, 1, 1, 10, 0x1, F=0x0\n",
            "0, -2, 0, 1, 10, 0x1\n",
            "",
        ] {
            assert_eq!(reorder_frames(listing, 25.0), None, "{listing}");
        }
    }

    /// The measurement of a hardware encoder's delay, run on x264, whose
    /// delay the transcoder knows ([`crate::plan`]'s reorder delay): its
    /// usual two frames, the automatic preset's quickest rung's too, none
    /// for its own `ultrafast`, and as many as its B-frames without a
    /// pyramid.
    #[tokio::test]
    async fn an_encoders_reorder_delay_is_measured_with_the_jobs_options() {
        if !crate::testing::has_encoder("libx264") {
            return;
        }
        let x264 = enc("libx264", HwAccel::None);
        let measured = |preset: &'static str, auto: bool, extra: &'static [&'static str]| {
            let mut options = crate::plan::encoder_options(&x264, VideoCodec::H264, 1000, None, preset, auto);
            options.extend(extra.iter().map(|o| o.to_string()));
            async move { measure_reorder(Path::new("ffmpeg"), HwAccel::None, &options).await }
        };
        assert_eq!(measured("veryfast", false, &[]).await, Some(2));
        assert_eq!(measured("ultrafast", true, &[]).await, Some(2));
        assert_eq!(measured("ultrafast", false, &[]).await, Some(0));
        assert_eq!(measured("veryfast", false, &["-bf", "1"]).await, Some(1));
        assert_eq!(measured("veryfast", false, &["-bf", "0"]).await, Some(0));
        // An encode that fails.
        assert_eq!(measured("veryfast", false, &["-profile:v", "nonsense"]).await, None);
    }

    #[test]
    fn vulkan_on_the_cpu_is_told_apart() {
        let device =
            |line: &str| format!("[AVHWDeviceContext @ 0x55] GPU listing:\n[AVHWDeviceContext @ 0x55] {line}\n");
        assert!(software_vulkan(&device("Device 0 selected: llvmpipe (LLVM 19.1.7, 256 bits) (software) (0x0)")));
        assert!(!software_vulkan(&device("Device 0 selected: NVIDIA GeForce RTX 5070 (discrete) (0x2c05)")));
        assert!(!software_vulkan(&device("Device 1 selected: Intel(R) Arc(tm) Graphics (integrated) (0x7d55)")));
        // Listed, not chosen.
        assert!(!software_vulkan(&device("    1: llvmpipe (LLVM 19.1.7, 256 bits) (software) (0x0)")));
    }

    #[test]
    fn tonemapper_selection_prefers_libplacebo_for_dv() {
        let ff = fake(vec![], vec![Tonemapper::Opencl, Tonemapper::Libplacebo, Tonemapper::Zscale]);
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false).0, Some(Tonemapper::Libplacebo));
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, false, false).0, Some(Tonemapper::Opencl));
        let ff = fake(vec![], vec![Tonemapper::Zscale]);
        let (choice, warnings) = ff.pick_tonemapper(TonemapMode::Auto, true, false);
        assert_eq!(choice, Some(Tonemapper::Zscale));
        assert!(warnings.iter().any(|w| w.contains("Dolby Vision")));
        // OpenCL with BT.2390 (Pley's FFmpeg) reshapes profile 5 itself.
        let mut ff = fake(vec![], vec![Tonemapper::Opencl]);
        assert!(ff.pick_tonemapper(TonemapMode::Auto, true, false).1.iter().any(|w| w.contains("Dolby Vision")));
        ff.caps.opencl_bt2390 = true;
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false), (Some(Tonemapper::Opencl), vec![]));
    }

    /// Pley's FFmpeg's tonemapx reshapes profile 5 on the CPU: libplacebo on
    /// a CPU's Vulkan, which comes last, gives it up there. jellyfin-ffmpeg's
    /// keeps every frame's metadata it reshapes by, and doesn't take it.
    #[test]
    fn tonemapx_reshapes_profile_5_where_libplacebo_runs_on_the_cpu() {
        let mut ff = fake(vec![], vec![Tonemapper::Zscale, Tonemapper::Libplacebo]);
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false).0, Some(Tonemapper::Libplacebo));
        assert_eq!(tonemapper_names(&ff.caps), "zscale, libplacebo");
        ff.caps.tonemapx = true;
        ff.caps.ffmpeg_version = Some("7.1.3-Jellyfin".into());
        assert!(!reshapes_on_the_cpu(&ff.caps));
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false).0, Some(Tonemapper::Libplacebo));
        let (choice, warnings) = ff.pick_tonemapper(TonemapMode::Zscale, true, false);
        assert_eq!(choice, Some(Tonemapper::Zscale));
        assert!(warnings.iter().any(|w| w.contains("Pley's FFmpeg's tonemapx")), "{warnings:?}");
        assert_eq!(tonemapper_names(&ff.caps), "tonemapx, libplacebo");
        ff.caps.ffmpeg_version = Some("9.0.2-pley".into());
        assert!(reshapes_on_the_cpu(&ff.caps));
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false), (Some(Tonemapper::Zscale), vec![]));
        assert_eq!(ff.pick_tonemapper(TonemapMode::Zscale, true, false), (Some(Tonemapper::Zscale), vec![]));
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, false, false).0, Some(Tonemapper::Zscale));
        assert_eq!(tonemapper_names(&ff.caps), "tonemapx, libplacebo");
        // libplacebo on a GPU comes first, and keeps it.
        ff.caps.tonemappers = vec![Tonemapper::Libplacebo, Tonemapper::Zscale];
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, true, false).0, Some(Tonemapper::Libplacebo));
    }

    /// tonemapx's start-up test passes with Pley's FFmpeg, from planar frames
    /// and from P010. Skipped where FFmpeg hasn't it, either way.
    #[tokio::test]
    async fn tonemapx_passes_its_start_up_test() {
        if crate::testing::has_build_filter("tonemapx") {
            assert!(test_tonemapx(Path::new("ffmpeg")).await);
        }
    }

    #[test]
    fn a_vaapi_encoder_gets_frames_only_from_tone_mappers_that_reach_it() {
        let mut ff = fake(vec![], vec![Tonemapper::Libplacebo, Tonemapper::Opencl, Tonemapper::Zscale]);
        // AMD: libplacebo's Vulkan device made from VAAPI's works, OpenCL's
        // can't be made from it.
        ff.caps.vaapi_tonemappers = vec![Tonemapper::Libplacebo, Tonemapper::Zscale];
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, false, true).0, Some(Tonemapper::Libplacebo));
        let (choice, warnings) = ff.pick_tonemapper(TonemapMode::Opencl, false, true);
        assert_eq!(choice, Some(Tonemapper::Libplacebo));
        assert!(warnings.iter().any(|w| w.contains("VAAPI")), "{warnings:?}");
        // Other encoders take any.
        assert_eq!(ff.pick_tonemapper(TonemapMode::Opencl, false, false), (Some(Tonemapper::Opencl), vec![]));

        // Neither reaches it: zimg, on the CPU, always does.
        ff.caps.vaapi_tonemappers = vec![Tonemapper::Zscale];
        assert_eq!(ff.pick_tonemapper(TonemapMode::Auto, false, true).0, Some(Tonemapper::Zscale));
        let (choice, warnings) = ff.pick_tonemapper(TonemapMode::Auto, true, true);
        assert_eq!(choice, Some(Tonemapper::Zscale));
        assert!(warnings.iter().any(|w| w.contains("Dolby Vision")), "{warnings:?}");
        ff.caps.tonemappers = vec![Tonemapper::Opencl];
        let (choice, warnings) = ff.pick_tonemapper(TonemapMode::Auto, false, true);
        assert_eq!(choice, None);
        assert!(warnings.iter().any(|w| w.contains("no tone mapper")), "{warnings:?}");
    }
}
