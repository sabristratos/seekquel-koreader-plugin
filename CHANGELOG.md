# Changelog

All notable changes to this project are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[semantic versioning](https://semver.org/spec/v2.0.0.html).

## [1.24.0] - 2026-12-31

### Added

- **KOReader's Abandoned status.** A book you mark Abandoned in KOReader becomes Did not finish in
  Seekquel, and one marked Did not finish in Seekquel shows as Abandoned in KOReader. This needs a
  KOReader version that has the Abandoned status; older ones keep showing On hold.

## [1.23.1] - 2026-12-25

### Fixed

- **KOnnotation's pink arrives as pink (beta).** A pink highlight made with KOnnotation showed
  green in Seekquel. It is pink now, and one already synced turns pink the next time it syncs,
  unless you changed its color in Seekquel.

## [1.23.0] - 2026-12-25

### Added

- **Names from KOnnotation come with your highlights (beta).** If you use KOnnotation 0.10.0 or
  newer, a highlight it names arrives in Seekquel with a highlighter of the same name.
  Highlights that only carry a color's name arrive with the color alone. Highlighters are in
  beta, so you see them in Seekquel if you are a beta tester.

## [1.22.0] - 2026-12-24

### Added

- **Highlights from your other devices can show up here (beta).** If you are a beta tester, turn
  on "Show highlights from your other devices" in the add-on's settings, or from the app, and a
  passage you mark in Readest or on another e-reader is highlighted here too, with your comment
  and its color. It works when both devices have the same EPUB file. New highlights arrive when
  you open the book or tap Sync now. If you delete one here, it stays deleted here. If you delete
  one in Seekquel, the copy here goes too, and a highlight you made on this device is never
  removed.

## [1.21.0] - 2026-12-24

### Added

- **Status and rating can come back from Seekquel (beta).** If you are a beta tester, turn on "Update status and rating from
  Seekquel" in the add-on's settings, or from the app, and a book you mark as reading, paused or
  did not finish in Seekquel changes here too, along with its star rating. It is off until you
  turn it on. Paused and did not finish both show as On hold, and part stars round to the nearest
  whole star without changing your rating in Seekquel. If you changed the book here and it has not
  been sent yet, your change here is kept.
- **Sync now picks up changes made in Seekquel.** Until now they arrived only when you opened the
  book.

### Changed

- **Highlights are sent with their exact place in the file.** Highlights already in Seekquel are
  sent once more to add it, without making copies.

## [1.20.3] - 2026-12-24

### Fixed

- **A book you finish without Wi-Fi is marked as read once you are back online.** Turning past the
  last page only counted if the e-reader was connected at that moment, so a book finished offline
  stayed on Reading at 100%. The finish is now kept on the device and sent the next time it
  connects, even if you have closed the book. If you changed the book's status in Seekquel in the
  meantime, your change stays.

## [1.20.2] - 2026-12-22

### Fixed

- **Reading time is no longer dropped when Seekquel is busy.** If Seekquel asked the add-on to
  slow down, the reading time for that book was treated as refused and not sent again until you
  read more of it. It is now sent on the next sync, and time held back by an earlier version is
  sent too.

## [1.20.1] - 2026-12-17

### Changed

- **Resume from Seekquel says where Seekquel has the book.** When there is no newer place to
  move to, it now tells you Seekquel's place ("Seekquel has this book at 34% too", or that
  you are further along here, or that the book is finished) instead of only saying there is
  no newer place. If Seekquel cannot be reached, it says so rather than reporting nothing.

## [1.20.0] - 2026-12-15

### Added

- **Send my book list.** A new menu item sends the title, author, file type and ISBN (when the book has one) of every book in
  your home folder, so Seekquel can offer to add all of them to your library in one step. Nothing
  is added until you say so in the app, covers are never sent, and it only appears to work for
  accounts that have it switched on.

## [1.19.0] - 2026-12-10

### Added

- **Post an update from your e-reader.** Write what you thought, add how it felt, and mark
  spoilers. It shows in Seekquel with your chapter and place, and each one is its own post.
  A book you read quietly, or your own book, saves it as a private note instead.
