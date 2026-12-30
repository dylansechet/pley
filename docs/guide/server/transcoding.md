# Use your graphics card

When a device [can't play a video as it
is](../watch/playback.md#see-how-a-video-plays), Pley converts it. A graphics
card, or the graphics built into the processor, does that many times faster.

## Check that it's used

Pley uses your graphics card by itself once the driver is installed. You need to
be an administrator to check.

1. Open **Settings → Transcoder** and find **Detected encoders**. Names with
   `nvenc`, `qsv`, `amf`, `vaapi`, `videotoolbox` or `rkmpp` use your graphics
   card. `libx264` and `libx265` use the processor.

   ![Pley's Transcoder settings](../../images/guide/transcoder.webp)

2. Play a video and choose a lower quality in the player.
3. Open **Settings → Dashboard**. Under **Transcoder**, the job says what does
   the work: **GPU**, **CPU**, or **Hybrid** for both. A **Speed** of 1.0× or
   more keeps up with the video.

## Set up your graphics card

| Where Pley runs | What to do |
|---|---|
| Windows | Install the driver from Intel, AMD or NVIDIA |
| Mac with Apple silicon | Nothing |
| Docker | [Give the container the graphics card](../install/docker.md#graphics-card) |
| Unraid | [Add the graphics card to the template](../install/unraid.md#graphics-card) |
| Synology with Intel graphics | [Install **SynoCli Video Drivers**](../install/synology.md#install), then [install Pley again](../install/synology.md#if-it-doesnt-work) if it was there first |
| Linux | [Install the driver](../install/linux.md#graphics-card) |
| Rockchip board | [Add its devices](#rockchip) |
| Raspberry Pi and other ARM boards | Nothing. The processor converts video |

Then [restart Pley](../reference/data-folder.md#stop-start-or-restart-pley), and
leave **Hardware acceleration** on **Automatic**.

If you have several Intel or AMD graphics cards on Linux, choose one with
[`PLEY_VAAPI_DEVICE`](../reference/configuration.md).

### Rockchip

An RK3588, RK3568 or similar chip works if `ls /dev/mpp_service` finds the
device. For Docker, add this to Pley in `compose.yaml` and run
`docker compose up -d`:

```yaml title="compose.yaml"
    devices:
      - /dev/dri:/dev/dri
      - /dev/mpp_service:/dev/mpp_service
      - /dev/rga:/dev/rga
      - /dev/dma_heap:/dev/dma_heap
    security_opt:
      - systempaths=unconfined
      - apparmor=unconfined
```

With `docker run`, pass each one with `--device` or `--security-opt`. Leave out
the `apparmor` line if `docker info` doesn't list `apparmor`. Never set `PUID` to
0 with these options.

The processor still turns HDR into SDR. The
[Docker](../../../deploy/docker/README.md#rockchips-mali-gpu) and
[Linux](../../../deploy/linux/README.md#hardware-transcoding) notes say how the
Mali GPU can do it, and the risk.

## HDR to SDR

Pley turns HDR into normal colors (SDR) when the screen or the app can't show
it. Leave **HDR tone mapping** on **Automatic**.

- If the page says **No tone mapper works here**, and you have Intel or AMD
  graphics on Linux, install `mesa-vulkan-drivers`.
- If only Dolby Vision looks green or purple on Linux, install
  [jellyfin-ffmpeg](https://github.com/jellyfin/jellyfin-ffmpeg/releases) and
  give its path in the [configuration
  file](../reference/configuration.md#ffmpeg-and-the-transcoder).

A converted video is always SDR in a browser. In the apps it stays HDR on an HDR
screen, unless your graphics card can't make 10-bit HEVC.

## Limit how much Pley converts

In **Settings → Transcoder**, under **Load**:

- **Max simultaneous video transcodes** and **Max simultaneous total
  transcodes** are 4 by default. Past the limit, a video doesn't start. For more
  than 8, also raise `transcoder_max_jobs` and `PLEY_TRANSCODER_MAX_HW_JOBS`
  ([Configuration](../reference/configuration.md#ffmpeg-and-the-transcoder)).
- **Allow video transcoding:** turn it off on a weak computer. Videos that a
  device can't play then don't start.

If another computer has a better graphics card, [it can convert for
Pley](../reference/configuration.md#convert-on-another-computer).

## If it doesn't work

| What you see | What to do |
|---|---|
| Only `libx264` and `libx265`, in Docker | `docker exec pley ls /dev/dri` should list `renderD128`. For NVIDIA, `docker exec pley nvidia-smi` should show the card |
| Only `libx264` and `libx265`, on Windows | Update the driver. Then run Pley's installer again and turn off **Let the service write only in its data folder (recommended)** |
| Only `libx264` and `libx265`, on Linux with Intel or AMD | Add `SupplementaryGroups=render video`, as in [Linux](../install/linux.md#graphics-card) |
| The same, with NVIDIA | Run `sudo sh -c 'echo nvidia-uvm > /etc/modules-load.d/nvidia-uvm.conf'` and restart the computer |
| The log says `can't use the GPU` | Run the `chmod` command it gives, on the computer itself |
| **CPU** on the Dashboard, though a graphics card is detected | Turn on **Hardware decoding**, and set **Hardware acceleration** to **Automatic** |
| `vaapi` but no `qsv` in Docker, with older Intel graphics | Nothing. VAAPI uses the same video engine |
