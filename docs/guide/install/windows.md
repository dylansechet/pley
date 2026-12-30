# Install Pley on Windows

Install the Pley server on the PC that has your movies. If your server runs
somewhere else and you only want to watch, get the
[desktop app](../apps/desktop.md).

You need Windows 11, or 64-bit Windows 10 version 1809 or newer, and an
administrator account.

## Install

1. In Windows, open **Settings → Network & internet**, then your connection's
   properties, and choose **Private network** (**Private** on Windows 10).
   Otherwise your TV and phone can't connect.
2. Download the Windows installer from the
   [download page](https://pley.media/download). If Edge holds it back, open the
   **…** beside it and choose **Keep → Show more → Keep anyway**.
3. Open it. At **Windows protected your PC**, choose **More info → Run anyway**,
   then **Yes**.
4. Click **Next** until **How Pley runs**, and choose by where your movies are:

   | Your movies | Choose |
   |---|---|
   | On a drive of this PC, like `D:\Movies` | **As a service with an account of its own (recommended)** |
   | In your own folders, like Videos or Downloads | **In the notification area, as you**. Pley runs only while you're signed in to Windows |
   | On a NAS | **In the notification area, as you**. Or, to keep Pley running when you're signed out, **As a service, as a user of its own**. On the next page, type the NAS, like `\\nas`, and a user name and password for it |

5. Click **Next** until **Network**, and choose **Every network, those that come
   later too**. With **Only this computer**, no TV or phone can connect.
6. On **Windows Firewall**, keep what's ticked. If you use Tailscale or another
   VPN, choose **Any address, through a VPN such as Tailscale too**.
7. Click **Install**, then **Finish**. Pley opens in your browser.
8. In Windows **Settings → System → Power**, set sleep to **Never**. Nobody can
   watch while the PC sleeps.
9. [Make your account and add your movies](../quick-start.md#2-make-your-account).

To open Pley later, choose **Pley Media Server** in the Start menu. As a service,
it has no icon in the notification area.

## Let Pley read your media

**On a NAS**, open it in File Explorer first, like `\\nas`, sign in, and tick
**Remember my credentials**. Then type folders in Pley as `\\nas\media\Movies`. As
a service, Pley uses the name and password you gave the installer, and can't open
mapped drives like `Z:`.

**In your own folders**, like Videos, run the installer again and choose **In the
notification area, as you**. When it offers to copy Pley's data, choose **Yes**, or
you start over with an empty Pley.

To keep the service instead, give it your permission. Right-click the Start button,
choose **Terminal (Admin)** or **Windows PowerShell (Admin)**, and paste this. It's
for Videos, so change the name for another folder:

```powershell
icacls "$env:USERPROFILE\Videos" /grant "NT SERVICE\pley:(OI)(CI)RX"
```

If the folder is already in a library, scan it again.

## Graphics card

Install the newest driver from Intel, AMD or NVIDIA and restart the PC. Then
[check that Pley uses the card](../server/transcoding.md#check-that-its-used).

## Update

Download the new installer and run it. Your data stays.

On its **Network** page, check what's chosen. The installer goes back to your
choice from last time, even if you changed it in Pley since.

## Uninstall

1. In Windows, open **Settings → Apps → Installed apps** (**Apps & features** on
   Windows 10) and uninstall **Pley Media Server**.
2. When it asks **Delete Pley's data too?**, choose **No** to keep your accounts,
   libraries and watch history.

Your movies stay. So does Pley's
[data folder](../reference/data-folder.md#where-everything-is) if it has
recordings or subtitles in it. Delete it yourself if you don't need them.

## If it doesn't work

- **There's no Run anyway.** Smart App Control is blocking the installer, and you
  can't make an exception for one app. You can only turn it off, in **Windows
  Security → App & browser control**, which lowers protection for every program.
- **Your TV or phone can't connect.** Check step 1. Then, in Pley, set **Settings
  → Network → Listen on** to **Every network**.
- **Port 7539 is taken.** Close the program that the installer names. Or change
  **Port** on the **Network** page, and type it after the address in the apps,
  like `192.168.1.10:8000`.
- **The last page says "None of them uses a GPU".** Install your graphics card's
  driver. If that doesn't help, run the installer again and turn off **Let the
  service write only in its data folder (recommended)**.
