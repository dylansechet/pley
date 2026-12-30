# Can't connect or sign in

Get back in when a sign-in is refused or an app can't find your server.

## You forgot your password

Ask the person who runs your server. They can type a **New password** for you in
**Settings → Users**.

If you run the server and nobody else is an administrator,
[reset it with a command](#reset-the-administrators-password).

## The code on the TV isn't accepted

- Codes last 10 minutes. Ask the TV for a new one.
- Put your phone on the same Wi-Fi as the TV, and type the address the TV shows.
  It ends in `/link`.

## Pley says "too many attempts", or a PIN is locked

After 5 wrong passwords, codes or PINs, you have to wait up to 15 minutes.
Restarting the server ends the wait.

If a PIN stays locked, its owner can set a new one in **Account**. So can an
administrator, in **Settings → Users → Profile PIN**.

## You lost the phone with your authenticator app

1. When Pley asks for the code, choose **Use a recovery code** and type one you
   saved. Each works once.
2. Without one, ask the person who runs your server. In **Settings → Users**, they
   click your name, then **Turn off** beside **Two-step sign-in**.

If you're the only administrator,
[reset your password](#reset-the-administrators-password). That turns off two-step
sign-in too.

## An invitation link doesn't work

If Pley says **This invitation can't be used** and you've made your account, choose
**Go to sign in**. If not, ask for a new one.

A link that starts with a home address, like `http://192.168.1.10:7539`, works
only in that home. The person who sent it has to open Pley at its public address
and choose **Copy link** there, in **Settings → Invitations**.

## A Jellyfin app won't sign in

With two-step sign-in,
[use a token instead of your password](../apps/jellyfin-apps.md#with-two-step-sign-in).

## The app doesn't find the server

Type [your server's address](../quick-start.md#find-the-servers-address) in the
app, like `192.168.1.10`. If your server uses another port than 7539, add it, like
`192.168.1.10:8000`.

If that fails, open `http://192.168.1.10:7539`, with your address, in a browser on
your phone:

| What happens | What to do |
|---|---|
| Pley opens | Look for a typo in the app, and leave out `http://` |
| It opens only on the server's computer | [Open Pley to your network](#only-the-servers-own-computer-can-open-pley) |
| It doesn't open anywhere | [Start Pley](../reference/data-folder.md#stop-start-or-restart-pley) |

- **On guest Wi-Fi:** switch to your home Wi-Fi.
- **The server is in another home:** type its `https://` address. If it has none, the
  person who runs it [sets one up](../server/remote-access.md) first.
- **Pley isn't allowed on your home network:** allow it in Android's settings, in
  Pley's permissions.

## Only the server's own computer can open Pley

1. On that computer, open **Settings → Network** in Pley. Set **Listen on** to
   **Every network** and save.
2. On Windows, open Windows **Settings → Network & internet**, then your
   connection's properties. Choose **Private network**.
3. Anywhere else, let Pley through the firewall on
   [Linux](../install/linux.md#firewall), a
   [Mac](../install/macos.md#if-it-doesnt-work) or
   [Synology](../install/synology.md#firewall).

On Unraid, and in Synology's Container Manager, skip step 1. In Docker, skip it too
and run `docker ps`. If it shows `127.0.0.1:7539`, delete `127.0.0.1:` before the
port in `compose.yaml`, then run `docker compose up -d`.

## Sign-in fails through your domain

Pley works in a browser, but an app shows one of these:

| Message | What to do |
|---|---|
| **this server calls itself…** or **it proves itself as…** | [Fix the proxy](../server/reverse-proxy.md#if-it-doesnt-work). If only the port is missing, [add the address in Pley](../server/reverse-proxy.md#when-your-address-has-a-port) |
| **this server's address isn't on your network and its connection isn't encrypted** | Use its `https://` address, or [a VPN](../server/remote-access.md) |
| **Something answers at…, but it isn't Pley.** | Check the port, and where your proxy sends that name |
| **another device answers there** | If you set your server up again, forget it in the app and connect again |

## Reset the administrator's password

Run this on the server's computer while Pley runs. Type your username instead of
`<user>`.

<!-- tabs -->

#### Windows

Right-click the Start button, choose **Terminal (Admin)** or **Windows PowerShell
(Admin)**, then run:

```powershell
& "C:\Program Files\pley-server\pley.exe" --data-dir C:\ProgramData\pley reset-password <user>
```

If Pley has an icon in the notification area, use a normal PowerShell window and
leave out `--data-dir` and the folder after it.

#### Mac

With PleyServer:

```sh
/Applications/PleyServer.app/Contents/MacOS/pley reset-password <user>
```

With Homebrew:

```sh
pley reset-password <user>
```

#### Synology

With the package, connect [over SSH](../install/synology.md#use-ssh) and run:

```sh
sudo -u pley /var/packages/pley/target/bin/pley --data-dir /var/packages/pley/var reset-password <user>
```

In Container Manager, use Docker's command with `sudo` in front.

#### Unraid

In the **Docker** tab, click Pley's icon, choose **Console** and run:

```sh
pley reset-password <user>
```

#### Docker

```sh
docker exec -it pley pley reset-password <user>
```

#### Linux

```sh
sudo -u pley /usr/local/bin/pley --data-dir /var/lib/pley reset-password <user>
```

If you start Pley by hand, run `./pley reset-password <user>` in its folder.

<!-- /tabs -->

Type the new password twice, 8 characters or more. Nothing shows while you type.
It worked if the answer starts with `password updated for`.

If it says `created user`, the username or the
[data folder](../reference/data-folder.md#where-everything-is) was wrong. Try again,
then delete the extra account in **Settings → Users**.

The command also turns off your two-step sign-in and signs out your devices and
apps.

## Pley asks for a setup code

- **Windows or Mac, with Pley's icon:** choose **Open Pley** in its menu. It fills
  in the code.
- **Synology:** stop Pley in Package Center and run it again. It shows a link.
- **Anywhere else:** open the last link with `/setup?code=` in
  [Pley's log](../reference/data-folder.md#where-everything-is). In Docker, that's
  `docker logs pley`.

> [!WARNING]
> If you set Pley up before, don't make a new account. Stop Pley and check that its
> data folder or Docker volume is there. It started with an empty one.

## "Port is already allocated"

Another program uses that port.

- **For 32400 or 8096**, that's usually Plex or Jellyfin. Take the port out of
  `compose.yaml`. Tools and apps can use 7539 instead.
- **For 7539**, [use another port](../install/docker.md#network).
