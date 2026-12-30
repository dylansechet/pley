# Watch Pley away from home

Reach your movies from a hotel, a friend's house or your phone's mobile data.
Pick one of these:

| Option | Best for | You need |
|---|---|---|
| [Tailscale or another VPN](#tailscale-or-another-vpn) | You and your household, on phones and computers | An app on each device |
| [Reverse proxy](#reverse-proxy) | Friends, and TVs away from home | A domain name, and a port open on your router |
| [Cloudflare Tunnel](#cloudflare-tunnel) | Homes where you can't open a port | A domain on Cloudflare |

If it's only for your household, choose Tailscale. It takes the least work and keeps
your server off the internet.

> [!WARNING]
> Never forward Pley's own port, 7539, on your router. Strangers could read your
> password as it travels over the internet.

## Tailscale or another VPN

A VPN connects your devices as if they were all at home. These steps are for
Tailscale.

1. Install [Tailscale](https://tailscale.com/download) on the computer that runs
   Pley, and on each phone or computer you watch on. Sign in to the same account
   everywhere.
2. Let those devices reach Pley:
   - **Windows:** run Pley's installer again. On the **Network** page, choose
     **Every network, those that come later too**. On the **Windows Firewall**
     page, choose **Any address, through a VPN such as Tailscale too**.
   - **Docker, Unraid or Synology's Container Manager:** do nothing, if you
     published the port as `7539:7539`.
   - **Other systems:** in Pley, open **Settings → Network** and set **Listen
     on** to **Every network**.

   ![Listen on, in Pley's network settings](../../images/guide/listen-on.webp)

3. If the computer has a firewall, allow TCP port 7539, as on
   [Linux](../install/linux.md#firewall) or
   [Synology](../install/synology.md#firewall).
4. Find the server's address in the Tailscale app. It starts with `100.`.
5. On your phone, turn Tailscale on. In the Pley app, open **Me → Switch server →
   Enter an address**, type that address, like `100.64.0.10`, and tap
   **Connect**. Then tap **Continue in browser** and sign in. In a browser, open
   `http://100.64.0.10:7539`.

The address works at home too, while Tailscale is on. To go back to your home
address, choose **Switch server** again, pick your server and tap **Continue in
browser**.

The VPN encrypts the connection, even if your browser says it isn't secure.

If your TV can't run the VPN's app, use one of the other options.

## Reverse proxy

A reverse proxy is a program that gives Pley an address like
`https://media.example.com`, open from anywhere.

1. Go through [the checklist](#before-you-open-pley-to-the-internet).
2. [Set up the domain, your router and the proxy](reverse-proxy.md). If Pley runs
   on Windows, a [Cloudflare Tunnel](#cloudflare-tunnel) is easier.

## Cloudflare Tunnel

A small program on your server connects to Cloudflare, which gives you the
`https://` address. Your router stays closed. It has two limits:

- Cloudflare's
  [terms](https://www.cloudflare.com/service-specific-terms-application-services/)
  let it restrict you if you send video without one of its paid video services.
- [Casting](../watch/casting-and-remote.md) can fail when a video is slow to
  start.

Go through [the checklist](#before-you-open-pley-to-the-internet) first. The
steps are in the **Cloudflare Tunnel** tab of [Set up your
proxy](reverse-proxy.md#set-up-your-proxy).

## Before you open Pley to the internet

Do this before you set up a reverse proxy or a tunnel. A VPN doesn't need it.

1. Create your administrator account while only your home can reach the server.
2. Turn on [two-step sign-in](../watch/your-account.md#turn-on-two-step-sign-in)
   for every administrator. You can also [require it of
   everyone](people.md#require-two-step-sign-in).
3. In **Settings → Network**, turn off **Plex-compatible API** and
   **Jellyfin-compatible API** if no tool or app of yours uses them. If one has
   a port of its own, keep that port closed on your router.
4. Give Pley your media folders read-only where you can, with `:ro` in Docker.
5. [Update Pley](../install/updating.md) regularly. Only the latest release gets
   security fixes, and Pley doesn't tell you when there is one.

## Quality away from home

On **Automatic**, Pley lowers the quality to what your home's upload speed
allows. [Your graphics card](transcoding.md) lets it do that for several people
at once.

You can't set a limit for everyone. Each person [chooses their own
quality](../watch/playback.md#choose-the-quality).

## If it doesn't work

- **The app says the connection isn't encrypted.** You typed an `http://`
  address that is on the internet. Use the `https://` one, or the VPN's.
- **Nothing answers over the VPN.** Check that it's on at both ends, then steps
  2 and 3.
