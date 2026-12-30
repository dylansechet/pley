# Install Pley on Unraid

Add Pley from the **Apps** tab and point it at your media share. You need Unraid
6.12 or newer, with Docker turned on.

## Install

1. Open the **Apps** tab, search for **Pley** and install it.
2. Set **Media** to the share with your movies, like `/mnt/user/media`. If your
   shows are in another share, [add it too](#add-another-media-share). The other
   settings work as they are.
3. Click **Apply** and wait until Unraid has started Pley.
4. In the **Docker** tab, click Pley's icon and choose **Logs**. Near the end,
   after `setup?code=`, is your setup code, like `ABCD-EFGH`. Write it down.
5. Click the icon again and choose **WebUI**.
6. [Make your account](../quick-start.md#2-make-your-account) with that code, and
   add your movies. In Pley, your share is `/media`.

<details>
<summary>If you don't have the Apps tab</summary>

It comes from the Community Applications plugin. To install Pley without it:

1. Open Unraid's terminal (the `>_` icon at the top right) and paste:

   ```sh
   wget -O /boot/config/plugins/dockerMan/templates-user/my-Pley.xml \
     https://raw.githubusercontent.com/pley-media-server/pley/master/deploy/unraid/pley.xml
   ```

2. Go to **Docker → Add Container**, and under **Template** choose **Pley**.
3. Go on with step 2 of the install.

</details>

## Let the apps find Pley

In the Pley apps, choose **Enter an address** and type your server's address.

For the apps to find Pley by themselves, edit the container and set **Network
Type** to **Host**. This also lets you
[turn on Google Cast and AirPlay](../watch/casting-and-remote.md#turn-on-google-cast-and-airplay).
**br0** works too, and gives Pley an address of its own.

## Add another media share

1. In the **Docker** tab, click Pley's icon and choose **Edit**.
2. Click **Add another Path, Port, Variable, Label or Device**.
3. Set **Config Type** to **Path**, **Container Path** to `/media2`, **Host Path**
   to the share and **Access Mode** to **Read Only**.
4. Click **Add**, then **Apply**.

In Pley, the share is `/media2`.

## Graphics card

A graphics card, or the graphics built into the processor, converts video much
faster. In the **Docker** tab, click Pley's icon and choose **Edit**, then:

<!-- tabs -->

#### Intel or AMD

1. Click **Add another Path, Port, Variable, Label or Device**.
2. Set **Config Type** to **Device**, **Name** to `GPU` and **Value** to
   `/dev/dri`.
3. Click **Add**, then **Apply**.

Intel graphics work from the 5th generation on.

#### NVIDIA

1. Install the **Nvidia Driver** plugin from **Apps**, and restart Unraid if its
   page asks for it.
2. Copy the card's UUID (`GPU-…`) from **Settings → Nvidia Driver**, and paste it
   in **NVIDIA GPU** in the template.
3. Turn on **Advanced View** at the top right, and add `--runtime=nvidia` to the
   end of **Extra Parameters**.
4. Click **Apply**.

<!-- /tabs -->

Then [check that Pley uses the card](../server/transcoding.md#check-that-its-used).

## Live TV recordings

Recordings go in appdata, which is often on a small disk. An hour of HD takes
about 8 GB. To keep them on a share:

1. In the template, set **Recordings** to a folder outside your media, like
   `/mnt/user/recordings`, and click **Apply**.
2. In Pley, open **Settings → Live TV → Recording** and turn on **Record Live TV**.
   Set **Recordings folder** to `/recordings` and choose **Save**.
3. In the share's settings, set **Minimum free space** to more than a long
   recording takes, like 50 GB. Unraid then moves on to another disk before one is
   full.

## Update

In the **Docker** tab, click **Check for Updates**, then **apply update** beside
Pley. Your data stays.

## Uninstall

In the **Docker** tab, click Pley's icon and choose **Remove**. To delete your
accounts, libraries, watch history and Live TV recordings too, delete
`/mnt/user/appdata/pley`. Your movies stay.

## If it doesn't work

- **A library stays empty.** Pley opens your share as Unraid's user `nobody`, who
  needs access to it. **Tools → New Permissions** resets a share to Unraid's
  defaults.
- **`unknown or invalid runtime name: nvidia`.** Install the Nvidia Driver plugin,
  or remove `--runtime=nvidia` from **Extra Parameters**.
- **`error gathering device information` for `/dev/dri`.** The server has no Intel
  or AMD graphics. Remove the device from the template.
- **The log says `can't use the GPU`.** Run the `chmod` command it gives in Unraid's
  terminal, then restart Pley.
