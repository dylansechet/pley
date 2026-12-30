# Contribute to Pley

Pley is free and open source. Report a bug, correct a translation or change the code,
all on [GitHub](https://github.com/pley-media-server/pley). You need an account there.

## Report a bug

1. Look for it in [Troubleshooting](../troubleshooting.md) and in the
   [open issues](https://github.com/pley-media-server/pley/issues).
2. If you run the server, [make a report](../troubleshooting.md#ask-for-help).
3. Open an issue. Say what you did, what happened and what you expected, on which
   device, and with which versions of the app and the server.

## Report a security problem

Don't open an issue for it. In the repository's **Security** tab on GitHub, choose
**Report a vulnerability**. Only Pley's maintainers can read what you write there.

## Correct a translation

Pley is in English, French, Spanish, German, Polish, Turkish, Simplified and
Traditional Chinese, Japanese and Korean. You can do all of this in the browser.

1. Open the folder of the app where you saw the words:

   | App | Folder |
   |---|---|
   | Web | `apps/web/src/i18n/locales` |
   | Desktop | `apps/desktop/src/locales` |
   | Server | `apps/server/locales` |
   | Android | `values-` and the language, like `values-fr`, under `apps/android` |
   | Samsung TV | `packages/tv/src/i18n/locales` |
   | Samsung TV, **Pley (native)** | `apps/tizen-native/src/Pley.Tv.Core/Locales` |
   | LG TV | `apps/webos/crates/i18n/locales` |
   | Kodi | `apps/kodi/plugin.video.pley/resources/language` |
   | Roku | `apps/roku/locales` |

2. Find the words in your language's file, and choose the pencil.
3. Change only the text. Leave the entry's name, and values like `{{name}}` or `%s`.
4. Choose **Commit changes…** and open a pull request.

## Change the code

[CONTRIBUTING.md](../../../CONTRIBUTING.md) says how to send a change, and
[DEVELOPMENT.md](../../DEVELOPMENT.md) how to build and test each app.

When you open a pull request, you accept the
[Contributor License Agreement](../../../CLA.md). You keep the copyright to your work.
It is released under Pley's license, the GNU AGPL version 3, and Pley's maintainer may
also license it under other terms. The Kodi add-on is under the GPL, version 2 or
later.