- **How did it feel?** Pick a feeling in one tap, from the menu or a gesture. Anything written
  without Wi-Fi is kept on the e-reader and sent later, and anything Seekquel cannot accept
  comes back as a draft on the book.
- **Seekquel counts your book in KOReader's stable page numbers when you read by them.**
  With stable page numbers switched on, the add-on sends the book's last stable page with your
  place, and Seekquel uses it as the book's length, so the total you see in the app matches the
  one on your e-reader. Your place keeps the same share of the book, so no reading is counted
  twice or lost when the length changes. A length you type in Seekquel yourself always wins:
  the e-reader never replaces it.

## [1.18.3] - 2026-12-01

### Fixed

- **The add-on no longer waits on an open-ended connection check before syncing.**
  Before syncing, the add-on asked KOReader whether the internet was reachable, and KOReader
  answers that by looking up a web address with no time limit, so on a network where that
  lookup stalls the screen could stall with it. The add-on now only checks that wifi is
  connected, which answers at once, and its own requests keep their time limits.

## [1.18.2] - 2026-11-22

### Added

- **The hourly device report says what KOReader's statistics hold for the book you last read
  time for.** It names up to four statistics records for the file with their last day and page
  turns, how many belong to this exact file and how many to another copy with the same title
  and authors, the newest day any book was recorded, whether the statistics plugin is on, the
  statistics database's journal mode and size, and the KOReader version. When reading time
  stops arriving, Seekquel can now see which of those is true without a file being sent.

### Fixed

- **Reading time is read from every statistics record KOReader holds for a file.** KOReader
  files a book's statistics under its title, authors and file together, so a file can have
  more than one record. The add-on read only the first, so reading filed under another
  one never reached Seekquel. It now reads them all.

## [1.18.1] - 2026-11-14

### Fixed

- **A device disconnected in Seekquel now says so.** When you remove the device in Seekquel
  under Settings, Integrations, the add-on used to keep trying with the old connection
  without telling you, and set aside the reading time Seekquel turned away. It now shows
  "Disconnected from Seekquel. Connect again from the Seekquel menu.", the menu offers
  Connect, and reading time it had not sent goes across once you connect again.

## [1.18.0] - 2026-11-08

### Added

- **Sync now and Sync status say when syncing is switched off for a book in Seekquel.**
  Seekquel lets you stop devices from updating a single book from its My book page. The
  add-on keeps working as before and Seekquel discards what it sends for that book, so
  Sync now no longer reports a summary of reading that was not kept. Sync now checks with
  Seekquel each time, so switching a book back on in the app is reflected straight away.
  When Seekquel cannot be reached, Sync now and Sync status say syncing may be switched
  off instead of stating it.
- **A book switched off in Seekquel says so when you open it.** A short message appears
  after the book opens and Seekquel confirms it, the Seekquel menu is titled "Seekquel
  (off for this book)" and the book row reads "syncing off". The offer to resume from
  Seekquel is skipped for it. A book opened without a connection shows no message.
- **Stop or start syncing a book from the Seekquel menu.** "Stop syncing this book" and
  "Start syncing this book" do what the switch on the book's page in Seekquel does,
  without leaving the reader. Without a connection it tells you so, on a Seekquel server
  that does not support the switch yet it says that instead of failing quietly, and on a
  file Seekquel no longer links to a book it asks which book it is.

### Fixed

- **A book you finish or rate in KOReader while Seekquel is not syncing it is sent once
  syncing is back on.** The add-on used to treat the change as delivered when Seekquel
  discarded it. Marking a status or rating from the Seekquel menu on such a book now says
  nothing was kept, so you can set it again once syncing is back on.
- **The book's file details are not sent over and over while syncing is off.** They wait
  and are sent once, after syncing is switched back on.
- **Opening the Seekquel menu refreshes whether a book is switched off,** and a book that
  is no longer linked no longer keeps its "off" label.

## [1.17.0] - 2026-11-03

### Added

- **The stars you give a book in KOReader now reach Seekquel.** Rate a book on KOReader's
  own status page and the rating is sent with the next sync. Before this, only a rating
  chosen from the Seekquel menu was sent, so stars given on the status page stayed on the
  device. A rating already in Seekquel is never overwritten by a star you gave earlier, and
  taking a star away on the device clears nothing there.

