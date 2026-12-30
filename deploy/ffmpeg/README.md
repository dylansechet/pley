# pley-ffmpeg

FFmpeg 9 for Pley's transcoder: FFmpeg's release source with the
[patches](patches) from
[jellyfin-ffmpeg](https://github.com/jellyfin/jellyfin-ffmpeg) that keep
the transcodes of an Intel or NVIDIA GPU, and a Mac's, on the GPU, and its
faster tone mapping on the CPU. One source and one set of patches, built
for three places:

- **The Docker image** ([Dockerfile](Dockerfile)): FFmpeg and libplacebo,
  built on Debian 13 against its libraries,
  `ghcr.io/pley-media-server/pley-ffmpeg:<tag>`. The Pley image copies them
  ([../docker/Dockerfile](../docker/Dockerfile)) instead of compiling them
  on every build. The image holds files only: `/usr` (the programs,
  libplacebo, their licenses and sources, the patches among them) and
  `/packages`, the Debian packages they link. On arm64 it also has
  Rockchip's video engines ([below](#rockchip)).
- **Windows** ([Dockerfile.windows](Dockerfile.windows)): `ffmpeg.exe` and
  `ffprobe.exe` for x64, with their libraries built in, so they need no DLL
  beside them. They come in a folder the installer takes as it is: `bin`,
  FFmpeg's license, a [README](windows/README.txt) and `source`, what they
  were built from, published as a files-only image,
  `ghcr.io/pley-media-server/pley-ffmpeg-windows:<tag>`. Releases' Windows
  archives carry it in `ffmpeg\`, and their installers too.
- **macOS** ([macos/build.sh](macos/build.sh)): `ffmpeg` and `ffprobe`
  for Apple silicon, built on a Mac with their libraries built in, so they
  need nothing but macOS 12 or later. They come in the same folder as the
  Windows build's (`bin`, the license, a [README](macos/README.txt) and
  `source`), published as `ghcr.io/pley-media-server/pley-ffmpeg-macos:<tag>`.
  Releases' Mac app and arm64 archive carry it beside the transcoder, which
  runs it before Homebrew's.

`ffmpeg -version` names all three `9.1-pley`.

## The patches

FFmpeg as released decodes, scales and encodes on an Intel GPU, but HDR
leaves it on the way: Quick Sync's 10-bit frames can't be handed to OpenCL,
so they are copied to memory to be tone mapped, and its `tonemap_opencl`
has neither BT.2390 nor Dolby Vision. jellyfin-ffmpeg's patches close that
gap. With them a 4K HDR10 or Dolby Vision film is decoded, scaled, tone
mapped and encoded without a frame leaving the GPU:

```
vpp_qsv=w=1920:h=1080:format=p010le,hwmap=derive_device=opencl:mode=read,
tonemap_opencl=tonemap=bt2390:format=nv12:p=bt709:t=bt709:m=bt709:r=tv,
hwmap=derive_device=qsv:mode=write:reverse=1,format=qsv
```

- On Windows, Quick Sync and OpenCL are both made from one D3D11 device
  (`d3d11va=dx:,vendor_id=0x8086`, `qsv=qs@dx`, `opencl=ocl@dx`).
- On Linux they are made from one VAAPI device (`vaapi=va:<render node>`,
  `qsv=qs@va`, `opencl=ocl@va`), which needs Intel's OpenCL runtime. Debian
  13 has no package of it, so the Pley image is without: there Quick Sync
  tone maps with `tonemap_vaapi`.
- Dolby Vision's reshaping needs FFmpeg's own decoder, which reads it
  (`-hwaccel d3d11va` or `vaapi`, then `hwmap=derive_device=qsv`): Quick
  Sync's decoder (`-hwaccel qsv`) passes none on, and profile 5 then has
  nothing to be tone mapped by. On Windows the transcoder takes that route
  for Dolby Vision where libplacebo can't keep up
  ([TRANSCODER.md](../../docs/TRANSCODER.md#sharing-the-gpu)).

NVIDIA's GPUs and Macs get the same from their own filters. On an NVIDIA
GPU, `tonemap_cuda` tone maps NVDEC's frames for NVENC, and
`subtitles_cuda` and `overlay_cuda` lay subtitles on them. On a Mac,
VideoToolbox decodes without waiting on each frame, `tonemap_videotoolbox`
scales and tone maps its frames in one pass in Metal, through the same
table that `tonemap_lut` tone maps with on a Mac's CPU, `subtitles_videotoolbox`
draws text into them where they lie in memory the CPU and GPU share, and
`overlay_videotoolbox` lays picture subtitles on them:

```
tonemap_videotoolbox=w=1920:h=1080:lut=1:apply_dovi=0:t=bt709:m=bt709:p=bt709:r=tv:format=nv12
```

[patches/series](patches/series) lists them in the order they apply. Each
keeps jellyfin-ffmpeg's number and name, and says at its top what it does
and what changed when it was moved from FFmpeg 8.1 to 9.1.

| Patches | What they bring |
|---|---|
| 0007 | `tonemap_opencl` with BT.2390, the stream's own peak, Dolby Vision (`apply_dovi`) and dithering |
| 0053 | `tonemapx`, tone mapping on the CPU with BT.2390 and Dolby Vision (`apply_dovi`), in NEON on arm64 and SSE4.2 or AVX2 on x86, on all the filter threads |
| 0009, 0010, 0011, 0012, 0040, 0072 | Quick Sync's and D3D11VA's frames, 10-bit ones too, shared with OpenCL and back to the encoder without a copy |
| 0013, 0030 | D3D11 on an Intel GPU: the adapter picked by `vendor=`, surfaces laid out as Quick Sync's |
| 0017, 0019, 0020, 0036, 0059, 0064, 0071, 0105 | Quick Sync: `vpp_qsv` tone maps HDR without HDR10 metadata and takes `passthrough`, the encoders take frames from OpenCL and leave low-power mode when the GPU refuses it, old Intel drivers start |
| 0033 | HEVC 4:2:2 and 4:4:4 decoded with D3D11VA on an Intel GPU |
| 0070 | VAAPI: `tonemap_vaapi` without mastering display metadata |
| 0085 | libplacebo's SDR output isn't tagged with HDR10's metadata |
| 0058, 0067, 0068, 0106 | `ffmpeg` itself: picture subtitles burned in without the same picture uploaded for every frame, filter graphs that end in hardware frames, no crash at a stream's end or change |
| 1001 | Pley's own, experimental: `dovi_compose` rebuilds Dolby Vision profile 7's full picture from its base layer, its full enhancement layer (split out by FFmpeg's `dovi_split`) and their metadata, as ETSI GS CCM 001's composer does, on the CPU; the brightness its metadata gives each scene goes on as HDR10+ |
| 1002 | Pley's own: libplacebo's `fallback_peak`, the peak taken for HDR10 that carries no metadata of its brightness, rather than PQ's 10000 cd/m², which made such video far too dark |
| 1003 | Pley's own: `tonemapx` keeps one buffer for Dolby Vision's metadata, where it took a new one at every frame of profile 5 and kept them all |
| 0002, 0004 | `tonemap_cuda`, tone mapping on an NVIDIA GPU with BT.2390 and Dolby Vision (`apply_dovi`) |
| 0031, 0032 | NVIDIA: `overlay_cuda` over 10-bit frames, HDR10's metadata written by `hevc_nvenc` |
| 1004 | Pley's own: `subtitles_cuda` burns text subtitles into CUDA frames, uploading only the few small regions libass drew, and only when they change |
| 0043, 0044, 0046, 0049 | VideoToolbox on a Mac: `scale_vt` makes 10-bit frames, `tonemap_videotoolbox` tone maps them in Metal with BT.2390 and Dolby Vision, `overlay_videotoolbox` lays pictures on them, frames from memory are uploaded |
| 0056, 0057, 0060, 0063, 0073 | VideoToolbox: `bwdif_videotoolbox`, 12-bit HEVC decoded, encoders that take the decoder's frames as they are, a frame that fails to decode dropped rather than ending the process |
| 1005 | Pley's own: `tonemap_videotoolbox` clips colors outside BT.709 in its `max` and `rgb` modes, as `tonemap_cuda` and `tonemapx` do, where they came out above white |
| 1006 | Pley's own: `tonemap_lut` tone maps HDR10 and HLG on the CPU by a 3D table of libplacebo's BT.2390 picture, scaling in the same pass; `tonemap_videotoolbox` scales as it tone maps (`w`, `h`) and applies the same table on the GPU (`lut=1`) |
| 1007 | Pley's own: `subtitles_videotoolbox` burns text subtitles into VideoToolbox's frames in place, blending only the regions libass drew |
| 1008 | Pley's own: VideoToolbox decodes asynchronously, the next frames submitted while the last decode, and each frame waited for only when it is output |
| 1009 | Pley's own: BT.2390 in `tonemap_cuda`, `tonemap_opencl`, `tonemap_videotoolbox` and `tonemapx` leaves HDR no brighter than SDR's white (203 cd/m²) as it is, where it divided by zero and drew black specks, or a black picture on the CPU |
| 1010 | Pley's own: `tonemap_lut` and `tonemap_videotoolbox`'s table read Dolby Vision's and HDR10+'s metadata as libplacebo does, made again for each scene: Dolby Vision reshaped by its RPU (profile 5 included) and tone mapped from its scene's peak, HDR10+ from its scene's brightest color |
| 1011 | Pley's own: `tonemap_lut` and `tonemap_videotoolbox` read a smaller picture's luma as libplacebo's default downscaler (Hermite) weighs it, by four bilinear taps placed for its ratio: 4K made 1080p within 48 dB of libplacebo rather than 43 |
| 1012 | Pley's own: with `skip_frame` at `nokey`, the H.264 and HEVC decoders reset at each keyframe, as after a seek, so that every keyframe of an open GOP is shown |

Patches numbered from 1001 are Pley's own rather than jellyfin-ffmpeg's;
they come after jellyfin-ffmpeg's in the series, which keeps each in the
order it was added.
`dovi_compose` matches an independent implementation of that
specification sample for sample, and Dolby Vision's own test vectors, on
synthetic streams; it hasn't been compared with a Dolby decoder on a real
disc, which is why the transcoder uses it only when asked
([TRANSCODER.md](../../docs/TRANSCODER.md#profile-7s-full-enhancement-layer)).

The rest of jellyfin-ffmpeg's series is left out: what is for AMD's AMF,
filters, decoders and options Pley doesn't use, what FFmpeg 9.1 already
has, and the patches that only change a default (the Quick Sync encoders'
B-frames, VAAPI's scaler and its encoders' depth): what Pley wants there,
its transcoder asks for.

## Rockchip

The arm64 image only:

- [rockchip/series](rockchip/series): jellyfin-ffmpeg's patch 0042 (MPP's
  decoders and encoders, RGA's `scale_rkrga`), applied after Pley's series;
  its header says what changed for FFmpeg 9.1.
- MPP and RGA from
  [nyanmisaka/rk-mirrors](https://github.com/nyanmisaka/rk-mirrors) at the
  commits jellyfin-ffmpeg 8.1.3-2 builds (Rockchip publishes no releases).
  They are Apache-2.0 (parts of MPP MIT), so this FFmpeg is GPLv3
  (`--enable-version3`), like the Windows build; their licenses and sources
  are in `/usr/share/doc/rockchip-mpp` and `/usr/share/doc/librga`.

## Building

```
docker build -t pley-ffmpeg deploy/ffmpeg
docker build -f deploy/ffmpeg/Dockerfile.windows --output dist/pley-ffmpeg-windows-x86_64 deploy/ffmpeg
sh deploy/ffmpeg/macos/build.sh dist/pley-ffmpeg-macos-arm64
```

All three download FFmpeg's release source, check it against the hash in the
Dockerfile, and stop at a patch that doesn't apply exactly. The Docker
image is made for amd64 and arm64 with BuildKit (Docker 23 and later),
which gives each platform its license label. `--build-arg JOBS=8` limits
the compilers run at once.

The Windows build is cross-compiled with mingw-w64 in
[BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds)' image, pinned
by digest, which has the compiler and the libraries built for Windows
(libzvbi, for teletext subtitles, is built with FFmpeg). It names what it
builds in, checks that the programs load nothing but Windows' own
libraries, and writes the folder out:
`scripts\build.ps1 -Archive -Installer -Ffmpeg dist\pley-ffmpeg-windows-x86_64\bin`
makes an archive and an installer with it
([../windows/README.md](../windows/README.md)). libplacebo is rebuilt for it at
the image's own version with
[windows/libplacebo-uploads.patch](windows/libplacebo-uploads.patch):
from 7.387 the CPU copies each frame from memory before AMD's driver
takes it, which on AMD's integrated graphics made libplacebo several
times slower; the patch lets them take the frame as it is.

The macOS build runs on a Mac with Apple silicon. It needs Xcode's command
line tools with the Metal toolchain (`xcodebuild -downloadComponent
MetalToolchain`), and nasm, pkg-config, meson, ninja, CMake, autoconf,
automake and libtool, from Homebrew. It builds the same FFmpeg as the
Docker image's, and its libraries (x264, x265, SVT-AV1, libvpx, dav1d,
LAME, Opus, FreeType, FriBidi, HarfBuzz, libass, zimg, Chromaprint) from
their release sources, each checked against the hash in the script, then
checks that the programs load nothing but macOS's own libraries. libass
draws with Core Text, so fonts are the Mac's. SVT-AV1 and libvpx encode
the AV1 and VP9 clips the transcoder's start-up tests decode, so that a
Mac whose GPU decodes them (M3 and later for AV1) is found to. Its
`source` folder holds the libraries' archives and the recipe
(`recipe.tar.xz`: the Dockerfile, whose FFmpeg it builds, the patches and
`macos/`). `scripts/build.sh --ffmpeg dist/pley-ffmpeg-macos-arm64` puts
it in the release folder and the app ([../macos/README.md](../macos/README.md)).

## Updating FFmpeg, libplacebo or the patches

The image's tag is FFmpeg's version and the hash of its recipe, the
[Dockerfile](Dockerfile) and the patches, Rockchip's too (`sh tag.sh`), so
a changed recipe is a new image. The Windows build's is the same of
[Dockerfile.windows](Dockerfile.windows), the patches and `windows/`
(`sh tag.sh windows`), and the macOS build's of the
[Dockerfile](Dockerfile), whose FFmpeg it builds, the patches and
`macos/` (`sh tag.sh macos`).

1. Change the versions, hashes or options in the Dockerfiles, or the
   patches. A patch for a new FFmpeg version is made to apply exactly
   (`patch -p1 -F0`), and its header says what changed.
2. Set `FFMPEG_IMAGE` in [../docker/Dockerfile](../docker/Dockerfile) to the
   new tag (`sh deploy/ffmpeg/tag.sh`). CI fails until they match.
3. Open a pull request. Its Docker image job builds pley-ffmpeg itself and
   tests the Pley image with it; its Windows FFmpeg and macOS FFmpeg jobs
   build those when their tags aren't published.
4. On merge, the FFmpeg workflow (`.github/workflows/ffmpeg.yml`) publishes
   the new tag for amd64 and arm64, and the Windows and macOS builds',
   with build provenance. Published tags are never rebuilt. A release
   waits for all three: the Windows installers and the Mac app take the
   builds for the recipe they are made from.

libplacebo and FFmpeg's Vulkan headers go together. Where the headers have
`VK_KHR_internally_synchronized_queues` and the GPU's driver does (NVIDIA's
current ones), FFmpeg 9 makes its Vulkan device with such queues, and its
libplacebo filter refuses a libplacebo before 7.365 on it: tone mapping
with libplacebo then fails its start-up test. Debian 13's headers predate
the extension, and the Dockerfile stops if they come to have it: libplacebo
is updated then.

The Windows build's dependency image, BtbN's, is pinned by digest and
pulled from BtbN's registry, which doesn't keep every digest. A published
build is never rebuilt, so a digest that goes only matters when the recipe
changes: `DEPS_IMAGE` then moves to a current one.

GitHub makes a package private when it is first published: make
`pley-ffmpeg`, `pley-ffmpeg-windows` and `pley-ffmpeg-macos` public in
their settings, so that anyone can build the Pley image, the installers
and the Mac app.
