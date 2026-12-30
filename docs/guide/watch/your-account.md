# Your account

Change your name, password, PIN, theme and language, or sign out.

In a browser or the desktop app, choose your picture at the top right, then
**Account**. On an Android phone, **Me → Manage your account on the web** opens the same page.

## Change your name or picture

In **Account → Profile and Security**, type a **Display name** and choose
**Save**, or choose **Add picture**. The username you sign in with stays the
same.

## Change your password

1. In **Account → Profile and Security**, go to **Change password**.
2. Type your current password, then the new one twice.
3. Choose **Update password**.

This signs you out on all your other devices, and stops the tokens you made for
other tools.

## Lock your profile with a PIN

With a PIN, only people who know it can open your profile.

1. In **Account → Profile and Security**, go to **Profile PIN**.
2. Type a PIN of 4 to 8 digits, and your password.
3. Choose **Set PIN**.

If your profile has no password, the person who runs your server sets the PIN.

## Switch to another profile

Choose **Switch profile** in the menu under your picture. It's in **Me** on an
Android phone, and in **Settings → Profile** on a TV.

If you joined with an invitation, you don't have it.

## Turn on two-step sign-in

Signing in then takes your password and a code from your phone, so a stolen
password isn't enough.

1. In **Account → Profile and Security**, go to **Two-step sign-in**, choose
   **Set up** and type your password.
2. Scan the QR code with an authenticator app, like Google Authenticator or
   1Password.
3. Type the 6-digit code from the app and choose **Turn on**.
4. Save the recovery codes somewhere safe, then choose **I've saved them**. Each
   one signs you in once if you lose your phone.

Before you change phones, choose **Use another app** here.

Jellyfin apps can't ask for the code. They need
[a token](../apps/jellyfin-apps.md#with-two-step-sign-in) instead.

## Switch servers or sign out

| Pley on | Another server | Sign out |
|---|---|---|
| Browser | Open its address | **Sign out** under your picture |
| Desktop app | **Servers and downloads** under your picture | **Sign out** under your picture |
| Android phone | **Me → Switch server** | **Me → Sign out** |
| TV | **Settings → Server → Switch server** | **Settings → Sign out** |
| Kodi | Your picture in Pley's menu | Your picture in Pley's menu |

To sign out a device you've lost, open **Account → Profile and Security** on
another one. Choose **Sign out** beside it under **Devices** or **Apps**. Phones
and TVs are under **Apps**.

## Choose a theme

Open **Account → Appearance** in a browser or the desktop app, or **Settings →
Appearance** in the phone and TV apps. In Kodi, it's in **Settings → Screens →
Appearance**.

![Pley's themes and accent colors](../../images/guide/themes.webp)

**Accent** changes the color of buttons and links. You can have a different theme
on each device.

## Change the language

In a browser or the desktop app, open **Account → Language**. In the other apps,
**Language** is in **Me → Settings** on an Android phone, and in **Settings →
Profile** on a TV. In Kodi, choose your picture in Pley's menu, then **Profile
language**. Your choice follows you to every device.

**Account → Language** also sets the
[audio and subtitles](subtitles-and-audio.md) your videos start with.

## If it doesn't work

- **You forgot your password.** Ask the person who runs your server to set a new
  one. If that's you, [reset it](../troubleshooting/connection.md#reset-the-administrators-password).
- **You lost the phone with your authenticator app.** Sign in with a recovery
  code. Without one,
  [ask for a reset](../troubleshooting/connection.md#you-lost-the-phone-with-your-authenticator-app).
- **Pley says "too many attempts".**
  [Wait 15 minutes](../troubleshooting/connection.md#pley-says-too-many-attempts-or-a-pin-is-locked),
  then try again. If your PIN stays locked,
  [set a new one](#lock-your-profile-with-a-pin).