## [1.16.0] - 2026-10-14

### Fixed

- **Putting a book on hold in KOReader now pauses it in Seekquel instead of marking it
  Did not finish.** Picking it up again carries on with the same read, so your place and
  the time you have already spent on it stay together. Books you put on hold before this
  update are left as they are until you change their status again.

## [1.15.1] - 2026-10-14

### Fixed

- **Sync now no longer says "Sync complete" for a book Seekquel has not matched yet.** If
  the book you are reading is not linked to a Seekquel book, Sync now tells you to choose
  which book it is, because nothing is sent until you do. If Seekquel could not be reached to
  look the book up, it says your reading is still waiting to sync instead.

## [1.15.0] - 2026-10-10

### Changed

- **Continuing from Seekquel lands in the right place in the chapter.** When you accept
  "Continue there" for a place you reached in the Seekquel app, KOReader now opens the same
  point in that chapter instead of a percentage of the whole book, which the two apps measure
  differently and could land pages away. This works when your file lists the same chapters as
  the one you read in the app; otherwise the percentage is used as before.
- **Seekquel learns how far into the chapter you are.** Each sync now says how far through
  the current chapter you have read, so the Seekquel app can open the same point in it.

### Fixed

- **The offer to continue from Seekquel showed two percent signs** ("60%%"). It now reads
  "60%".

## [1.14.0] - 2026-10-08

### Added

- **Pair by scanning a QR code.** The pairing screen now shows a QR code above the code.
  Scan it with your phone and Seekquel opens with the code already filled in, so all that is
  left is to tap Connect. Typing the code still works as before.

## [1.13.0] - 2026-09-27

### Added

- **A new version is offered once.** When a newer add-on is ready and you are in the file
  browser with Wi-Fi on, KOReader asks whether to update now. Tap Later and it stays quiet
  until the next version; the Seekquel menu still offers the update whenever you want it.
  It never asks while a book is open.

### Changed

- **An update that does not install tells Seekquel why.** The e-reader sends what went wrong
  as soon as it happens, so a device left without a working add-on can be spotted and
  helped rather than going quiet.

## [1.12.1] - 2026-09-25

### Fixed

- **A failed update now says what went wrong.** Updating from the e-reader used to answer
  "Could not reach Seekquel" whether the server could not be reached, the download stopped
  partway or the file arrived damaged. Each now has its own message and says what to try.

## [1.12.0] - 2026-09-23

### Added

- **A book you finish in Seekquel is marked finished in KOReader too.** When you mark a book
  as read in the app, the next time you open it on your e-reader KOReader's own book status
  changes to finished. It only happens when the change in Seekquel came after the last status
  your e-reader sent, so a status you set on the e-reader since always stands, and a book you
  are reading again is left alone.

### Fixed

- **Sync now shows and sends today's reading up to the page you're on.** KOReader only saves
  its reading statistics every fifty page turns, when a book closes or when the reader
  sleeps, so a sync in the middle of a sitting could leave out the last few dozen pages.
  The add-on now asks KOReader to save them first, so Today's reading and the time sent to
  Seekquel both match "As of your last page turn".

## [1.11.0] - 2026-09-22

### Changed

- **A reading day is now sent as a share of the book as well as a page count.** KOReader
  counts pages at whatever font size a book is set to, so changing the size partway through
  used to leave every day on either side of the change describing a different book. Each
  page turn is now weighed against the page count the file had at that moment, and Seekquel
  credits the day from that instead.

## [1.10.1] - 2026-09-20

### Fixed

- **Today's reading now says what it's showing you.** When the summary reflects the page
  you're on right now rather than what was last saved, it says "As of your last page turn:"
  instead of jumping straight to the numbers with no label at all.

## [1.10.0] - 2026-09-15

### Added

- **Seekquel actions can be put on a gesture.** Open KOReader's Gesture Manager and five
  Seekquel actions are waiting there beside every other action it offers: sync now, sync
  status, today's reading, resume from Seekquel, and setting the book's status. Assign
  them to a tap, a swipe, a multiswipe or, on a reader with buttons, to a key. Setting
  the status asks which of the four you mean when you assign it, so a single gesture can
  mark a book finished without opening a menu.

  A gesture fired with no book open, or on a file that is not linked to a book yet, says
  so rather than doing nothing.

