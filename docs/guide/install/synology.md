# Install Pley on Synology

Run Pley on your NAS, next to your movies. **Control Panel → Info Center** shows
which of these you have:

| Your NAS | Use |
|---|---|
| Intel or AMD processor, DSM 7.1 or newer | The package |
| 64-bit ARM processor, DSM 7.2 or newer | Container Manager |

You need a DSM administrator account.

## Install

<!-- tabs -->

#### Package

1. In Package Center, open **Settings → Package Sources → Add**. The name is
   `SynoCommunity` and the location `https://packages.synocommunity.com`.
2. Under **Community**, install **FFmpeg 8** and accept DSM's warning. If your NAS
   has Intel graphics, like the DS920+ and DS224+, install **SynoCli Video
   Drivers** too, so that they convert video.
3. Download the Synology package from the
   [download page](https://pley.media/download).
4. In Package Center, choose **Manual Install** and pick the file. Accept the
   warning, and keep **Run after installation** ticked.
5. Copy the setup link that Package Center shows. If you lose it, stop Pley in
   Package Center and run it again.
6. In **Control Panel → Shared Folder**, edit the folder with your movies. Under
   **Permissions**, choose **System internal user**, give `pley` **Read only** and
   save. Do this for each media folder.
7. Open the link, then
   [make your account and add your movies](../quick-start.md#2-make-your-account).
   Your folders are under `/volume1`, like `/volume1/video/movies`.

To open Pley later, use its icon in DSM.

#### Container Manager

1. Install **Container Manager** from Package Center.
2. In File Station, open the `docker` shared folder. Make a folder `pley`, and in
   it a folder `config`.
3. [Connect over SSH](#use-ssh) and run `id`. Note the numbers after `uid=` and
   `gid=`. They're your user and group, which must be able to read your media.
4. In Container Manager, choose **Project → Create**. Name it `pley`, set its path
   to `/docker/pley`, choose **Create docker-compose.yml** and paste:

   ```yaml title="docker-compose.yml"
   services:
     pley:
       image: ghcr.io/pley-media-server/pley:latest
       container_name: pley
       restart: unless-stopped
       stop_grace_period: 30s
       shm_size: 2gb
       environment:
         PUID: 1026
         PGID: 100
       ports:
         - "7539:7539"
       volumes:
         - /volume1/docker/pley/config:/config
         - /volume1/video:/media:ro
   ```

5. Put your two numbers in `PUID` and `PGID`, and your media folder instead of
   `/volume1/video`. Then finish the steps to start the project.
6. In the container's log, find the setup link. Replace `localhost` in it with
   your NAS's address and open it.
7. [Make your account and add your movies](../quick-start.md#2-make-your-account).
   Your folders are under `/media`, like `/media/movies`.

The Pley apps can't find a container by themselves, so type the NAS's address in
them.

<!-- /tabs -->

## Firewall

If DSM's firewall is on, add a rule in **Control Panel → Security → Firewall → Edit
Rules**:

- **Package**: choose **Select from a list of built-in applications** and tick
  **Pley**.
- **Container Manager**: allow TCP port 7539.

[Google Cast and AirPlay](../watch/casting-and-remote.md#turn-on-google-cast-and-airplay)
need more open ports.

## Use SSH

A few tasks need a command on the NAS.

1. Turn on SSH in **Control Panel → Terminal & SNMP**.
2. In a terminal on your computer, run `ssh your-name@192.168.1.10`, with the name
   of a DSM administrator and your NAS's address.
3. Type that account's password. Commands that start with `sudo` ask for it again.

## Update

- **Package**: download the new package and install it with **Manual Install**.
- **Container Manager**: [connect over SSH](#use-ssh) and run:

  ```sh
  cd /volume1/docker/pley && sudo docker compose pull && sudo docker compose up -d
  ```

Your data stays.

## Uninstall

- **Package**: choose **Uninstall** in Package Center. DSM asks whether to keep
  Pley's data, Live TV recordings included, or delete it.
- **Container Manager**: stop and delete the project. To delete your accounts,
  libraries, watch history and Live TV recordings too, delete the folder
  `docker/pley`.

Your movies stay.

## If it doesn't work

- **The setup link doesn't open.** Let Pley through [DSM's firewall](#firewall).
- **"Pley needs FFmpeg" when you install the package.** Install **FFmpeg 8** from
  SynoCommunity, then Pley again.
- **A library stays empty.** With the package, give `pley` **Read only** on the
  shared folder, as in step 6. With Container Manager, check that the user in
  `PUID` can read it.
- **Settings → Transcoder lists only `libx264` and `libx265`.** Pley isn't using
  the graphics. Check that the NAS has Intel graphics (Ryzen and Xeon models
  don't) and that **SynoCli Video Drivers** is running. Then uninstall Pley, keep
  its data, and install it again.
- **4K HDR stutters when Pley converts it.** Most NAS graphics are too slow for it.
  Watch on a TV that shows HDR, choose a lower quality, or keep a 1080p version
  too.
