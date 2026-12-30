# Back up and restore Pley

Pley backs up its database every day, but on the same disk. Copy its data folder
to another disk yourself, in case that one fails.

## What Pley backs up by itself

Pley keeps the three newest copies of its database in the `backups` folder of
its [data folder](../reference/data-folder.md#where-everything-is). They have
your accounts, watch history, lists, libraries and settings, but not `secret.key`,
`pley.toml`, pictures, added subtitles or recordings. Copy one elsewhere to keep it
longer.

To make a copy right away, open **Settings → Dashboard → Storage** and choose
**Back up now** beside **Database backups**.

![Storage on the Dashboard, with the database backups](../../images/guide/backups.webp)

## Copy the data folder

Do this regularly, and before you move Pley.

1. [Stop Pley](../reference/data-folder.md#stop-start-or-restart-pley). A copy
   made while it runs may be broken.
2. Copy the whole [data folder](../reference/data-folder.md#where-everything-is)
   to another disk.
3. Start Pley.

> [!IMPORTANT]
> Check that your copy has `secret.key`, and keep it private. Without that file,
> everyone with two-step sign-in needs a recovery code.

You can leave out `cache`, `transcode` and `logs`, which Pley makes again, and
`media`, whose seek previews can take days to make again. On Linux and with Docker,
this command does that and puts the rest in one file. Replace `/srv/pley` with your
data folder:

```sh
sudo tar -czf pley-backup.tar.gz --exclude=./cache --exclude=./transcode \
  --exclude=./logs --exclude=./media -C /srv/pley .
```

To leave out your Live TV recordings too, add `--exclude=./recordings`.

On Unraid, the Appdata Backup plugin can copy the folder on a schedule.

## Restore a backup

This replaces the whole database, so you lose what happened since the backup.
Use the version of Pley that made it, or a newer one.

If the whole data folder is gone, [put your own copy back](move.md) instead.

1. [Stop Pley](../reference/data-folder.md#stop-start-or-restart-pley).
2. Run the commands for your system. Replace the folder with your data folder,
   and `pley-2026-01-31-0412.db` with the name of your backup.
3. Start Pley.

<!-- tabs -->

#### Linux, Docker, NAS or Mac

On Linux, Docker and Synology (over [SSH](../install/synology.md#use-ssh)), run
`sudo -i` first. On a Mac, type the folder as
`~/Library/Application\ Support/pley`.

```sh
cd /srv/pley
cp -p backups/pley-2026-01-31-0412.db restored.db &&
  mkdir database-before-restore &&
  mv pley.db* database-before-restore/ &&
  mv restored.db pley.db
```

#### Windows

For a service, open PowerShell as an administrator. If Pley runs in the
notification area, the folder is `$env:LOCALAPPDATA\pley`.

```powershell
cd C:\ProgramData\pley
$backup = "backups\pley-2026-01-31-0412.db"
if (Test-Path $backup) {
  mkdir database-before-restore -ErrorAction Stop
  Move-Item pley.db* database-before-restore
  Copy-Item $backup pley.db
} else { "There is no $backup" }
```

<!-- /tabs -->

Some apps may ask you to sign in again. Once everything works, delete
`database-before-restore`.

## If it doesn't work

| What you see | What to do |
|---|---|
| Pley doesn't start | The backup may come from a newer version. Install that version, or restore an older backup |
| Pley asks for a setup code | It found no database. Stop it, and check that `pley.db` is in its data folder |
| **The database is damaged** | Restore the newest backup. Pley makes no daily copies until you do |