### Changed

- **Sync now ignores a second request that arrives on the heels of the first.** A gesture
  is far easier to fire twice by accident than a menu item, and a second sync starting the
  moment the first ended left the screen waiting twice over.

## [1.9.0] - 2026-09-15

### Added

- **Highlight colours now reach Seekquel.** A highlight painted red, orange, yellow,
  green, olive, cyan, blue or purple arrives in the nearest of the five colours the app
  offers. Gray arrives without a colour. Highlights that already carry a colour are sent
  once more after updating, so the ones synced before this version pick theirs up too.

## [1.8.0] - 2026-09-10

### Added

- **Sync now ends with a short reading recap.** It shows today's minutes and pages for
  the open book, the chapter reached when the file has a contents page, and the current
  progress through the book. Automatic syncs stay quiet. The summary can be switched
  off from the reader or from Seekquel, and Today's reading opens it again at any time.

- **Today in Seekquel brings the account's current day back to the reader.** Open it to
  refresh today's minutes and pages against their targets, the number of daily goals
  reached, and the current streak. The last answer stays on the device for times when it
  has no connection.

- **A place you logged elsewhere can now come back to KOReader.** Open a linked book and
  the add-on checks whether Seekquel has you farther through it, then asks before moving
  to the closest place in this file. This works when the other reading was a hardcover,
  an audiobook, another edition or another app.

  The move is approximate because different formats do not share page numbers. It never
  adds pages or reading time. Keeping the KOReader place suppresses the same offer until
  Seekquel moves farther ahead, and Resume from Seekquel lets you check again.

## [1.7.1] - 2026-09-09

### Fixed

