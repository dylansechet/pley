# Kids and age limits

Hide the movies and shows that aren't for your child yet. You need to be an
administrator.

If someone else runs the server, ask them for a second invitation with an age
limit, and make your child's account with it.

## Set an age limit

1. Open **Settings → Users** and click your child, or
   [add them first](people.md#add-someone-in-your-home).
2. On the **Access** tab, choose an **Age limit**:
   - **By rating** allows ratings up to the one you pick, like PG.
   - **By age** allows what suits an age from 0 to 21.
   - **By birthday** goes up by itself every year.
3. Choose **Save**.

![A child's age limit and labels](../../images/guide/age-limit.webp)

Each limit works with every country's ratings. An administrator can't have one.

## What a limit hides

| Titles | With an age limit |
|---|---|
| Movies and shows above the limit | Hidden |
| Movies and shows without a rating | Hidden |
| Audiobooks | Hidden, because they have no ratings |
| Live TV | Hidden, unless you [allow it](#live-tv-and-requests) |
| Music | Always there |

If only one episode is above the limit, the rest of the show stays.

The limit works only in Pley. A child who can open your media folders can still
play the files.

## Add ratings to your movies

If you see **Unrated movies are hidden** under the age limit,
[add a TMDB API key](../libraries/metadata.md#add-a-tmdb-api-key). Pley then gets
the ratings for you.

To rate one title yourself, open its page and choose **More actions → Edit
details**. Fill in **Content rating** and save.

## Always show or hide a title

Put a label on the title, then tell Pley what to do with that label.

1. On the title's page, choose **More actions → Edit details…**.
2. Under **Labels**, add one, like `Family night`, and save.
3. Open **Settings → Users**, click your child and open the **Access** tab.
4. Under **Exceptions**, choose **Add** and type the label:
   - Under **Always show**, its titles appear even above the age limit.
   - Under **Never show**, its titles are always hidden. This works without an age
     limit too.
5. Choose **Save**.

A label on a show covers all its episodes. If a title has a label from both, it's
hidden. Audiobooks can't have labels.

## Keep children in their own profile

Give [your own profile](../watch/your-account.md#lock-your-profile-with-a-pin) and
[the other adults'](people.md#set-or-remove-a-pin) a PIN. A TV opens on the profile
used last, and asks "Who's watching?" first if that one has a PIN. Leave your
child's profile without one, so they can open it themselves with
[Switch profile](../watch/your-account.md#switch-to-another-profile).

Pley has no bedtimes or time limits. To see what your child watched, look under
**Recently played** in **Settings → Dashboard**.

## Live TV and requests

Pley can't filter channels by age, so Live TV is off for everyone with an age
limit. In **Settings → Live TV → Options**, you can allow it:

- For all of them, turn on **Profiles with an age limit**.
- For one, choose **Always** beside their name under **People**.

[Requests](../watch/requests.md) on their **Access** tab goes to **May not ask**,
unless you had chosen **May ask, approved as asked**. You can change it, and they
only find titles within the limit.

## If it doesn't work

| What you see | What to do |
|---|---|
| Most movies are missing | [Add ratings](#add-ratings-to-your-movies) |
| All shows are missing | Set **Settings → Metadata → TV shows** to **Automatic**. TVmaze has no ratings |
| Your child still sees a title | Correct its **Content rating**, or add a **Never show** label |
| You can't switch to a teenager's profile | [Give it a PIN](people.md#set-or-remove-a-pin) |
