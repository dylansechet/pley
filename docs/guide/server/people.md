# People and profiles

Give everyone their own watch history, and choose what each person can watch.
You need to be an administrator.

## Profile or account

| Who it's for | What to make |
|---|---|
| A child or a guest who uses your devices | A **managed profile**. It has no password, and can't sign in by itself |
| Someone at home with their own phone or tablet | A **regular account**, with **Member of this home** on |
| A friend who watches from their own home | [An invitation](#invite-a-friend) |
| Someone who runs the server with you | A **regular account**, with **Administrator** on. They see every library |

To open someone's profile, choose
[Switch profile](../watch/your-account.md#switch-to-another-profile). It lists
everyone in your home, but not friends.

![The "Who's watching?" screen](../../images/guide/whos-watching.webp)

## Add someone in your home

1. Open **Settings → Users** and choose **Add user**.
2. Choose **Regular account** or **Managed profile**.
3. Type a **Username**. You can't change it later.
4. For a regular account, type a **Password** of at least 8 characters.
5. Open the **Access** tab and choose the libraries. For a child, choose an **Age
   limit** too, like **By rating**.

   ![Choosing libraries and an age limit](../../images/guide/add-user.webp)

6. Choose **Add user**.

[Kids and age limits](age-limits.md) says what each limit hides.

To change someone later, click them in the list. If you type a **Password** for a
managed profile, it becomes a regular account.

On an Android phone, this is under **Me → Manage server**, except making someone an
administrator.

## Invite a friend

Your friend needs an `https://` address for your server.
[Set one up](remote-access.md) first.

1. Open Pley at the address your friend will use, like
   `https://media.example.com`. A link you make at `http://192.168.1.10:7539`
   works only in your home.
2. Open **Settings → Invitations** and choose **New invitation**.
3. Choose the libraries, and an age limit for a child.
4. Choose **Create link**, then copy it and send it to your friend.

The link works once, for 7 days. You can change both with **Number of sign-ups**
and **Link expires**. Your friend then
[makes their own account](../join-a-server.md).

**Delete invitation** stops a link. Accounts made with it stay.

## Choose the libraries someone sees

1. Open **Settings → Users** and click the person.
2. On the **Access** tab, choose **All libraries** or **Only some**.
3. Choose **Save**.

**All libraries** includes the ones you add later.

You can't stop one person from downloading, or limit their quality.

## Set or remove a PIN

A PIN keeps others in your home out of a profile. Without one, anyone who can
already watch as much can open it, and everyone else needs its password.

[Your own PIN](../watch/your-account.md#lock-your-profile-with-a-pin) is in your
account. For someone else's:

1. Open **Settings → Users** and click the person.
2. On the **Profile** tab, type 4 to 8 digits in **Profile PIN**, or choose
   **Remove PIN**.
3. Choose **Save**.

## Require two-step sign-in

Everyone with a password then also needs a code from an authenticator app.

1. [Turn it on for your own account](../watch/your-account.md#turn-on-two-step-sign-in).
2. Open **Settings → Server** and turn on **Require two-step sign-in**.
3. Choose **Save**.

People who haven't set it up are signed out, and set it up when they sign in
again. In **Settings → Users**, they have the mark **2FA not set up**.

Jellyfin apps can't ask for the code. People who use one need
[a token](../apps/jellyfin-apps.md#with-two-step-sign-in).

## Sign someone out

1. Open **Settings → Users** and click the person.
2. On the **Devices** tab, choose **Sign out everywhere**.

If someone else may know the password, type a **New password** on the **Profile**
tab instead. That signs out every device too.

## Disable or delete someone

Click the person in **Settings → Users**. **Disabled**, on the **Profile** tab,
stops them signing in and playing until you turn it off again. **Delete** removes
the account.

> [!WARNING]
> Deleting someone also deletes their watch history and lists. You only get them
> back by [restoring a backup](backups.md#restore-a-backup) of the whole server.

## If it doesn't work

| What you see | What to do |
|---|---|
| Someone forgot their password | Click them in **Settings → Users**, type a **New password** and save |
| You forgot yours, and you're the only administrator | [Reset it on the server](../troubleshooting/connection.md#reset-the-administrators-password) |
| Someone lost their authenticator app and recovery codes | Click them in **Settings → Users** and choose **Turn off** under **Two-step sign-in** |
| Someone isn't under "Who's watching?" | Turn on **Member of this home** for them |
| You can't switch to a profile | It sees more than yours, and has no PIN or password. [Give it a PIN](#set-or-remove-a-pin) |
| An invitation doesn't open | If it's **Used** or **Expired**, make a new one. If not, open Pley at the address your friend uses and choose **Copy link** again |
| A movie is missing for one person | Check their libraries and [age limit](age-limits.md) |
