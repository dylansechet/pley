# Control Pley from Home Assistant

See what plays on each TV and app, control it, and dim the lights when a movie
starts. You need Home Assistant 2026.9 or newer and any Pley account.

## Install it

<!-- tabs -->

#### HACS

1. In HACS, open the menu and choose **Custom repositories**.
2. Add `https://github.com/pley-media-server/pley-homeassistant` with the type
   **Integration**.
3. Open **Pley** in HACS and download it.
4. Restart Home Assistant.

#### By hand

1. Download `pley.zip` from the [latest
   release](https://github.com/pley-media-server/pley-homeassistant/releases/latest).
2. Unzip it into `custom_components/pley` in Home Assistant's configuration
   folder.
3. Restart Home Assistant.

<!-- /tabs -->

## Add your server

1. In Home Assistant, open **Settings → Devices & services → Add integration**
   and choose **Pley**.
2. Type the address you open Pley at, like `192.168.1.10` or
   `https://media.example.com`. Outside your network, it has to start with
   `https://`.
3. Home Assistant shows a code and an address. Open the address on your phone or
   computer, and sign in to Pley as the person whose devices you want to
   control.
4. Enter the code and allow **Pley for Home Assistant**.

With an administrator's account, Home Assistant also sees what everyone else
plays, and can stop it.

To disconnect it, delete the entry in Home Assistant.

## Choose the devices

TVs are ready to use. Phones, tablets, computers and browsers are there too, but
turned off: enable the ones you want on their device pages.

## Dim the lights when a movie starts

Paste this into the automation editor with **Edit in YAML**, and put in your own
entities:

```yaml
alias: Dim the lights for a movie
triggers:
  - trigger: state
    entity_id: media_player.living_room_tv
    to: playing
conditions:
  - condition: state
    entity_id: media_player.living_room_tv
    attribute: media_content_type
    state: movie
actions:
  - action: light.turn_on
    target:
      entity_id: light.living_room
    data:
      brightness_pct: 20
```

## Start something on a TV

Open Pley on the TV, then pick a title in Home Assistant's media browser. In an
automation, use `media_player.play_media`:

```yaml
action: media_player.play_media
target:
  entity_id: media_player.living_room_tv
data:
  media_content_type: movie
  media_content_id: pley://item/42
```

The number is in the address of the title's page in Pley, like `/item/42`.

| Id | Plays |
|---|---|
| `pley://item/42` | A movie, episode, track, album or artist, or a show's next episode |
| `pley://playlist/5` | A playlist |
| `pley://channel/7` | A Live TV channel. Its number is the last one in the address |

<details>
<summary>More options for the action</summary>

Add `extra` under `data`, with any of these:

| Key | Value |
|---|---|
| `start_ms` | Where a title starts, in milliseconds |
| `shuffle` | `true` shuffles a playlist, an album or an artist |
| `audio_index` | The audio track, by its stream index in the file |
| `subtitle_index` | The subtitles, by stream index, or `-1` for none |

</details>

## Limits

Home Assistant can't turn a TV on, open its Pley app, play in a browser, change
quality, audio or subtitles, or seek in Live TV.

## If it doesn't work

- **A device doesn't show up.** Look for it in **Settings → Devices & services →
  Pley**: it may be disabled. A TV appears once its Pley app has been opened.
- **Home Assistant asks you to sign in again.** The password changed, or someone
  signed it out in Pley. Sign in as the same person.
- **"The server answers as a different address."** Your reverse proxy [has to
  pass on the `Host`
  header](../server/reverse-proxy.md#what-pley-needs-from-a-proxy).
- **The server has a new address.** Choose **Reconfigure** in the integration's
  menu.
- **Home Assistant says the server is too old.** [Update
  Pley](../install/updating.md).
