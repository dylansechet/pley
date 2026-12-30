# Move Pley to another computer

Take Pley to a new computer or NAS with its accounts, watch history, lists and
settings. You copy one folder, then tell Pley where your movies are.

1. Put your media on the new computer, or connect its drive or share. In Docker,
   mount it at the same paths as before.
2. **Only from Windows to another system:** on the old computer, open **Settings
   → Server → Library scanning**. Note the **Periodic scan interval**, set it to
   0 and choose **Save**. Otherwise a scan can remove every title before step 8.
3. On the old computer, stop Pley and [copy its data
   folder](backups.md#copy-the-data-folder). Leave this Pley stopped: apps can't
   tell the two apart.
4. [Install Pley](../quick-start.md) on the new computer with your copy:
   - **Windows:** on the installer's **Data folder** page, tick **Copy the data of the
     Pley I used until now, from this folder:** and choose your copy.
   - **Other systems:** [stop
     Pley](../reference/data-folder.md#stop-start-or-restart-pley) before you
     create an account. Empty its data folder and put your copy there, for
     example with `sudo tar -xzf pley-backup.tar.gz -C /srv/pley`.
5. Give the files to the user that Pley runs as. Windows and Mac don't need
   this.
   - **Linux:** `sudo chown -R pley: /var/lib/pley`
   - **Docker:** `sudo chown -R 1000:1000 /srv/pley`, with your `PUID` and
     `PGID` (`99:100` on Unraid)
   - **Synology, the package:** `sudo chown -R pley /var/packages/pley/var/`
   - **Synology, Container Manager:**
     `sudo chown -R 1026:100 /volume1/docker/pley/config`, with your `PUID` and
     `PGID`
6. If the copy has a `pley.toml`, correct the paths and addresses of the old
   computer in it.
7. Start Pley and sign in as before.
8. If your media is at another path, open **Settings → Libraries**. For each
   library, choose **More actions → Edit**, replace the old folders with the new
   ones, and only then choose **Save changes**.
9. If you did step 2, set the interval back.

> [!WARNING]
> Don't delete a library to add it again. That deletes its watch history.

If the server's address changed, connect each app to the new one.

## If it doesn't work

| What you see | What to do |
|---|---|
| Pley asks for a setup code | It found no database. Stop it, and check that `pley.db` is directly in its data folder |
| Titles are missing | Pley can't open the folders. [Check them](../troubleshooting/library.md) |
| An app says another device answers at the address | Copy `secret.key` and `server-id` from the old data folder and restart Pley, or sign in again |