- **Seekquel now works on older KOReader builds, where it used to be missing entirely.**
  On any KOReader released before v2025.08, the add-on failed to load and showed nothing
  at all: no menu, no pairing screen, and no message saying why. It loaded a part of
  KOReader that only exists in newer builds, and KOReader skipped the whole add-on when
  it could not find it.

  Everything works on those builds now except the add-on updating itself, which needs
  that same missing part. The menu says a new version is ready and that it needs a
  computer to install, and tapping it explains to copy the files across rather than
  turning on wifi and failing at the end of a download.

  Found and fixed by [joelstitch](https://github.com/joelstitch).

## [1.7.0] - 2026-09-08

### Added

- **Seekquel can now show you which part of the day you read in, and your device is the
  only thing that knows.** KOReader writes down the moment of every page turn, so the
  add-on now reports the hours a day's reading fell in alongside the minutes it already
  sent. Your reading stats gain a morning, afternoon, evening and night breakdown that is
  filled in from the history already on your reader, going back as far as your statistics
  do, rather than starting from empty on the day you update.

  The hours are read on your device's own clock and shifted by the timezone offset the
  add-on already uses for dating a day, so a chapter finished after midnight counts as
  night rather than as the following morning.

  Nothing else changes. The daily minutes, pages and chapter are the same numbers as
  before, and a day whose hours do not add up to it is sent without them rather than
  putting a correct total at risk.

## [1.6.0] - 2026-09-07

### Added

- **Your reading history now says which chapter you reached, not just how long you
  read.** The add-on reads the contents page out of the book file you already have open
  and reports where you are in it, alongside the position and the reading time it already
  sent. A day in your reading history reads "24 min, 18 pages, reached The Chain" instead
  of stopping at the pages. Nothing new is asked of you and no setting changed: it is the
  same two calls the add-on was already making, carrying two more numbers.

  Only your device can work this out. A book file repaginates every time you change the
  font size, so where "chapter twelve" begins is a fact about your copy on your screen
  and about nothing else. The chapter is read off your confirmed position rather than
  wherever the screen happens to be, so glancing at the index at the back of a book does
  not record you as having reached the final chapter.

  A file with no contents page, and the reading-position sync built into KOReader, both
  carry on exactly as before.

## [1.5.6] - 2026-09-01

### Fixed

- **Sync status now says why no reading time is being sent, not only when some is
  waiting.** The screen spoke up when reading time was queued and said nothing at all
  otherwise, so "there is nothing to send" and "I could not find out" looked identical:
  both were silence. One reader read for five days while KOReader recorded no time
  against the book, watched their place and their highlights keep arriving, and had no
  way to tell that the reading time half had stopped. Sync status now names the reason
  every time. It will tell you when KOReader is keeping no statistics for this book, when
  its statistics cannot be read at all, when it has recorded no reading since your last
  sync, and when the server did not accept what was sent. When everything is up to date it
  now says so and gives you the last day KOReader recorded any reading for the book, which
  is the line that would have caught this: "up to date" against a date three days before
  the last evening you spent with the book says the problem is on the reader, not in the
  sending.
- **Your reader tells Seekquel when it cannot send reading time.** A device with nothing
  to send reported a clean sync, which is true and useless: it reads exactly the same as
  a device that is working. It now sends the reason, and the last day its own statistics
  hold reading for, so this can be spotted without you having to notice and report it.

## [1.5.5] - 2026-08-31

### Fixed

- **Your reader now tells Seekquel what it is, whichever order you do things in.** The
  add-on introduced itself only in the few seconds after you opened a book, and on an
  e-reader with its wifi off that moment passes before there is any connection, so for
  anyone who switches wifi on afterwards it never happened at all. Everything else synced
  normally, which is why nothing looked wrong: your place, your reading time, your
  highlights and your finished books all arrived. What did not was the one message whose
  reply carries your time zone, the settings you change in the app, and the news that a
  newer add-on exists. So those readers had their reading filed by the reader's own clock
  rather than their own day, never received a setting they changed on their phone, and
  could never update. The add-on now introduces itself when you connect to wifi and when
  you wake the device as well, at most once an hour.
- **Waking your reader no longer waits on the network.** Introducing the device is a
  message like any other, and sending it the instant you pick the reader up meant the
  screen could sit still for up to twelve seconds waiting on a connection that is not
  there yet. It now goes a few seconds later, once there is one, and is dropped rather
  than waited on when there is not.
- **Sync status says when reading time is waiting.** It listed your highlights and
  nothing else, so reading time still sitting on the device was invisible on the one
  screen that exists to tell you what has not been sent.
- **Reading time the server will not accept is no longer offered again unchanged.** If a
  batch of days is refused, sending the same batch again cannot succeed, so the add-on
  waits until you have read more instead of retrying it on every sync.

## [1.5.4] - 2026-08-31

### Fixed

- **Reading time no longer goes missing on a slow connection.** A sync stops once it has
  taken twenty seconds and leaves the rest for the next one, but reading time was always
  last in the queue, so on a device whose first few messages are slow it was the one thing
  that never went. One reader was ninety pages into a book with three pages and one minute
  recorded against it, while their place and their highlights kept arriving normally.
  Whatever a sync cuts off is now sent first on the next one, so reading time and
  highlights take turns instead of the same one being dropped every time. Nothing was lost
  on the device, and the days that never made it go with the next sync.
- **A sync now runs when reading time alone is waiting.** The timer checked whether you had
  turned a page or highlighted something and skipped the sync if you had not, so reading
  time left behind by an earlier sync sat there until something else needed sending.

## [1.5.3] - 2026-08-23

### Fixed

- **A Kindle Paperwhite could not tell Seekquel what it was.** Every time the add-on
  introduced itself, the server refused the whole message because the device's model name
  was one character too long for the field holding it. Nothing looked wrong: your pages,
  reading time and highlights all synced normally. But the reply to that message is what
  carries your time zone, the settings you change from the app, and the news that a newer
  add-on exists, so none of those reached the device, and the app showed it as a nameless
  reader with no version and no settings. The fix is on the server, so an affected device
  names itself the next time you open a book, with nothing to install.
- **Sending your reading history no longer holds the screen for half a minute.** One device
  reported a single send taking 25 seconds, and the screen is frozen for the whole of it.
  Sends are now given fifteen seconds, and anything that does not fit goes with the next
  sync instead of keeping you waiting.

### Changed

- **Reading time is only sent when it has changed.** The add-on rebuilt and re-sent the
  same day totals on every sync whether or not you had turned a page, which on the way out
  of a book could push your highlights out of the same trip. Nearly half of all reading
  time sends were crediting nothing. It now compares what it is about to send against what
  it last sent and skips the trip entirely when nothing has moved, which leaves room for
  your highlights.

## [1.5.2] - 2026-08-22

### Added

- **Get the Seekquel app from the device itself.** Under Seekquel, tap **Get the Seekquel
  app** for a QR code that opens Seekquel's links page on your phone, where the right app
  store is one tap away. It is offered before you connect a device, since you need the app
  before you have anything to pair with, and again under Settings for a second phone or
  tablet.

## [1.5.1] - 2026-08-16

### Fixed

- **Looking something up at the back of a book is no longer recorded as reading it.** Jump
  to an index, an endnote, a glossary or an appendix and your place went with you: one
  reader 7% into a book was recorded at 94%, that leap was counted as pages read that
  afternoon, and it was announced to their followers as three quarters of a book. Worse,
  it stayed the furthest point of the read, so everything they genuinely read afterwards
  counted for nothing. Your place now only moves once you have actually read from where
  you landed, so a look at the index is never sent at all. Skipping ahead and reading on
  still follows you there, after a few pages.
- **A day is only credited with the pages you turned.** Skip an introduction and your place
  moves without the skipped pages being added to your day. The add-on now reports how much
  of the book you crossed a page at a time, and that is the most a sync can be credited
  with, so nothing you did not read reaches your streak, your goals or your badges.

## [1.5.0] - 2026-08-12

### Added

- **Syncing now also happens on a timer, every fifteen minutes by default.** Until now the
  only thing that brought a sitting across while you were still in the book was turning
  twenty pages, so reading slowly, or reading a few pages and putting the book down
  without closing it, left everything waiting. Set it to five, thirty or sixty minutes, or
  off, under **Settings > Sync on a timer**, or from Seekquel under Settings, Integrations,
  KOReader, like the other switches. A tick with nothing new to send does nothing, so it
  costs you no pauses, and it follows **Sync while reading** like the page count does.

### Fixed

- **A highlight made and then left behind now catches up.** Two things were against it.
  Switching away from KOReader allows five seconds for the whole send and each request
  can take two, so with your place and your reading time ahead of it in the queue, a
  passage was routinely the one that ran out of time. And reopening the book sent only
  your place, so nothing tried again until twenty pages had turned, you closed the book,
  or you tapped Sync now. Passages now go ahead of reading time on the way out, since
  reading time is a daily total that is complete whenever it arrives, and reopening a
  book sends anything still waiting.
- **Sleeping the device and picking it back up now syncs.** A message that fails leaves
  the server alone for two minutes so one unreachable server cannot cost one wait after
  another. Sleeping a reader turns its Wi-Fi off, so the send on the way out usually
  failed, and that failure then swallowed the catch-up send when you came back: you slept
  the reader, woke it, and nothing had moved. Waking up and finding a network both end
  that wait now, because both are reasons to think the answer has changed.
- **Update status and Rate this book show which one the book is on.** Both were lists of
  every option with no mark on the current one, so all four statuses looked equally wrong.
- **Send status changes from this device can be set from the app.** It has been on the
  reader since 1.4.0 and the server did not recognise it, so it was the one switch you had
  to go and find the e-reader to change.
- **The slowest call the add-on reports is the slowest since it last reported.** It used to
  be the slowest ever, kept for the life of the install, so one bad afternoon was re-sent
  unchanged on every version after it and a reader whose problem was fixed still looked
  slow.

## [1.4.5] - 2026-08-11

### Fixed

- **Switching away from KOReader now syncs properly, not just your place in the book.**
  Closing a book has always sent everything; backgrounding the app sent only your page, so
  reading time and highlights waited until you came back to the book. That is exactly
  backwards: the moment you leave KOReader is the moment you open Seekquel. It now sends
  your place, your reading time and your highlights on the way out, with a five second
  ceiling on the whole thing and two seconds on any single request, so it cannot hold the
  screen the way the old version did. Anything that does not fit still goes when you
  return.

## [1.4.4] - 2026-08-11

### Fixed

- **Your place in the book is sent again when you put it down.** 1.4.1 stopped sending
  anything at all when the screen went off, to keep the app from being closed mid-sync, and
  that went too far: putting the book down and opening Seekquel showed where you were the
  last time it synced rather than where you actually are. It now sends your place, one
  short request with a two second limit, and only when the page has actually moved.
  Everything else still waits until you come back to the book.
- **Your place is sent more often while you read**, every twenty pages instead of every
  sixty, so what Seekquel shows keeps up with you even if the send on the way out fails.

## [1.4.3] - 2026-08-11

### Removed

- **The add-on no longer sends book covers, because doing so killed KOReader.** A minute
  after a book was opened it read the cover out of the file to upload it, and reading a
  cover means decoding a picture. On a Samsung phone that crashed the app outright, twice,
  on two different books. Covers only ever applied to a book you added yourself that had
  none yet, so nothing that comes from the catalogue is affected; for one of your own, add
  the cover in the app instead. Everything else the add-on reads out of a file, the
  description, the length, the contents and the rest, is unchanged.

## [1.4.1] - 2026-08-11

### Fixed

- **Opening a book no longer freezes the reader.** The add-on used to tell Seekquel about
  the device and look the file up before the page appeared, so a slow or unreachable
  server held a blank screen for as long as it took to give up: twenty-one seconds on one
  Boox. The book now opens straight away and the add-on catches up a few seconds later,
  once you are reading.
- **A server that cannot be reached is left alone for two minutes.** Every call used to
  wait out its own timeout, so one unreachable server meant one long pause after another
  through a single sync. The first failure now stands for the rest, and Sync now, pairing
  and updating still try immediately whenever you ask them to.
- **Going to sleep no longer syncs at all.** Sleeping, or switching away from KOReader on
  a phone, used to start a full sync: up to six calls one after another while the system
  was trying to put the app away. On a Samsung phone that ended with the app being killed
  part way through sending a reading position. Sleeping now cancels whatever was queued
  and sends nothing. Everything waiting goes out a few seconds after you come back, where
  a pause costs you nothing and cannot get the app closed.

## [1.4.0] - 2026-08-11

### Added

- **Rate a book from the reader.** Under Seekquel, tap Rate this book. No rating removes
  one you have already given.
- **The status you set in KOReader travels.** Marking a book Finished or On hold from
  KOReader's own status screen, or from the file browser, now reaches Seekquel as Read or
  Did not finish, instead of leaving the book sitting as Reading forever. It only sends a
  change you make on the device, so the status you set in the app is never overwritten.
  There is a switch for it in Settings.
- Syncing when Wi-Fi is about to go off, so the last few pages are not left behind on a
  device that turns its radio off by itself.

### Fixed

- **Pointing a file at a different book sends that book everything.** Correcting a link
  used to leave the new book without the reading history and highlights already sent to
  the old one, because the add-on believed it had sent them. It now starts fresh.

## [1.3.1] - 2026-08-11

### Fixed

- **Putting an Android reader to sleep now syncs.** On a Boox or any other Android
  device, KOReader tells add-ons something different when the screen goes off than a Kobo
  or a Kindle does, and the add-on was only listening for the Kobo and Kindle version. So
  a passage you highlighted and then slept on stayed on the device until you closed the
  book or tapped Sync now. Both are handled now, and sleeping syncs on every device.

## [1.3.0] - 2026-08-10

### Added

- **The add-on updates itself.** When Seekquel is serving a newer version, the menu offers
  it; one tap downloads and replaces the add-on, and KOReader asks you to restart. No
  cable and no computer. KOReader has no way to install or update an add-on of its own, so
  before this every update meant copying files across by hand.
  - The download is checked file by file before anything is replaced, so a download cut
    short on a poor connection leaves the copy you are running exactly as it was.
  - Your current copy is kept until the new one is in place, and put back if anything goes
    wrong part way.
  - It only ever downloads from the server address this device is already set to, and it
    only happens when you ask for it.
  - A device that will not let the add-on write to its own folder says so and tells you to
    copy the files across instead, rather than failing quietly.

## [1.2.0] - 2026-08-10

### Changed

- **Opening a book no longer stalls the reader.** Every message the add-on sends holds
  the screen until it answers, and opening a book for the first time sent five of them
  back to back, one of which uploads the cover. Only the quick ones happen at the open
  now; the description and the cover follow a minute later, and only if Wi-Fi is already
  on. Messages also give up sooner, and a sync that is already taking too long stops and
  leaves the rest for the next one instead of adding another wait.
- **Only new and edited highlights are sent.** Every sync used to re-send every highlight
  in the book, which on a heavily marked book was the longest wait of the lot and the one
  that came round most often. Editing a note still sends it again.
- **Reading time is counted in your own time zone**, the one on your Seekquel account,
  rather than whatever the clock on the reader says. A late evening was landing on the
  wrong day for anyone whose reader disagreed, which moved streaks and daily goals.
- **Nothing is lost after a long spell offline.** The add-on used to offer only the last
  seven days of reading time once a book had synced, so a longer trip away simply lost
  the days in between. It now offers everything since it last got through.
- **The pairing code lasts as long as Seekquel says it does.** The add-on gave up after
  five minutes on a code good for fifteen and told you it had expired. There is also a
  Cancel button now, so changing your mind does not mean waiting it out.
- Disconnecting a device forgets what it had already sent, so connecting to a different
  account sends that account the descriptions, covers and reading history it has not seen.
- Searching with a letter or two typed says so instead of doing nothing.

[1.4.0]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.4.0

[1.3.1]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.3.1

[1.3.0]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.3.0

[1.2.0]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.2.0

## [1.1.0] - 2026-08-10

### Added

- **Send highlights automatically** as its own switch. Turn it off and your passages stay
  on the device until you tap Sync now. Your place in the book and your reading time keep
  syncing, so nothing about your streak or your daily goal changes.
- **Sync status** in the menu: when the last sync was and whether all of it went through,
  which book the open file is linked to, and how many highlights are sitting on it.
- The switches can now be set from Seekquel as well as here. The app records what you
  asked for and this device applies it the next time it connects, so you no longer have
  to find the reader to change what it sends. Changing a switch here still wins.
- Diagnostics. The add-on notes what it is doing before each message it sends and clears
  it afterwards, so if the reader freezes or is closed part way through, the next start
  knows what it stopped on and tells Seekquel. Sync status shows the same thing. Calls
  that take more than five seconds are recorded too, since the reader waits on every one
  of them. No highlight text is ever included.

### Changed

- A file Seekquel cannot place is now left for you to link, rather than being saved as
  your own book straight away. Before, a file whose title carried its series and volume
  number ("Carl's Doomsday Scenario: Dungeon Crawler Carl Book 2") could end up as a
  second copy of a book already in your library, and it appeared on your profile as newly
  started. Nothing is recorded for a file until you say which book it is.
- More of those files now find their book on their own: a title that repeats its series
  and position after a colon is matched when the catalogue agrees on both.

[1.1.0]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.1.0

## [1.0.0] - 2026-08-10

First public release.

### Added

- Pair a device by approving an eight-character code in the Seekquel app, so no key is
  ever typed on an e-ink keyboard.
- Send your place in a book, using the same document checksum KOReader's built-in
  progress sync uses.
- Send reading time per day, read from KOReader's own statistics database and grouped in
  local time, so a sync after a week offline still lands each session on the day it
  happened.
- Send highlights and notes, keeping the book's words and your own comment apart.
- Send everything the book file itself carries, once per file: description, ISBN,
  language, subject tags, length, table of contents and cover. It fills in your own copy
  of a book the catalogue does not have, never a catalogue book, and never over the top
  of something you set yourself.
- Mark a book finished when you reach the end.
- Link a file to a catalogue book from the device, or save it as your own private book
  when the catalogue does not have it.
- Set a reading status from the menu.
- Per-device switches for reading time, highlights, finishing at the end, syncing while
  reading, and whether syncing may turn on Wi-Fi. All of them are reported to the account
  so you can see what each device sends.
- Point the plugin at a self-hosted Seekquel with a server address setting.

[1.0.0]: https://github.com/sabristratos/seekquel-koreader-plugin/releases/tag/v1.0.0
