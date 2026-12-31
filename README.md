# Seekquel for KOReader

A KOReader add-on that sends your reading to [Seekquel](https://seekquel.app): your place
in each book, how long you read, the books you finish, and your highlights.

It runs wherever KOReader does, including Kindle, Kobo, PocketBook, Cervantes, reMarkable,
Android, Linux and macOS.

KOReader's built-in progress sync only keeps your page. This add-on sends the rest.

## Install

1. Download `seekquel.koplugin` from the [latest release](https://github.com/sabristratos/seekquel-koreader-plugin/releases/latest).
2. Unzip it and copy the `seekquel.koplugin` folder into `koreader/plugins/` on your device.
3. Restart KOReader.
4. Open **Tools > Seekquel > Connect this device**. You'll see a QR code and an
   eight-character code.
5. Scan the QR code with your phone, or open Seekquel, go to
   **Settings > Integrations > KOReader** and enter the code.

You need a Seekquel account.

### Updating

You only copy the files once. When a new version is out, the Seekquel menu shows
**Update the add-on**. Tap it and restart KOReader when it asks. It also offers each new
version once, when you're in the file browser with Wi-Fi on, and never while a book is
open. It doesn't update by itself.

KOReader versions older than v2025.08 can't install updates this way. On those, copy the
new folder across the same way you installed it.

## What it sends

| What | When |
| --- | --- |
| Your place in a book | Every 20 pages, every 15 minutes, and when you close it |
| How long you read | Per day, from KOReader's own reading statistics |
| Books you finish | When you turn past the last page, or the next time you are online, unless you turn that off |
| Highlights and notes, with their place in the file | When it syncs, unless you turn that off |
| Updates and feelings you write | When you post them, or the next time you are online |
| Status and star rating | When you change them in KOReader |
| The book file's details | Once per file: description, ISBN, language, subjects, length and contents |

The file's details only fill in your own copy of a book Seekquel doesn't have. They never
change the shared catalogue.

Once an hour it also sends a short device report (KOReader and add-on version, whether the
last sync worked) so problems can be found and fixed. It doesn't include anything you
highlighted.

## Linking a book

The first time you open a book, Seekquel asks which book it is. Search, pick it, and it's
remembered for that file, even if you move it to another device. If it isn't in the
catalogue, choose **Not in the catalogue** and it becomes a private book of your own.

Nothing is sent for a file until you've linked it. Your place is kept, and everything
catches up once you do.

Once a file is linked you can set its status, rate it, or stop syncing it from
**Tools > Seekquel**.

## Posting an update

**Tools > Seekquel > Post an update** lets you write what you thought, add how it felt and
mark spoilers. It shows in Seekquel with your chapter and place, and each one is its own
post. A book you read quietly, or your own book, saves it as a private note instead.

**How did it feel?** saves just a feeling, in one tap.

Without Wi-Fi, both are kept on the e-reader and sent later. Closing the screen keeps what
you typed.

## Picking up where you left off

When you open a linked book and Seekquel has you further along, from another app, an
audiobook or a paper copy, KOReader asks whether to jump there. Say no and it stays where
it is. Jumping doesn't count as pages read. You can ask again any time from
**Tools > Seekquel > Resume from Seekquel**.

## Gestures

Seven actions can go on a tap, swipe or button in KOReader's **Tools > Gesture Manager**:

- **Seekquel: sync now**
- **Seekquel: sync status**
- **Seekquel: today's reading**
- **Seekquel: resume from Seekquel**
- **Seekquel: set the book's status**
- **Seekquel: post an update**
- **Seekquel: how did it feel**

None are set up by default.

## Settings

Everything is under **Tools > Seekquel > Settings**, and the same switches are in the app
under **Settings > Integrations > KOReader**. A change on the device applies right away.

- **Send reading time**, **send highlights** and **mark finished at the end** are on by
  default.
- **Send status changes from this device** sends the status you set in KOReader: Finished
  becomes Read, On hold becomes Paused and, in KOReader versions that have it, Abandoned
  becomes Did not finish. Stars you give on KOReader's status page go too.
  A rating you already set in Seekquel isn't replaced by an older star.
- **Update status and rating from Seekquel** is in beta, so only beta testers see it for now,
  and it is off by default. Turn it on and a status or rating you change in Seekquel shows up
  here when you open the book or tap **Sync now**. Paused shows as On hold. Did not finish shows
  as Abandoned, or as On hold in a KOReader version without that status. Part stars round to the
  nearest whole star. A book you finish in Seekquel is marked
  finished here either way.
- **Show highlights from your other devices** is in beta too, and off by default. Turn it on and
  a passage you mark in Readest or on another e-reader is highlighted here when you open the book
  or tap **Sync now**. Both devices need the same EPUB file. Deleting one here keeps it off this
  device only, and highlights you made here are never removed.
- **Sync while reading** off means it only syncs when you close a book.
- **Send highlights automatically** off keeps highlights on the device until you tap
  **Sync now**.
- **Sync on a timer** is every 15 minutes by default. You can pick 5, 30, 60 or off.
- **Turn on Wi-Fi to sync** is off by default, so it waits until you turn Wi-Fi on.
- **Show a reading summary after Sync now** is on by default.

## Good to know

- Reading time is KOReader's own count. One page counts for two minutes at most, and time
  while the device sleeps doesn't count. You can change the limit in KOReader under
  **Settings > Statistics**.
- Jumping to the index, a note or the contents doesn't move your place. It follows you
  once you've read a few pages where you landed.
- On a slow connection a sync can hold the screen for a few seconds. It stops after 20
  seconds and sends the rest next time.
- Deleting a highlight on the device doesn't delete it in Seekquel. Delete it in the app.
- Days follow the time zone on your Seekquel account, not the e-reader's clock.

## If something goes wrong

**Tools > Seekquel > Sync status** shows when it last synced, which book the file is
linked to, and anything still waiting. Please include it when you report a problem.

On Android, KOReader's **Help > Report a bug** is the only way to get its logs off the
device. If KOReader freezes, try turning your other add-ons off one at a time first.

The add-on has been in testing on real e-readers since August 2026, so reports from real
devices help a lot.

## Privacy

The add-on only talks to your Seekquel server and has no analytics. Highlights stay private
in Seekquel unless you choose to share them, and who sees your reading is set in Seekquel's
Privacy settings.

Your device key is stored in plain text in `koreader/settings/seekquel.lua`, because
KOReader has no secure storage. The key can only sync, and you can remove the device from
**Settings > Integrations** at any time.

## Self-hosting

**Tools > Seekquel > Server address** points the add-on at another server. Give the full
address including `/koreader`, for example `https://api.example.com/koreader`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[AGPL-3.0](LICENSE), the same licence as KOReader.
