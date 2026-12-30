# Use Tautulli with Pley

See what's playing on Pley, with a history and statistics, in Tautulli. Its
setup asks for a plex.tv account, so you edit its `config.ini` instead. You need
to be an administrator.

If Tautulli already watches Plex, install a second one for Pley. Each follows one
server.

History starts the day you connect it. Tautulli shows everyone as one user,
**Local**, and can't stop a stream or show Live TV. To see who watches what, use
Pley's [dashboard](../server/monitoring.md).

## Make a token

1. In Pley, [make a token](../integrations.md#make-a-token) with **See
   everyone's activity**. Under **Only from**, tick **This computer and home
   network**.
2. Open `http://192.168.1.10:7539/identity` in a browser, with your server's
   address. Copy the value of `machineIdentifier`, without the quotes.

> [!WARNING]
> Don't leave **Only from** empty. Tautulli sends the token to plex.tv each time
> it starts, and with **Only from** set it works only in your home.

## Edit config.ini

1. Start Tautulli once, then open its data folder (`/config` in Docker).
2. In `logs/tautulli.log`, find **Setup wizard login**. Note the user name and
   password on the next line.
3. Stop Tautulli, or it overwrites your changes.
4. In `config.ini`, find these lines and change them:

<!-- tabs -->

#### On your network

```ini title="config.ini"
[General]
first_run_complete = 1

[PMS]
pms_ip = 192.168.1.10
pms_port = 7539
pms_identifier = YOUR_MACHINE_IDENTIFIER
pms_token = YOUR_TOKEN
```

#### Through HTTPS

```ini title="config.ini"
[General]
first_run_complete = 1

[PMS]
pms_ip = media.example.com
pms_port = 443
pms_ssl = 1
pms_url_manual = 1
pms_identifier = YOUR_MACHINE_IDENTIFIER
pms_token = YOUR_TOKEN
```

<!-- /tabs -->

## Start Tautulli

1. Start Tautulli, open it on port 8181 and sign in with the login from its log.
2. Change the password in its settings, under **Web Interface**.
3. Play something in Pley. It appears on Tautulli's home page.

## If it doesn't work

- **"Your Plex.tv token is no longer valid."** Ignore it, on every page. Don't
  fetch a new token: it would replace Pley's.
- **The setup wizard comes back.** Stop Tautulli and check that
  `first_run_complete` is 1, and that no section is in the file twice.
- **Tautulli can't connect.** Check `pms_ip` and `pms_port`. In Docker, use the
  server's address, because `127.0.0.1` is the container itself. Then check the
  token's **Only from**.
- **Only your own plays show up.** The token lacks **See everyone's activity**.
