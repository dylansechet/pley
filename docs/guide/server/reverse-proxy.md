# Reverse proxies and HTTPS

Give Pley an address like `https://media.example.com`, so that friends and TVs
can reach it from anywhere. If only you need it, a [VPN is less
work](remote-access.md#tailscale-or-another-vpn).

## Before you start

1. Do the [security
   checklist](remote-access.md#before-you-open-pley-to-the-internet).
2. Get a name for your home. A Synology NAS and many routers give you a free one,
   under **DDNS** or **Dynamic DNS**, and keep it pointed at your home. If you own
   a domain, point a name like `media.example.com` at your home's public address,
   in the domain's DNS settings.
3. On your router, forward TCP ports 443 and 80 to the computer that runs the
   proxy.

A Cloudflare Tunnel needs a domain on Cloudflare instead of steps 2 and 3.

Some setups don't work:

- a folder of another site, like `example.com/pley`
- another sign-in page in front of Pley, which its apps can't get past
- a proxy on a rented server, unless a VPN connects it to Pley

## Set up your proxy

Replace `media.example.com` with your name. `127.0.0.1:7539` is Pley on the same
computer as the proxy. If Pley is on another computer, or the proxy runs in a
container, use the address of Pley's computer, like `192.168.1.10:7539`.

The commands for Caddy and nginx are for Linux.

<!-- tabs -->

#### Caddy

[Install Caddy](https://caddyserver.com/docs/install) if you don't have it, and add
this to its file:

```caddyfile title="/etc/caddy/Caddyfile"
media.example.com {
	reverse_proxy 127.0.0.1:7539
}
```

Run `sudo systemctl reload caddy`, or restart Caddy's container. Caddy gets the
certificate by itself.

#### nginx

Get a certificate first, for example with
`sudo certbot certonly --nginx -d media.example.com`. Then add:

```nginx title="/etc/nginx/conf.d/pley.conf"
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}

# Refuses names that aren't yours. Remove this block if nginx already has a
# default server for port 443.
server {
    listen 443 ssl default_server;
    ssl_reject_handshake on;
}

server {
    listen 443 ssl;
    http2 on;
    server_name media.example.com;

    ssl_certificate     /etc/letsencrypt/live/media.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/media.example.com/privkey.pem;

    client_max_body_size 25m;

    location / {
        proxy_pass http://127.0.0.1:7539;
        proxy_http_version 1.1;
        proxy_set_header Host $http_host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_buffering off;
        proxy_read_timeout 240s;
    }
}
```

Before nginx 1.25.1, remove `http2 on;` and write `listen 443 ssl http2;`. If
another file already has the `map` block, remove it here.

Check the file and load it:

```sh
sudo nginx -t && sudo systemctl reload nginx
```

#### Nginx Proxy Manager

If you don't have it yet, [install it](https://nginxproxymanager.com/setup/) first.

1. Open **Hosts → Proxy Hosts** and click **Add Proxy Host**.
2. Fill in the details:

   | Field | Value |
   |---|---|
   | **Domain Names** | `media.example.com` |
   | **Scheme** | `http` |
   | **Forward Hostname / IP** | The address of Pley's computer, like `192.168.1.10`. `127.0.0.1` doesn't work |
   | **Forward Port** | `7539` |
   | **Websockets Support** | On |
   | **Cache Assets** | Off |

3. For the SSL certificate, choose **Request a new Certificate**, and turn on
   **Force SSL** and **HTTP/2 Support**.
4. In the advanced settings, paste this in **Custom Nginx Configuration**:

   ```nginx
   proxy_buffering off;
   proxy_read_timeout 240s;
   ```

5. Save.

#### Traefik

For a Traefik that reads Docker labels, add this at the end of Pley's
`compose.yaml`, then run `docker compose up -d`:

```yaml title="compose.yaml"
    networks:
      - proxy
    labels:
      traefik.enable: "true"
      traefik.http.routers.pley.rule: Host(`media.example.com`)
      traefik.http.routers.pley.entrypoints: websecure
      traefik.http.routers.pley.tls.certresolver: letsencrypt
      traefik.http.services.pley.loadbalancer.server.port: "7539"

networks:
  proxy:
    external: true
```

Replace `proxy` with the network your Traefik is on, and `websecure` and
`letsencrypt` with the names of its HTTPS entry point and certificate resolver.

#### Cloudflare Tunnel

1. In Cloudflare's dashboard, open **Networking → Tunnels** and click **Create a
   tunnel**. Give it a name and click **Create Tunnel**.
2. Choose your system, and run the command it shows on the computer that runs
   Pley. Click **Continue**.
3. Open the tunnel's **Routes** tab and choose **Add route → Published
   application**.
4. Enter the subdomain `media` and your domain. As **Service URL**, enter
   `http://localhost:7539`. If the tunnel runs in Docker, use the server's address
   instead, like `http://192.168.1.10:7539`.
5. Click **Add route**.

#### Synology

1. No name yet? Get a free one, like `yourname.synology.me`, in DSM's **Control
   Panel → External Access → DDNS**.
2. In **Control Panel → Security → Certificate**, add a certificate from Let's
   Encrypt for your name.
3. Open **Control Panel → Login Portal → Advanced → Reverse Proxy** and make a
   rule. As the source, enter HTTPS, your name and port 443. As the destination,
   enter HTTP, `localhost` and port 7539.
4. On the **Custom Header** tab, choose **Create → WebSocket**.
5. In the rule's advanced settings, raise the read timeout to 240 seconds.
6. Back in **Security → Certificate → Settings**, choose that certificate for the
   rule.

<!-- /tabs -->

## Check that it works

1. On your phone, turn Wi-Fi off and open `https://media.example.com`.
2. In a Pley app, type the same address and sign in. If you're already signed in
   on an Android phone, open **Me → Switch server → Enter an address** first.
3. [Invite your friends](people.md#invite-a-friend) while you're at this
   address, so that their links work outside your home.

## What Pley needs from a proxy

If you use another proxy, set it up to:

- pass `Host` on as it came, with the port
- set `X-Forwarded-Proto` to `https`
- add the visitor's address to `X-Forwarded-For`
- send answers on at once, without buffering
- wait 4 minutes for an answer
- accept uploads of 25 MB
- pass WebSockets on
- keep the capitals in header names, for older Samsung TVs. HAProxy and Envoy
  change them unless told otherwise

## When your address has a port

With an address like `https://media.example.com:9999`, some proxies leave out
the port, and Pley's apps refuse to sign in. Nginx Proxy Manager before version
2.17 does this, and nginx with `$host` instead of `$http_host`.

1. Open Pley in a browser at the address with its port, and sign in as an
   administrator.
2. Go to **Settings → Network → Reached through a reverse proxy**.
3. Choose the **Add** button with your address. If it isn't there, type the address
   and choose **Add**.

   ![Reached through a reverse proxy, with an address to add](../../images/guide/proxy-warning.webp)

## Close Pley's own port

This is optional. It makes the proxy the only way in, but apps at home then
don't find Pley by themselves, and Pley can't
[cast](../watch/casting-and-remote.md) to Google Cast and AirPlay devices.

If the proxy runs on the same computer, outside Docker:

- With Pley in Docker, publish the port as `"127.0.0.1:7539:7539"`. With
  `network_mode: host`, add `PLEY_BIND: 127.0.0.1:7539` under `environment:` instead.
- Otherwise, set **Settings → Network → Listen on** to **Only this computer**.

If the proxy and Pley both run in Docker:

1. Find the proxy's network with `docker network ls`. Its name is often the
   proxy's folder, like `npm_default`.
2. In Pley's `compose.yaml`, delete `ports:` and the line below it.
3. Add this at the end of the file, with your network's name:

   ```yaml title="compose.yaml"
       networks:
         - proxy

   networks:
     proxy:
       name: npm_default
       external: true
   ```

4. Run `docker compose up -d`, and have the proxy forward to `http://pley:7539`.

## If it doesn't work

| What you see | What to do |
|---|---|
| It works at home but not on mobile data | Check that the name points at your public address and that your router forwards port 443 |
| The router's internet address isn't the one websites see | Your provider shares one address between customers. Use a [VPN or a tunnel](remote-access.md) |
| It works on mobile data but not at home | At home, use the server's own address, like `http://192.168.1.10:7539` |
| The app says the server calls itself an address without the port | [Add the address with its port](#when-your-address-has-a-port) |
| The app says the server calls itself `http://…` | Have the proxy set `X-Forwarded-Proto` to `https` |
| The app says the server calls itself `127.0.0.1` or `pley` | Have the proxy pass `Host` on |
| 502 Bad Gateway | The proxy can't reach Pley. Check the address and port it forwards to |
| 504, or a cast that fails to start | Raise the proxy's read timeout to 240 seconds |
