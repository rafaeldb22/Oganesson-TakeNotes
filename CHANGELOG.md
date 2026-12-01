# Changelog

All notable changes to Oganesson TakeNotes (formerly *Notas* / *BabuNotes*).

## [5.4.2] — 2026-12-01

### Fixed
- **The phone no longer crawls for the first seconds after opening**: every launch rescheduled all
  reminders (up to 300), each carrying its folder icon as an embedded PNG, which the notification
  plugin rewrote in Android's preferences once per reminder on the main thread. Reminders are now only
  rescheduled when something changed (or once a day), a few seconds after the startup animation, and
  the folder icon is passed as a file instead of inside every reminder.

## [5.4.1] — 2026-12-01

### Changed
- **Faster startup, especially on the phone**: the time-zone database is no longer loaded before the
  first frame (reminders are scheduled in UTC), settings, language and the Supabase session load at
  the same time instead of one after another, the saved notes and their history are decoded off the
  main thread when they are large, the startup animation waits at most 0.8 s (was 1.5 s) for the app
  to settle, and the Android home-screen widgets are redrawn 20 s after opening instead of 4 s, so
  they no longer stutter the first seconds of use.

## [5.4.0] — 2026-12-01

### Added
- **Eighteen new startup animations, one for each theme**, each with its own scene instead of an
  effect behind the same stroke: a gold pen with sparks and a shine (Classic), the logo rising out of
  the water with its reflection (Ocean), a sunset behind a backlit logo (Sunset), a vine that sprouts
  leaves (Forest), stars spiralling into the logo (Galaxy), petals and a blooming logo (Cherry),
  moonlight revealing the logo through fog (Midnight), latte art in a cup (Coffee), a pencil sketch
  inked over (Graphite), waving aurora curtains (Aurora), an old film countdown with grain (Sepia),
  snow with frost glints (Nordic), a neon tube on a brick wall (Neon), an ensō brush circle and a red
  seal on rice paper (Matcha), facets assembling a gem (Ruby), a honeycomb and a drop of honey
  (Honey), an ice block that cracks and shatters (Glacier) and chalk on a blackboard (Slate).

### Changed
- **Lighter on the phone**: note rows no longer clip their rounded corners (the touch ripple is
  limited by the row instead), and the Android APK only carries ARM code (every phone), so it is much
  smaller and in-app updates download faster.

## [5.3.1] — 2026-12-01

### Changed
- **The current-time line in the calendar** no longer has a dot, starts right from the time label
  in the hours column (they look joined), and turns almost transparent where it crosses a task or
  event so it no longer hides it. In Week view it is faint across the days before today.

## [5.3.0] — 2026-12-01

### Added
- **Swipe between days in the calendar**: in Month view, swipe the day panel left or right with your
  finger to go to the next or previous day (it slides in from that side); if the day is in another
  month, the month above follows.

### Changed
- **Whiteboards on the phone**: inside a whiteboard the list of whiteboards on the left is gone (it
  took too much room); in the note, the whiteboards are a row at the bottom. The PC keeps the column.

### Fixed
- **Scrolling the notes list fast on the phone was slow**: each row prepared the whole text of its
  note for the one-line preview (thousands of words in long notes) and searched the whole rich text
  for a thumbnail every time it came on screen. The preview now uses only the first 200 characters,
  the note's lines and thumbnail are remembered until it changes, and rows no longer clip their
  rounded corners.

## [5.2.0] — 2026-12-01

### Added
- **A startup animation for each theme**: the logo is drawn in the colours of the theme you had,
  with its own effect: ripples in Ocean, Glacier and Nordic; a rising sun in Sunset, Honey, Ruby
  and Cherry; falling leaves in Forest and Matcha; twinkling stars in Galaxy, Aurora and Midnight;
  a flickering neon tube in Neon; rising steam in Coffee. Classic keeps the gold on navy.

### Fixed
- **Writing with a pen on the whiteboard**: holding the pen still for a moment (a dot, an accent, a
  pause between letters) was taken as a long press: it cut the stroke, vibrated and opened the menu.
  The long press now only works with the lasso (or with a resting finger when using a pen).
- **Moving notes between notes and folders was slow**: since 5.1.0 each row replayed its entrance
  animation whenever it was rebuilt (after moving it, or when scrolling back to it). Rows now only
  animate when the list first appears or when they are new.
- **Lighter saving on the phone**: the local copy no longer converts every note to text on each
  change, only the notes that changed (whiteboards and rich text made this slow).

## [5.1.1] — 2026-12-01

### Fixed
- **Start and end time on one day**: a timed note or event on a single day now has both a start and
  an end time. With *Time* on, two buttons (**Starts** / **Ends**) choose which one the wheel and the
  quick times change. An event created by tapping 12:00 in the calendar opens as 12:00 – 13:00 and
  both can be changed; before, it opened as "Several days" and saving from "One day" moved the start
  to midnight.
- **The AI colours subjects properly**: a new `color_subjects` function takes every subject in one
  call and the app gives each one a different, well-separated theme shade (it finds them without
  accents or capitals, e.g. "calculo" → "Cálculo I - Teoría"). One confirmation and one Undo for all.
  Before, it picked generic colours like "blue" or "green" that often landed on the same shade.

## [5.1.0] — 2026-12-01

### Added
- **Week widget for Android** ("Oganesson · Semana", 4x2 or 4x4): Monday to Sunday in columns with
  today highlighted and each day's events and tasks as coloured pills (all-day first, then by start
  time; "+N" when they don't fit). Tapping it opens the calendar.

### Changed
- **AI changes look better**: the card in the chat shows the kinds of change as icons and a summary
  ("3 notes created · 2 dates"); its sheet lists every change in one card with Open and Undo buttons,
  an "Undone" tag, and a big **Undo all** button.
- **Smoother pen on the whiteboard**: the line no longer thins out under the pen tip while you draw
  (it looked like it was lagging behind), and the sheet with everything already drawn is cached, so
  each pen movement only repaints the new stroke.
- **Lighter notes list on the phone**: long sections are no longer built in one piece; only the notes
  on screen are built and animated, so scrolling and typing stay smooth with many notes.
- Events with the same title (the classes of a subject) share a shade even without a chosen colour.

## [5.0.3] — 2026-11-30

### Added
- **Colour a whole subject at once**: changing the colour of a calendar event (for example a class
  imported from a `.ics`) also changes every other event with the same title, so all your "Calculus"
  classes share one colour. The colour sheet and the Dates sheet say how many events will change.
- **The AI can colour events**: ask "put each subject in a different colour" and it uses the nine
  theme shades, one subject per shade, with a single Undo for each subject. It no longer says event
  colours can't be changed.

## [5.0.2] — 2026-11-30

### Changed
- **Note colours in order**: the nine shades go from darkest to lightest, all in one row on PC; on the
  phone they form two even rows of five, lined up in columns.

## [5.0.1] — 2026-11-30

### Fixed
- **Microsoft Store version**: it no longer downloads the GitHub installer to update itself (which
  installed a second app called "Oganesson Notas"); the Store keeps it up to date.
- The Windows installer's Start menu entry is now called **Oganesson TakeNotes**, like the Store app,
  and the old "Oganesson Notas" shortcut is removed when updating.
- The Store packaging script remembers the app's Store identity and refuses a different one, so a
  new package always updates the existing Store app instead of creating another.

## [5.0.0] — 2026-11-30

Oganesson 5 brings together everything from the 4.2 series: the Year / Month / Week calendar with
an hourly day panel and events, the new Dates sheet, nine theme shades for notes, grouped AI changes
and a livelier note network.

### Changed
- **AI assistant input**: the attach button, the text and the send button are now level, the box
  lights up in the theme colour while you type, and the send / stop button swaps with a smoother
  spin-and-pop animation.

## [4.2.4] — 2026-11-30

### Changed
- **A livelier note network**: dragging the background makes the notes trail behind a bit more,
  and dragging a note pulls its neighbours along with more energy.

## [4.2.3] — 2026-11-30

### Changed
- **AI changes grouped in the chat**: when the assistant makes more than one change, the message
  shows a single "N changes" card instead of one card per change. Tap it to see everything it did
  (each with Open and Undo), or use **Undo all**.

## [4.2.2] — 2026-11-30

### Changed
- **Nine note colours from your theme**: timed notes now pick from 9 shades of the theme colour
  (blues in a blue theme, browns in Coffee) instead of 6 mixed colours. Notes with an old colour
  take the closest shade.
- **Colour in the Dates sheet**: a new *Colour* row to change the note's colour while setting its
  dates. The big shortcuts (Today, Tomorrow, Weekend, Next week) are gone.
- The title wave keeps moving while Oganesson is on screen, even when another window has the focus.

### Fixed
- In an open note, the hover highlight of the time card now covers the whole card, and clicking
  anywhere on it opens the dates.

## [4.2.1] — 2026-11-30

### Changed
- **New Dates sheet** (Timed note and reminders): a summary card on top with a live countdown
  ("2 d 4 h left" / "overdue by 3 h"), a sliding One day / Several days switch, sections that
  slide in one after another when it opens, a pop on the chosen shortcut, quick times (9:00, 12:00,
  15:00, 18:00, 20:00) above the time wheel, and Starts / Ends cards in the theme colour.
- The time bars in the notes list use the same colour the note has in the calendar.
- The calendar's current-time line and its time label follow the theme colour; the label shrinks
  to fit in the narrow hours column instead of wrapping.

### Fixed
- **Time left of tasks with a set time on one day**: they counted to midnight instead of their
  time, so "Today · X left", the bar and "overdue" were wrong (a task due at 12:00 kept saying
  time was left all afternoon). Only all-day tasks end at midnight now.
- The dates summary showed a box instead of the arrow between start and end.

## [4.2.0] — 2026-11-30

### Added
- **Year, Month and Week views** (the choice is remembered). Month keeps the selected day next to it
  (below on the phone) **by hours, like Google Calendar**: timed tasks and events are blocks (side by
  side when they overlap), all-day and multi-day items are titled bars on top ("until Fri 5 Dec"),
  past items are dimmed and a red line marks the current time, with the time shown in the hours
  column; its header says how many events, tasks and to-dos the day has. The all-day area grows to
  show every bar. Week shows the seven days by hours. Year shows the twelve months, opens on the
  current month, and tints days by how many one-day tasks and events they have; tap a day to open it.
- **Events**: tap the selected day (or press and hold / right-click a day, or tap a free hour) to
  create a **New event** — it lives only in the
  calendar, never in the notes list, but you can open it and write inside — or a **New task**, which
  shows in Notes and in the calendar with a checkbox. Events imported from Google Calendar or `.ics`
  files are events too.
- Dates in words understand "hasta las 12" / "antes de las 12" / "by 5pm".
- **AI plans around your calendar**: it can read your events and create tasks to prepare for them
  (with a checkbox, a deadline before the event and a link to it). New suggestion in the assistant:
  "Look at my calendar and create tasks to prepare for it". Tasks the AI creates with a deadline now
  get a checkbox.

### Changed
- **Month view**: items that last several days and all-day items are thin rounded lines (the
  longest at the bottom, the ones crossing the selected day stand out; many lines get closer instead
  of hiding). Timed items only show in the day panel. No more "+N".
- **Calendar colours follow the theme**: shades of the theme colour (browns in Coffee) instead of
  red, blue and green.
- A task at a set time lasts one hour in the calendar.
- **Google Calendar** only receives events: notes and tasks stay in the app (the ones sent before
  are removed from Google). Events from Google come in as calendar events, not notes.
- **Reminders**: the last reminder of a timed task now fires right at its deadline (due at 12:00 →
  reminded at 12:00), besides the earlier ones.
- **The title wave moves all the time** again, at a light 20 frames per second, pausing while the
  app is in the background. The startup logo waits until the app
  is ready, so its drawing animation is no longer skipped.

### Fixed
- Events that already ended (even earlier today) disappeared from the calendar, and past events were
  sent to Completed and then to the trash. Events now stay in the calendar; finished tasks show
  struck through.

### Performance
- Typing no longer rebuilds the whole editor on every key (the main cause of lag on the phone).
- On the phone, the list hidden under an open note is no longer drawn at 50 % opacity every frame.
- Sync no longer rebuilds the whole list or calendar when its status changes, and only rewrites the
  stored data that actually changed (each write rewrote the whole preferences file).
- Windows uses the Skia renderer instead of Impeller: about 35 % less CPU when opening and ~80 MB
  less memory on the owner's laptop.
- Much less work while idle: the title wave draws pre-built letters at 20 fps (it rebuilt and laid
  out its text 60 times a second) and stops in the background, the calendar's current-time line
  updates once a minute, and the check every 45 s only downloads notes that changed instead of all
  of them (a full check still runs at start and every ~10 minutes).

## [4.1.1] — 2026-11-29

### Changed
- **Date sheet, TickTick style**: "One day / Several days" tabs on top, big shortcuts (Today, Tomorrow,
  Weekend, Next week) and the calendar. **Press and hold a day and drag** to pick several days.
- **Much lighter app**: typing no longer rebuilds the note list, re-saves every note to disk, redraws
  the home-screen widgets or recalculates reminders on each key. The task sparks and the title wave
  stop after a few seconds instead of animating forever, the list behind an open note stops animating
  on the phone, and there is no background sync every 45 s while the app is closed.

### Fixed
- **Sync stuck on the phone**: one note the server rejected (a null character or a broken emoji)
  blocked uploading every other note and downloading changes. Those characters are now cleaned, a
  failing note no longer blocks the rest, and changes are downloaded even if an upload fails.

## [4.1.0] — 2026-11-29

| | |
|:-:|:-:|
| <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/dates.gif" width="380" alt="New date sheet"> | <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/smart-dates.gif" width="380" alt="Dates written in words"> |
| **A calmer date sheet**: calendar on top, settings as rows that open only when needed | **Write the date in words**: "Dentist tomorrow at 5" becomes a task for tomorrow at 17:00 |

### Added
- **Dates in plain words** (like Todoist and TickTick), in Spanish and English: today, tomorrow, weekdays,
  "in 3 days", "next week", "24 Dec", "15/12" and times ("at 5", "17:30", "at 5pm"). The quick note
  (Ctrl+Alt+N) shows the date it found as a chip (✕ to ignore it); a new note whose title says a date
  offers **Set date** with one tap.
- **Whiteboard gestures** (like Procreate): double-tap with two fingers to **undo**, tap with three
  fingers to **redo**.
- **Friends see your profile photo** (in the friends list and in search). Needs migration 015.
- **Pomodoro notification on Android** with a **progress bar**, the time left, the round, Pause and Skip.
  Tapping it opens the pomodoro.

### Changed
- **The date sheet is redesigned**: quick picks and the calendar first; Time, Several days, Reminders,
  Repeat and To complete are rows with their value on the right, and only open when you tap them.
- **No tomato on the phone**: the pomodoro lives in its notification (the tomato stays on PC).
- **Sending only a photo or file to the AI** no longer asks "What is in this file?": it uses what you
  asked before in the chat.

### Fixed
- A note without dates opened the date sheet in "Several days" instead of a single day.

## [4.0.0] — 2026-11-28

Oganesson 4.0 brings together everything from the 3.x series plus a final polish pass.

| | |
|:-:|:-:|
| <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/pomodoro.gif" width="380" alt="Pomodoro"> | <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/folders.gif" width="380" alt="Subfolders"> |
| **Pomodoro tomato** with a floating card, pause badge and phone notification | **Subfolders** you can drag and nest |
| <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/theme-colors.gif" width="380" alt="Theme colours"> | <img src="https://raw.githubusercontent.com/rafaeldb22/Oganesson-TakeNotes/main/docs/task-reminders.gif" width="380" alt="Task reminders"> |
| **Six colours made for each theme** | **Reminders per task** with folder icons |

### Added
- **Profile photo** in Settings → Your account (tap the avatar); it also shows in the ⋯ menu.
- **Files for the AI assistant**: besides photos, attach PDF, Word, Excel, PowerPoint, text, code or audio
  (the + button → Files).
- **Hand-picked note colours for every theme** (6 per theme, shown with the theme's name in the picker).
- **Pause badge** on the tomato while the pomodoro is paused.

### Changed
- **The tomato** is now drawn exactly like the reference image (flat, no outline), with the time centred
  inside its screen.
- **Skipping** a pomodoro phase now advances the round dots.
- **Your account** opens and scrolls more smoothly.
- **Smoother transitions** between screens and nicer tooltips everywhere.
- The **friends button** next to ⋯ is gone (Friends is in the ⋯ menu and in Your account).

### Fixed
- Dropping a folder "after" the one right before it no longer sends it to the end.
- A stale pomodoro notification is cleared when the app starts again.
- Some animated labels (date sheet, photo crop ratios) lost the app's font.

## [3.19.0] — 2026-11-28

### Added
- **Subfolders**: right-click a folder → New subfolder. Folders can be dragged like notes: drop on the
  top/bottom edge of another folder to reorder, in the middle to put it inside, or on the strip under
  the folders to take it out. Menu → Move to… / Take out of… (also on the phone).
  Run `supabase/migrations/014_folder_tree.sql` once to sync subfolders between devices; without it
  they stay on each device.
- **Photos in the AI assistant**: attach up to 4 photos to a message (any provider).
- **Per-task reminders** in the date sheet, like TickTick/Todoist: several at once (at due time, 5/15/30 min,
  1–2 h, 1–2 days, 1 week before; days before for all-day tasks), Default or No reminders.

### Changed
- **Reminder notifications** show the folder's icon in its colour and the folder name instead of the
  Oganesson logo (Android and Windows).

## [3.18.0] — 2026-11-28

### Changed
- **Pomodoro tomato** back to the original colours (red, green leaves, cream screen) with a thin border.
- **Floating pomodoro menu**: tapping the tomato opens a floating card; tapping again (or outside) closes
  it. No more stacked menus.
- **Pomodoro notification on Android** with the countdown and Pause/Skip buttons. The pomodoro is shared
  between your devices: start it on the PC and it runs (and shows the notification) on the phone.
- **Ctrl+Alt+N inside Oganesson** opens the quick note as a floating card over the app instead of hiding
  it; the pomodoro no longer appears in the quick-note window.
- **Updates on PC** are checked every 3 hours; with the window hidden you get a Windows notification.
- **⋯ menu**: Friends is back next to Mods and Widgets; "New from template" moved next to the AI assistant.
- **Settings → Your account**: avatar, @name (once a day), passwords and Vault options in one screen.
- **Font menu**: compact grid with a preview of each font and smooth animation.
- **Note graph** moves slower and at the same speed on any refresh rate.

### Fixed
- Yellow underline under the tomato digits.
- Selection stutter: the toolbar recomputed the selection style ~20 times per mouse move; now once,
  and not at all while dragging. Content changes are detected without copying the note.

## [3.17.0] — 2026-11-28

### Changed
- **New pomodoro tomato**, drawn like the reference: flat, round, two leaves and a cream screen with
  the time. Its colours come from the theme (each theme gets its own tomato).
- **Desktop widgets stay on the desktop**: closing Oganesson brings the widget back, and it returns
  when the PC starts. They fade in and out, can be pinned on top of other windows, and the ✕ removes
  them. The pomodoro is no longer in the widgets list.
- **Ctrl+Alt+N** quick note fades in and out, without flashing the big window first.
- **Six calendar colours per theme**: the colour picker offers 6 colours that match the theme, and
  notes are shown with the closest of them, so they change with the theme.
- **Smoother text selection**: the editor no longer re-encodes the whole note on every selection move,
  which caused micro-stutters.

### Fixed
- Moving a photo or a file by holding it no longer selects text at the same time.

## [3.16.2] — 2026-11-28

### Fixed
- Calendar day panel: task titles use two lines instead of being cut, and the time left no longer
  gets cut ("20 …") or glued to the date — in narrow cards the date goes on its own line.

## [3.16.1] — 2026-11-28

### Changed
- **The calendar is back to its single view** (the months/weeks/days switch is gone); it still reaches
  three years ahead.
- **Pen like GoodNotes**: constant width with the mouse (like its ballpoint), real and gentle pressure
  with a stylus, and every stroke is smoothed when you lift — tremble gone, sharp corners kept.
- **Whiteboards on the left of the note**, in a column from first to last, top to bottom.
- **Smoother drag selection**: scrolling is frame-synced and only one thing moves the view, so it no
  longer stutters when you move up or down fast.
- Gentler drift in the note network.
- Small images don't show the hover menu if it doesn't fit; use it inside the opened image.
- Fonts are no longer in Theme and colours: they are only for notes (toolbar font button).

### Fixed
- *One day / Several days* labels are centred in their buttons.

## [3.16.0] — 2026-11-28

### Added
- **Google Calendar on Android**: Settings → Google Calendar → *Connect with Google* picks your Google
  account and syncs both ways, like on PC.

## [3.15.1] — 2026-11-28

### Changed
- The Windows build now includes the Google Calendar key: *Connect with Google* works.

## [3.15.0] — 2026-11-28

### Added
- **Google Calendar** (Settings → Google Calendar, on Windows): connect your Google account in the
  browser and Oganesson syncs both ways — your dated notes appear in Google Calendar (and update or
  disappear with them), and your Google events appear in the Oganesson calendar. It syncs when the app
  opens, every 10 minutes and with *Sync now*. On the phone the Google events already show up through
  your account; connecting from the phone comes next.

## [3.14.1] — 2026-11-28

### Changed
- **New pomodoro tomato**: bigger, at the bottom right, with the theme's colours — a round body, two
  leaves on top and a little screen with the time.
- **Move photos and files by holding them** and dragging (on PC too); the drag handle is gone.
  New attached files go to the end of the note.

### Fixed
- Hovering the pomodoro tomato no longer covers the whole screen.
- Tooltips in the desktop widgets no longer break the window.

## [3.14.0] — 2026-11-28

### Added
- **Calendar remaster**: a sliding *Months · Weeks · Days* switch.
  - **Months**: every month at a glance, with a coloured dot on days that have something; tap one to
    open it.
  - **Weeks**: the month grid as before.
  - **Days**: the day by hours, all-day items on top and timed tasks in their slot, with a line for
    the current time.
- **The calendar reaches three years ahead** (in December 2026, up to December 2029).
- **Desktop widgets** (⋯ → Widgets, on Windows): Oganesson becomes a small always-on-top window with
  upcoming tasks, the month calendar, the pomodoro or your pinned note. Drag it anywhere; one button
  brings the app back.
- **Open .md files with Oganesson**: it appears in "Open with" for Markdown files, with its own icon
  (a page with the logo), and the file becomes a note with its formatting.
- **Markdown and PDF exports include photos** (and whiteboards) inside.

### Changed
- **Smoother text selection**: dragging to the top or bottom edge keeps scrolling smoothly — faster
  the further you go — even if the mouse stays still.
- The AI knows every feature of the app, with the exact menus and steps.

## [3.13.0] — 2026-11-28

### Added
- **Pomodoro tomato**: while a pomodoro is on, a tomato in the theme's colours sits at the bottom
  left with the time inside; tap it to open the pomodoro.
- **Configurable pomodoro**: focus, short and long break minutes, rounds until the long break, and
  whether the next phase starts on its own.
- **Productivity** lists the tasks you completed in the period.
- **Tab** inserts a big 4-space jump (Shift+Tab removes it); in lists it indents.

### Changed
- Calendar-only notes move to Completed 5 minutes after they end.
- After adding a photo, the cursor waits on an empty line below it to keep writing.

### Fixed
- The date picker summary showed "0:00 → 0:00" instead of the days.

## [3.12.0] — 2026-11-28

### Added
- **Several whiteboards per note**: they show at the bottom of the note as rounded square cards with
  a preview. Tap one to open it, tap **+** to add another, and switch between them from the strip at
  the bottom of the whiteboard.
- **Smart linking with AI**: right-click a note → *Link with AI*, or *Suggest with AI* in the link
  window (also from the note's link button). Suggested notes come first, ticked and marked.
- **Vault PIN**: Settings → *Open the Vault with* PIN or password. Change the PIN — or the password,
  if you forgot it — with a code sent to your email.
- **More fonts, now for notes**: 16 fonts. Pick the default note font in Theme and colours, and change
  the font of any text with the new font button in the toolbar. The app itself keeps its font.
- Exporting a note includes its whiteboards in the PDF, or exports a single whiteboard as an image.
  A note that is only a whiteboard exports straight to PNG.

### Changed
- **Pen**: smoother ink with a fountain-pen taper at the start and end of each stroke.
- **Note network**: dragging the background feels like zero gravity — each note has its own inertia
  and angle, drifts a little and floats back.
- **⋯ menu** in groups: Archived/Completed/Trash, Pomodoro/Productivity, AI, Vault, Mods.

### Fixed
- Pen strokes no longer start and end with an "erased" circle.
- The whiteboard title is saved while you type (it was lost when leaving with Esc or switching
  notes, so it never reached other devices).
- **Trash in sync**: notes deleted forever on one device disappear from the other's trash too.

## [3.11.0] — 2026-11-28

### Added
- **Gemini 4 Hydrogen**: Google's newest model is in the model list. It reasons at the "low" level
  (fast answers, fewer tokens), which is the only thinking setting it accepts besides medium/high/xhigh.
- **Mods** (⋯ → Mods): install community `.ogmod` files with themes, note templates, AI actions and
  fonts. Mods are data only — never code — and are validated before installing. Format in
  `docs/MODS.md`.

### Fixed
- Saving a Gemini key with a reasoning model (Gemini 4) no longer fails the quick check because the
  test answer was capped at 8 tokens.

## [3.10.0] — 2026-11-28

### Added
- **Skip through voice notes**: drag the progress bar to any point, or jump 10 seconds back or forward.
- **Disconnect notes** in the note network (right-click a note): tick the connections to remove and
  confirm once.
- **Export the whiteboard as an image** (high-quality PNG) from its right-click menu.

### Changed
- **The note network feels like water**: dragging the background makes the nearby notes drift along
  and settle back smoothly.
- On the phone, the copy/paste menu appears **above the selection with some space**, so the handles
  to select more stay free.

### Fixed
- Selecting text by dragging the mouse down past the bottom no longer jumps up and down in a loop:
  the view now follows the end you are dragging.

## [3.9.0] — 2026-11-28

### Added
- **The whiteboard is a square sheet** with a soft shadow that **grows on its own**, smoothly, when
  your drawing gets close to the edge.
- **Sheet size** (right-click on the whiteboard): normal, large or huge.

### Changed
- **Smoother pen**: the stabilizer adapts to your speed (steady when slow, no lag when fast), and
  pressure strokes are drawn as one continuous filled shape, like real ink.
- **Smoother, more precise eraser**: it cuts exactly where it passes and skips strokes that are far
  away, so it keeps up with your hand.
- The whiteboard shows in the note as a **rounded square card** with a preview, not a full-width
  rectangle.

### Fixed
- The eraser and the scribble-to-erase no longer leave loose dots behind.

## [3.8.0] — 2026-11-28

### Added
- **Fonts**: Theme and colours (Ctrl+,) now has a Font section — System, Serif, Classic, Monospace,
  Condensed and Handwritten — previewed in each font.
- **18 themes**: Ruby, Honey, Glacier and Slate join the list.
- **Friends button** in the top bar, between Settings and ⋯, with a redesigned sheet: a profile card
  with your @name and friend count, coloured avatars and animated lists.
- **Quick, smooth fade when you come back** to the app from the background or the tray (instead of
  the full start-up animation).

### Changed
- The editor's format bar keeps up with the window while you resize it, instead of catching up late.
- The Start menu shortcut is now "Oganesson Notas", so typing "notas" in Windows search finds it.

## [3.7.0] — 2026-11-28

### Added
- **The AI can search the web** (Gemini with Google Search, Claude web search, ChatGPT search) when
  the answer isn't in your notes, and cites its sources.
- **"What did I write today?"**: the AI can read everything you created or edited on a given day.
- **Ask anything about a note** from the note's AI button, besides the quick actions.
- **AI memory**: in the assistant's settings, tell it about yourself and how you want it to answer.
- **The AI knows Oganesson**: ask it how to use any feature.
- **Group by type (AI)** in the sort menu: deliveries, study, practice… together. Only new or renamed
  notes are sent, so it uses very few requests.
- **Similar note warning**: while you write, the app tells you if another note is about the same thing
  (no AI involved). Open it or ignore it for good.

### Changed
- The AI decides where to add text: at the end, or right after the list or section it continues.
- If the chosen model is overloaded twice in a row, the last try uses another model of the same
  provider (e.g. Flash-Lite) instead of failing.

## [3.6.0] — 2026-11-28

### Added
- **Pomodoro** (⋯ menu or Ctrl+K): 25 minutes of focus and 5 of rest, a ring that fills up, rounds,
  and a notification when each phase ends. It keeps running if you close the sheet.
- **Productivity**: tasks done, notes created and focus minutes for the week or the month, with
  animated bars.
- **Tick every box → finish the task**: when all the checkboxes of a task are ticked, the app asks
  whether the task is done.
- **New date picker**: a sliding *One day / Several days* switch, chips for *All day / With time*
  and *To complete*, and a live summary of the dates at the top.

### Changed
- **Tasks don't need completing by default**: a note with dates is a calendar item with reminders.
  Turn on *To complete* in the date picker to get the check button (and the *Done* button in the
  notification). Only those can be overdue.
- **One-day notes** run until 24:00 of that day and say "Today · X left" while the day lasts.
- **Calendar colours follow the folder**: a new task in a coloured folder uses its colour, and
  moving it to another folder updates it (unless you picked a colour yourself).
- Softer, more readable **text highlight**, especially in dark mode.

## [3.5.0] — 2026-11-28

### Added
- **Find in note** (Ctrl+F with a note open): matches highlighted one by one, with ↑/↓ and Enter.
- **New shortcuts**: Ctrl+Tab / Ctrl+Shift+Tab between notes, Ctrl+↑/↓ for the note above or below,
  Ctrl+W closes the note, Ctrl+Q hides or shows the left panel and Ctrl+Alt+O opens the app from
  anywhere. All listed in ⋯ → Keyboard shortcuts.
- **Button to hide the left panel**, at the far left of the list header, with an animation.
- **Markdown while typing**: `# `, `## `, `- `, `1. `, `**bold**`, `*italic*`… become formatting.
- **AI text keeps its format**: lists, checkboxes, headings and bold written by the AI (Gemini style
  Markdown) are converted into real formatting, and it continues an existing list in the same style.
- **Text alignment** button (left, center, right, justified).
- **Note info** in the note's ⋯ menu: author, created, last modified, words and characters.
- Words and characters under the note's date.
- **Last 3 AI conversations** in a history menu. Opening the app starts a new chat.
- **Approve AI changes with the Space bar**.
- Right-click a note: **Send to Vault** and **Remove dates**.
- Rename whiteboard notes from the top bar.

### Changed
- **The AI only asks before deleting**: creating, moving, pinning or changing dates happens right
  away (each change can still be undone from its card).
- Links open with a single click in your default browser.
- Mouse side buttons work everywhere in the app; with a dialog open, "back" closes it.
- Trash and Completed keep the 10 most recent: the 11th is removed.
- No counters next to Trash, Archived and Completed.
- The note's OK button is gone (notes save on their own).
- "Today's summary" moved into the assistant as a suggestion.
- An empty whiteboard is removed from the note when you leave it; its back button is a note icon.
- The calendar's "+N" is a clear badge and only as many lines are drawn as fit in each day.

### Fixed
- Pasting from Gmail/Chrome no longer inserts "SourceURL:…" text.
- Pasting several lines into the title keeps only the first one as the title.
- Days outside the current month are always dimmed in the calendar.
- Dragging a note next to tasks with dates put it in the wrong place.
- The long-press menu on Android can be scrolled on small screens.

## [3.4.0] — 2026-11-24

### Added
- **Approve several AI changes at once**: one list with checkboxes and a single button.
- **Mouse side buttons** (and Alt+←/→) go back and forward through what you had open.
- **Keyboard shortcuts** screen in the ⋯ menu (Ctrl+/), plus Ctrl+H to go home.
- The Oganesson logo takes you back to the main screen.
- **Calendar-style reminders**: one hour before a task ends by default, more options on the last
  day, a separate time for all-day tasks, and *Done* / *Snooze 10 min* buttons.
- **Reminders on PC**: fired by the app from the tray, catching up on what it missed while closed.
  It warns you if Windows has notifications turned off.

### Changed
- The new note icon is the same size as the other icons.

## [3.3.0] — 2026-11-24

### Added
- **Choose your reminders** in Settings → Reminders: every day, every week, one week, three days
  or the day before, at the time you pick, with a live preview and a test button.
- **The AI can edit and delete imported calendar events**, and find them by name.

### Changed
- **New note icon**: a sticky note with a plus.
- **Scribble to erase** now covers much more area, including the gaps between passes.

### Fixed
- Reminders from different notes could overwrite each other.

## [3.2.0] — 2026-11-24

### Added
- **The AI can read your imported calendars**: `.ics` events stay in the calendar and don't count as
  notes, but the AI can look them up, summarize them and plan around them. It can't change them.
- **Agenda for the AI**: it knows what's coming up, what's overdue and which plans clash.

### Changed
- **Smarter search**: ignores accents, matches by words and puts title matches first.
- **Faster answers**: the AI reads several notes and files at once and doesn't analyze the same file twice.
- **Lower usage**: long conversations send only what's needed.
- **Better replies**: straight to the point, always in the app's language, with useful warnings.
- The AI can handle longer tasks and read very long notes to the end.

### Fixed
- Multi-day calendar lines no longer show thin marks between days.
- The AI no longer leaves a blank reply.

## [3.1.0] — 2026-11-24

### Added
- **Scribble to erase** on the whiteboard: scribble over something with the pen and it disappears.
- The whiteboard pointer is now a small dot.

### Changed
- **Calendar**: every line ends at the same place with rounded ends, sits clear of the selected
  day's border and fades softly into the next month.
- **The AI asks before each change**, one at a time, instead of applying several at once.
- The time-left banner is now at the bottom of the note.

### Fixed
- All-day tasks no longer show an end time: they last until the end of the day.

## [3.0.0] — 2026-11-23

Oganesson 3 brings together whiteboards, @usernames and friends, a PDF reader, files in the note
network and an AI that can read everything in your notes.

### Changed
- **Calendar**: straight lines with space between them. Multi-day tasks are one continuous line.
- **32 colors**, and each new task picks the one that stands out most from those in use.

### Fixed
- Large whiteboards could arrive incomplete on another device and leave the note empty there.
- A whiteboard deleted on another device no longer comes back.
- *Add to the end* from the AI panel keeps the note's formatting.
- The link and share windows fit on small phones.

## [2.17.0] — 2026-11-23

### Added
- **Delete a whiteboard** from its card in the note or from the whiteboard's right-click menu. The
  note's text stays, and the whiteboard can be restored from the version history.

### Changed
- **Calendar**: days are further apart, and long tasks now show a line and dot on the first day,
  dots in the middle, and a dot and line on the last day.

## [2.16.0] — 2026-11-23

### Changed
- **Calendar lines**: long tasks have a solid first and last day, longer dashes in between, and
  lines now stack from the bottom of each day.
- The pen and highlighter icons no longer have a border.

### Fixed
- Marking a task as done, or any other edit, is no longer lost when another device's clock is ahead.

## [2.15.0] — 2026-11-23

### Added
- **The AI can analyze the files in a note**: PDFs (including scanned ones), Word, Excel,
  PowerPoint, text files, audio and images, whether they are inside the note or connected to it.
- **Analyze files** in the note's AI panel, and the assistant can open files when you ask about them.

### Changed
- *Summarize* and *Turn into tasks* now also use the note's files.

### Fixed
- Notes that only contain files can now use the AI panel.
- *Replace* is no longer offered on whiteboard notes, where it would have removed the whiteboard.

## [2.14.0] — 2026-11-23

### Added
- **Whiteboard to text** now explains what you wrote and only reads what is new.
- The links of a note also appear below its whiteboard.

### Changed
- **New sign-in screen** with a moving background, animated logo and smoother forms.
- **New AI panel** inside notes, with animated action cards.
- Multi-day calendar lines are now dashed.
- The pen and highlighter icons have a contrasting border.

### Fixed
- **Removing a PDF, audio or file no longer deletes the first letter of the note**, and now removes
  the attachment.
- Voice messages can be played again after they finish.
- The mouse wheel scrolls the whiteboard toolbar with every tool.
- Completing a repeating task or someone else's task now tells you what happened.

## [2.13.0] — 2026-11-23

### Added
- **PDF reader** inside the app, with page navigation and zoom.
- **Connected files**: attach images, voice messages and files to a note without putting them in
  its text. They appear at the bottom with its links and as circles in the network. Available from
  the link button in the editor, right-clicking a note and the network.
- **File index for the AI**: every file has a short code, so the assistant can find it and put it
  in any note.
- **The AI reads whiteboards**: handwriting and drawings, plus a button to turn them into text.
- **Whiteboard**: highlighter, quick colors and sizes, insert image and fit to screen. The selector
  can now resize, stretch and rotate.
- Right-click a calendar day to create a note on it.

### Changed
- **Calendar**: solid lines with no gradients, up to 7 per day, and each line keeps its row.
- Multi-day tasks are split into one segment per day, and single-day tasks are a plain line.
- Smoother pen strokes.
- Shorter labels in the note network.
- Creating a note from the calendar no longer opens the date menu.

### Fixed
- Left-clicking anything in the note network opens it directly.

## [2.12.0] — 2026-11-23

### Added
- **Whiteboard mode**: turn any note into a dotted whiteboard from the top bar. Draw with a mouse,
  touch screen or graphics tablet, with pen colors, size and pressure, an eraser with size and
  pressure, and a lasso that closes on release and selects everything inside. Right-click or
  long-press for paste, copy, cut, duplicate, insert image and more.
- **@usernames and friends**: every account has an @username, you can add friends and share with
  them in one tap, and sign in with your @username and password.
- **Files in the note network**: right-click a note to connect images, voice messages or files.
  They appear as larger bordered circles and open with a click.
- **The AI can reuse attachments**: it can copy images, voice notes and files from one note to
  another.

### Changed
- Completed tasks move to *Completed* after 10 minutes.
- On Android, the keyboard only opens when you tap somewhere to type.
- Shared notes show @usernames instead of email addresses.

### Fixed
- The AI now formats the first line of a note as its title, not the last one.
- Calendar tasks no longer hide behind **+N** when their day has free space.

## [2.11.0] — 2026-11-23

### Added
- **Resize images**: make any image in a note smaller, from 20 % to 100 %, with a live preview. The
  original image is kept and the size syncs across devices.
- **The AI can see images**: the assistant reads the images in your notes, and *Summarize* and
  *Turn into tasks* use them too. Vault notes and notes shared with you are never sent.

### Changed
- **Single-day notes** have one solid color, a smaller line, and take priority in the calendar.
- Thinner calendar lines.
- New animations for calendar lines, calendar import results, all-day dates, image resizing and the
  Settings button.

## [2.10.0] — 2026-11-23

### Added
- **Settings button** next to ⋯, with appearance, data, account and app options.
- **Delete all notes** in Settings. Notes go to the trash, and you can undo it. The Vault and notes
  shared with you are not affected.

### Changed
- **Imported calendar events** now appear only in the calendar, not in the note list or the network.
- **New dates are all-day by default**. Turn off *All day* to set an exact time. All-day reminders
  arrive at 9:00.

### Fixed
- Password recovery now shows why an email could not be sent.

## [2.9.0] — 2026-11-23

### Added
- **Calendar files**: import an `.ics` file from ⋯ → *Import calendar*, or export your pending dated
  notes from *Export notes*. Only current and future events are imported, and importing the same
  file again creates no duplicates.
- **Password recovery**: *Forgot your password?* on the sign-in screen sends a code by email.

### Changed
- **Sharing**: notes are shared with an existing account, and access follows that account.
- Creating an account no longer needs a confirmation email.

### Setup
- Run `supabase/migrations/011_share_by_account.sql` **before** turning off *Confirm email*, and add
  `{{ .Token }}` to the *Reset Password* email template.

## [2.8.0] — 2026-11-23

### Added
- **Single-day notes**: turn on *Only that day* in Dates to pick just a day and time. The bar stays
  hidden until 00:00 that day, the calendar shows only that day, and there is one reminder an hour
  before instead of the 7, 3 and 1-day ones.

### Changed
- **Timeline colors**: a new timeline gets the least used color. Colors you pick are always kept.

### Security
- **Shared files**: a file path written in a note no longer gives access to that file. Only the
  account that owns a file can share it, and removing it from the note removes the access.

### Setup
- Run the updated `supabase/migrations/010_note_sharing.sql` and keep *Confirm email* enabled.

## [2.7.0] — 2026-11-23

### Added
- **Shared notes**: share a note with another account from the editor toolbar, as *can edit* or
  *view only*. Changes arrive live, and you can remove people or leave a note at any time. Only
  the text is shared: folder, pin, dates and trash stay with the owner. If two people write at
  the same moment, the most recent save wins.

### Changed
- The note color now only affects timelines. Notes no longer show a color strip.
- Removed the "2 notes" and "1 link" counters, and "No additional text" under empty notes.
- The ⋯ menu scrolls slower and smoother, with softer opening, hover and press animations.

### Fixed
- **Updates**: reaching GitHub's API limit no longer shows a false connection error.
- Removed the stray `[[` from the "Link note" tooltip.

### Setup
- Run `supabase/migrations/010_note_sharing.sql` to enable shared notes, and keep *Confirm email*
  enabled in Supabase. Shared notes are never sent to the AI assistant.

## [2.6.0] — 2026-11-23

### Changed
- **New editor toolbar**: voice notes, attachments, drawing and AI actions now live next to the
  formatting tools. Smoother hover, press and active animations, an animated color palette, smooth
  wheel scrolling and a highlighted AI button.

### Removed
- **Subtasks**. Existing subtasks are converted into checkboxes inside their note, so nothing is
  lost. AI "turn into tasks", templates and tasks from a photo now create checkboxes too.

## [2.5.0] — 2026-11-22

### Added
- **Ask all your notes**: the assistant searches and reads your notes, answers from them and links
  the notes it used under the answer.
- **AI actions on a note**: summarize, fix writing, translate or turn into checkboxes. You review
  the result first, and replacing a note can be undone.
- **Daily summary** of overdue, today's and upcoming tasks, on demand.
- **Tasks from a photo**: pick an image, review what the AI found and create a note with checkboxes.

### Fixed
- **Privacy**: while the Vault was open, the assistant's task list could include completed Vault
  tasks. Vault notes are now excluded there too.

## [2.4.0] — 2026-11-22

### Added
- **Voice notes** recorded inside a note, with playback.
- **Transcription** of voice notes with your own Gemini or ChatGPT key.
- **PDF and file attachments** up to 25 MB.
- **Drawing**: a canvas with colors, thickness, eraser, undo and redo, also on top of an image.
- **OCR**: extract the text of a photo or screenshot with your own AI key, review it and add it
  to the note.

### Privacy
- Transcription and OCR only run when you ask for them, and are not offered in Vault notes.

### Setup
- Run `supabase/migrations/009_note_files.sql` so attachments sync between devices. Without it
  they keep working on the device where they were added.

## [2.3.0] — 2026-11-22

### Added
- **Repeating tasks**: daily, weekdays, weekly, monthly or yearly. Completing one moves it to its
  next date and resets its steps.
- **Subtasks** with a progress bar.
- **Templates**: meeting, shopping, journal, project and trip, plus your own.
- **Search filters**: date, folder, color, images and tasks.
- **Version history** per note, stored on the device. Vault notes are never included.
- **Export and import**: Markdown and PDF, plus a full backup that can be imported again without
  overwriting newer notes. Backups never contain the Vault.

### Setup
- Run `supabase/migrations/008_tasks.sql` so repeats and subtasks sync between devices. Without
  it they keep working, but stay on the device where they were created.

## [2.2.0] — 2026-11-22

### Added
- **Command palette (Ctrl+K)**: search notes and run any action from the keyboard, also while
  writing in a note. Ignores accents and puts title matches first.
- **Quick note (Ctrl+Alt+N)**: a small floating window to jot something down; when you finish,
  the app goes back to how it was (hidden stays hidden).
- **Share to Oganesson on Android**: text, links and images from any app become a new note.
- **Live AI answers**: text appears as it is written with Gemini, ChatGPT and Claude.
- **Multi-select**: Ctrl+click, or *Select* in a note's menu, then pin, move, archive or delete
  several notes at once, with Undo.

### Fixed
- AI assistant: pressing *Stop* while it was running a tool left the conversation in a state
  that could make the next question fail. *Stop* now also prevents any further changes, and what
  was already changed keeps its Undo.

## [2.1.1] — 2026-11-22

### Changed
- The highlight of the selected note is softer, especially in light themes (a gentle tint
  instead of a block of colour).

## [2.1.0] — 2026-11-22

### Added
- AI assistant: **Stop** button while it answers, **Retry** on errors, **copy** an answer, and the
  conversation is **kept when you close the app** (old changes keep *Open*, not *Undo*).
- New AI tools: **set a note's colour** and **link notes** (they show up in the note network);
  note search now returns a snippet around the match.
- Answers render numbered lists, `code` and headings.

### Changed
- **Prompt caching**: the assistant's instructions no longer contain the date and time (which
  changed on every request and made every question be processed from scratch); the date, time
  and folders now travel with each question. Claude requests also use automatic caching and low
  effort (the recommended setting for chat): faster and cheaper answers.
- Tool descriptions now say *when* to use each tool, which helps every model pick the right one,
  and the instructions were tightened (ask when ambiguous, natural dates, never show ids).
- Temporary errors (rate limit per minute, overloaded service) are retried automatically.
- **Classic light theme**: almost white again (no bluish tint), just slightly dimmed so it does
  not glare.

## [2.0.1] — 2026-11-22

### Changed
- **Classic light theme**: neutral grey-white with no bluish tint, still as dark as in 2.0.
- **Coffee light theme**: back to how it looked before 2.0.
- **Other light themes**: less saturated (softer colours), same darkness as 2.0.
- **Classic dark theme**: the Windows title bar is near-black instead of yellow-tinted.

## [2.0.0] — 2026-11-22

### Added
- **AI assistant: ChatGPT and Claude too.** Besides the free Gemini key, each user can paste an
  OpenAI (ChatGPT) or Anthropic (Claude) API key; one key per provider, stored encrypted on the
  device. Same tools and safety for all three (Vault notes never visible, confirmation to archive
  or delete, Undo on every change). Claude uses Claude Opus 5.5 by default (Sonnet 5.5 and
  Haiku 5.5 to choose), with the server-side fallback on refusals; clear messages for no balance,
  invalid key, rate limits or overload on each provider.
- **Windows: background app with a global shortcut.** Oganesson starts with Windows hidden in the
  system tray (with Open / New note / Quit), closing the window keeps it running (the first time
  it asks), and **Ctrl+Alt+N** anywhere in Windows shows it and opens a new note. Only one copy
  runs: opening it again brings back the running one. *Open when Windows starts* and *Quit
  Oganesson* are in ⋯.

### Changed
- Bottom bar: the AI assistant sits on its own at the far left; *New folder* moved next to
  *New note*.
- Light themes are darker and less glaring.
- README media re-recorded with the new bar and themes.

## [1.8.1] — 2026-11-22

### Fixed
- **AI assistant: misleading "daily limit reached" message right after adding a key.** Google
  answers with the same 429 error when a model has no free quota for the key's project
  ("limit: 0"), when the per-minute limit is hit, or when the daily one is. The app now tells
  them apart, says how many seconds to wait when Google says so, and shows Google's exact reason.
- A key from a Google project with **prepaid billing and no credits left** (HTTP 402) is now
  explained as such (with billing on, the free plan does not apply) instead of looking like a
  rate limit, and the app no longer tries every model in vain.
- *Test and save* now makes a real minimal request (looking up the model did not check quota)
  and, if the chosen model has no free quota, tries the other Gemini models and keeps the first
  one that works.

## [1.8.0] — 2026-11-22

### Added
- **AI assistant with your own Gemini key** (✨ button in the bottom bar, ⋯ → *AI assistant*,
  **Ctrl+J**). Each user pastes their own free Gemini API key from Google AI Studio; it is stored
  encrypted on the device only (flutter_secure_storage) and never uploaded.
  - It uses Gemini function calling to work with your notes: list and read notes and tasks, list
    folders, create notes (title, text, folder, deadline), append text, set or clear dates, mark
    tasks done, pin and move notes. Archive and delete ask for confirmation.
  - **Vault notes are never visible to it** (not listed, not readable, not editable).
  - Every change it makes shows up as a card with *Open* and *Undo*.
  - Guided setup with key test, model choice (Gemini Flash-Lite / Gemini Flash / custom), a
    privacy note, and clear messages for an invalid key, no connection or the free-plan limit.

## [1.7.4] — 2026-11-22

### Changed
- **Note network entrance: the bounce is back, but gentle**. Notes start gathered towards the
  centre of their final places and spread out with a soft spring (about half a second), with
  lower force and top speed than before 1.7.3. The camera is framed on the final layout from the
  start, so there is no jerky zoom.

### Fixed
- **New notes start with the title style again**: any update from the notes repository (for
  example a sync status change) before typing the first letter was treated as a remote change and
  replaced the empty note, dropping the big title format of the first line.

## [1.7.3] — 2026-11-22

### Changed
- **Smooth note network entrance**: the layout is computed before the network is shown, so it no
  longer "explodes" and reshuffles when you open it. Notes now appear in place from the centre
  outwards (growing and fading in), followed by their links and names, and the camera eases
  into position instead of jumping.

## [1.7.2] — 2026-11-22

### Changed
- **Bigger Android app icon**: the logo stroke is now as large as the launcher mask allows (it
  is fitted to the visible circle, so no tip is cut on round or squircle icons) and noticeably
  bolder.
- **Folder hover**: a soft tint of the folder's own colour instead of the heavy grey, fading in
  (220 ms) and out (420 ms) smoothly; the "+" button slides and fades in.

## [1.7.1] — 2026-11-22

### Added
- Image viewer shortcuts on Windows: **Ctrl+C** copies the image and **Ctrl+S** saves it (shown in
  the button tooltips).

### Fixed
- The blinking text cursor is no longer drawn right next to an image (it took the image's height
  and looked huge); it only shows next to text.

### Changed
- Supabase is initialised with the new `publishableKey` parameter (`anonKey` is deprecated);
  `supabase_flutter` ≥ 2.18.
- Code clean-up: no more analyzer warnings besides the SDK-wide `material.dart` notice.

## [1.7.0] — 2026-11-22

### Added
- **Crop images**: full-screen crop editor (free, 1:1, 4:3, 16:9, 3:4), rotate 90°, undo/redo.
  From the image's hover toolbar, its menu (right click / long press) or the full-screen viewer.
- **Move images around the text**: drag an image by its handle (Windows) or long-press and drag
  it (Android); an accent line shows where it will land. *Move up* / *Move down* in its menu.
- **Thumbnails in the list**: notes with images show the first one next to their title.
- New GitHub page: banner with the real app on a PC window and a phone, new animations
  (images, notes) and a "How it works" table.

### Changed
- The full-screen image viewer always shows its buttons (close, crop, copy, save, remove).

### Fixed
- **Notes list animation, for real this time**: on the phone the list was rebuilt every time a
  note was closed, created or deleted, so the whole screen (title, search, folders, rows) played
  its entrance again. The list now stays mounted under the note, and only the note that comes
  in (new, restored with Undo) or goes out animates.
- A pasted image in the middle of a sentence was mixed into that line of text: images now always
  get their own line.
- Crop editor: changing the aspect ratio while the image was still loading crashed.

## [1.6.0] — 2026-11-22

### Added
- **Images in notes.** Paste a screenshot or a copied image with **Ctrl+V**, drop image files
  onto the note (Windows), or use the new image button in the format bar (Android: gallery or
  camera; Windows: pick several files). Images appear instantly with a soft fade, show
  *Uploading…* / *Waiting to upload* while syncing, and on hover offer view, copy, save and
  remove. Tap one to open it full screen: it flies out of the note, zooms with pinch, wheel or
  double tap, and closes by dragging it down or with Esc. Right click / long press for the same
  actions.
  - Photos are compressed in the background (longest side ≤ 2048 px, JPEG); small screenshots
    stay PNG so text stays sharp. GIFs are kept as they are.
  - Stored in a private Supabase Storage bucket, one folder per user (migration
    `007_note_images.sql`), and cached on the device. Without connection (or before the
    migration runs) images stay on the device and upload later.
  - Images of notes deleted for good are removed from the cloud too.
- **Vault password with your account password.** When changing the Vault password you can type
  your account password instead of the current Vault one, and *Forgot your password?* on the
  locked Vault now resets it with the account password (no email code needed).

### Changed
- Deleting or archiving the open note no longer replays the "back to the list" animation: the
  note leaves with its own discard animation (shrinks and fades) and the list, which was already
  there, stays still. The list's entrance animation only plays when the view is first shown.
- Notes that only contain an image are titled *Image*; images don't count for titles or
  previews.
- Android builds now use JDK 21 (CI included).

## [1.5.2] — 2026-11-21

### Added
- **New GitHub page**: banner with the gold logo, buttons in the logo colours, fresh screenshots
  and animated previews (phone tour, startup animation, themes). They are recorded from the real
  app with `flutter test tool/record_gifs_test.dart`.

### Changed
- Note network labels and the note editor use the theme font explicitly (same look as the rest
  of the app).

## [1.5.1] — 2026-11-21

### Added
- **Mobile: Notes button** in the bottom bar, next to Network and Calendar, to go back to the note
  list (on the phone the three views share the screen).

### Changed
- Bigger, centred logo in the startup animation and in the app icon.
- Windows: the startup animation is now seen from the start. The window appears only once it has
  something painted (no white flash) and the animation waits until it is visible; it also covers
  the title bar.

### Fixed
- Mobile: bottom sheets (themes, schedule, trash, archived, completed…) stop below the status bar
  and at most at 90 % of the screen, so they can always be dragged down.
- Untranslated sync tooltips ("Sincronizando…", "Subiendo cambios…").
- `scripts/prepare_windows.ps1` no longer deletes the `test/` folder.

## [1.5.0] — 2026-11-21

### Added
- **Startup animation**: when the app opens, the gold logo line draws itself on the navy
  background like a pen (with a spark at the tip), the name appears and everything fades into
  the app (under 2 seconds; on Windows the title bar stays usable).

### Changed
- The logo's stroke and colours live in `lib/ui/logo.dart`, shared by the startup animation and
  the icon generator.

## [1.4.2] — 2026-11-21

### Added
- Windows keyboard shortcuts: **Ctrl+F** search, **Ctrl+1 / Ctrl+2 / Ctrl+3** notes, calendar and
  network, **Ctrl+,** theme and colours (plus the existing Ctrl+N and Esc). The bottom-bar
  tooltips show them.

## [1.4.1] — 2026-11-21

### Fixed
- Light mode: remaining-time texts in light colours (yellow, mint…) were hard to read; they are
  now darkened for light backgrounds while keeping their hue (notes list, calendar panel and the
  Android widgets).

## [1.4.0] — 2026-11-21

### Added
- **Four new Android widgets** (six in total):
  - **Tareas** (2×2 / 4×2 / 4×4): today's tasks first, then upcoming ones, with their fuse. Tap
    to open the calendar.
  - **Próxima tarea** (2×1 / 2×2): the most urgent task with a big countdown and its fuse. Tap to
    open that note.
  - **Notas fijadas** (4×2 / 4×4): your pinned notes (or the most recent ones). Tap to open the
    app.
  - **Accesos rápidos** (4×1): New note, Calendar, Network and Search buttons in the theme colour.
  Only the widgets you have on the home screen are drawn, and they refresh when you reopen the
  app.
- **Four new themes**: Sepia (warm paper, easy to read), Nórdico (cool blue-grey), Neón (magenta
  and cyan on black) and Matcha (soft green tea).
- **New logo**: a continuous gold line with two loops on a navy gradient, without the outer
  border (Windows, Android adaptive icon and README).
- Automated tests are now part of the repository and run before every release build.

### Changed
- **Light mode is easier on the eyes**: no pure-white surfaces (background and cards are toned
  down for every theme) and secondary text and separators have more contrast.
- Time fuses and calendar task lines are deeper in light mode so they stand out.

## [1.3.4] — 2026-11-21

### Fixed
- Calendar task lines change colour smoothly again: each day is a gradient from the colour at
  its start to the colour at its end (using the task's real times), and the time that has
  already passed is drawn slightly darker (today splits at the current time).
- *Sign out* was unreachable: the ⋯ menu was taller than the window. The menu now fits the
  screen (scrolling inside if needed) and has a sign-out button next to the account at the top.

## [1.3.3] — 2026-11-21

### Fixed
- Swiping a note no longer shows a square block: the rounded background pill is drawn whole
  behind the row instead of using the (rectangular-clipped) swipe background.
- Drag & drop: no more boxes when dragging — drop zones only show the insertion line, like
  between notes, and the list no longer shifts when a drag starts. Drop on the top or bottom
  half of any note (also in other folders) to place it before or after it; drop at the very top
  of the list to pin, at the very bottom to leave it without folder.
- Calendar: day numbers were off-centre (the today circle went outside its cell); they are
  centred again.

### Changed
- Android calendar widget: the 4×2 size shows today's tasks on the left (then upcoming ones)
  and the month on the right; 4×4 shows today's tasks too.

## [1.3.2] — 2026-11-21

### Changed
- Rounded swipe backgrounds: archiving / deleting now shows a rounded pill sliding over a
  rounded tinted background (no square corners).
- Better drag & drop: drop a note on the top or bottom half of another note to place it before
  or after it (the insertion line shows where), including notes inside other folders or in
  *Sin carpeta*, so you no longer have to aim at the folder name. The list scrolls by itself
  when you drag near the top or bottom edge, and the dragged note follows the cursor.

### Fixed
- Windows: the time bar inside a note lagged behind when resizing the window; it now resizes
  in the same frame (and the window repaints every frame while resizing).

## [1.3.1] — 2026-11-21

### Fixed
- **Android in-app update** failed with *"Permission denied: MANAGE_EXTERNAL_STORAGE"*: the APK
  is now downloaded to the app's internal cache, which the installer can open without extra
  permissions. If installing still fails, the update dialog offers *Download in the browser*.
  (Phones on an older version must install this one manually once, from the Android download.)

### Changed
- New right-click menu for text (cut, copy, paste, select all) in the editor and every text
  field: icons, keyboard shortcuts, hover highlight and an animated entrance.
- Swipe backgrounds (delete / archive) use soft theme tints instead of bright red / accent.
- Cleaner hover: note rows highlight as a rounded inset pill with a smooth fade.
- Less space between the sort menu and *Fijadas*.
- Calendar: task bars are continuous across consecutive days.
- The colour sheet no longer shows the fuse preview.

## [1.3.0] — 2026-11-21

### Added
- **Archive**: swipe a note to the left to archive it (it asks first, like deleting, and can be
  undone). Archived notes are in the new *⋯ → Archivadas* section (unarchive or delete).
- **Drag & drop**: drag notes up or down (mouse drag on desktop, long press on Android) to move
  them into a folder, out of it (*Sin carpeta*), to *Fijadas*, or to another position. Folders
  light up and open when you hover a note over them. Reordering switches the list to the new
  *Personalizado* (custom) sort, which is synced.
- Supabase migration `006_archive_order.sql` (`notes.archived`, `notes.position`).

### Changed
- Swipe right deletes, swipe left archives.
- The **calendar** is now the default view in the right panel when no note is open.
- New **⋯ menu**: account header with the app version, sections (Notes, Appearance, Account),
  counters, subtitles and a staggered animated entrance.
- **Smooth mouse-wheel scrolling**: the notes list, the editor, the calendar and the date sheet
  glide instead of jumping.
- **Date picker**: new time wheel (hours and 5-minute steps) that turns smoothly with the mouse
  wheel; the remaining time and duration are now rounded correctly ("quedan 6 h 25 min",
  "dura 2 d", "vence ahora").
- The "Notas" title above the list was removed (only the sort menu remains).

## [1.2.1] — 2026-11-21

### Added
- **More note colours**: 21 instead of 9 (Red, Peach, Sand, Olive, Forest, Turquoise, Blue,
  Lavender, Purple, Fuchsia, Coffee and Slate added), each with its own time fuse. Existing
  colours keep their values.

## [1.2.0] — 2026-11-21

### Changed
- **Folders like Zen browser**: folders now live inside the notes list as collapsible groups
  (chevron, folder icon and colour, note count). Open one to see its notes indented under a
  guide line; hover for a quick *new note here* button, right-click for options. Open folders
  are remembered and searching opens the ones with matches. The folder chips row is gone.
- New **context menu** (right click on a note or folder): header with the name, grouped
  options with icons, soft hover highlight and a smooth scale/fade in and out from the cursor.
- **Pop-up notifications** (undo delete, updates, password changes…) now animate in and out.
- **Date picker**: days react on hover, months slide when changing, the range has rounded
  ends, and quick presets (Today, Tomorrow, In a week, In a month).
- **Network view**: hovering a note animates the highlight (the node grows with a halo, its
  links light up and the rest fades smoothly).
- The note / link / pending-task counter moved to the bottom-right corner of the window.

### Fixed
- Narrowing the left panel no longer overflows (the title scales down).
- Missing English translations ("Pinned", "All", "Calendar"…).

## [1.1.0] — 2026-11-21

### Added
- **Note network** (like Obsidian's graph view): right-click a note (long press on Android) →
  *Enlazar con otras notas…* to connect it with other notes, or *Crear subnota enlazada* to
  create a linked sub-note. The link button in the formatting bar opens the same picker. A new
  **Network** view in the bottom bar shows every note as a node and every link as a line: zoom,
  pan, drag nodes, hover to highlight a note and its neighbours, tap to open it. Each note lists
  its links and backlinks at the bottom.
- **In-app updates**: the app checks GitHub Releases on startup and offers the new version. On
  Windows it downloads the installer, updates silently and reopens; on Android it downloads the
  APK and opens the system installer. Also available from *⋯ → Buscar actualizaciones*.
- *⋯* menu: **Invítame a un café** (Buy Me a Coffee donations) and **Código en GitHub**.
- Android calendar widget in **three sizes**: 2×2 (month), 4×2 (month + tasks) and 4×4 (month +
  task list). It adapts when resized.
- **Vault** (only in *⋯ → Vault*): notes protected by a master password, in their own screen
  (new note, add existing notes, right-click → remove from the Vault). Vault notes never show
  in the normal lists, search, calendar, network or Android widgets (their reminders say
  *"Nota del Vault"*). It locks itself silently after 5 minutes without use. The password is
  stored only as a salted PBKDF2-SHA256 hash and synced through Supabase.
- **Change passwords** from *⋯* by typing the current one: the account password and the Vault
  password. (Vault reset by email code is built in but off until custom SMTP is configured:
  `--dart-define=EMAIL_CODES=true`.)
- **Completed** (*⋯ → Completadas*): tasks completed more than 3 days ago leave the notes list
  by themselves and are kept there for 30 days (restore or delete), then go to the trash.
- **English**: the app is now available in Spanish and English (*⋯ → Idioma*; defaults to the
  system language).
- Sort notes by **last modified**, **creation date** or **name** (remembered), from a new
  animated sort menu.

### Changed
- Swipe to delete now asks *"¿Eliminar «note title»?"* in the middle of the screen first.
- Task cards: cleaner hover effect (soft theme-coloured border, light shadow and tint instead of
  a flat grey overlay).
- Windows: redesigned title bar, now a separate strip tinted with the theme colour with a
  divider line, dimmed while the window is unfocused.
- Formatting bar: scrolls with the mouse wheel or by dragging, and fades at the edges when more
  buttons are hidden.

### Fixed
- Android calendar widget looked transparent: it now has a solid rounded background in the theme
  colour, and the task list only shows as many tasks as fit.
- Calendar: "bottom overflowed" stripes when the window (or phone screen) was small; day cells
  now have a safe minimum height and the month scrolls instead.
- Network and calendar buttons stayed highlighted after opening a note; tapping them with a note
  open now goes back to that view.
- Network view: dragged nodes could be drawn over the rest of the app; the header is now its
  own bar, the graph area is clipped below it, the *Sueltas* / *Centrar* buttons sit at the
  bottom left, and the graph is framed while it settles.
- Switching between *All*, *Network* and *Calendar* no longer replays the list animation when
  the list shows the same notes.

## [1.0.0] — 2026-11-21

### Changed
- Renamed the app to **Oganesson** (repository: *Oganesson TakeNotes*).
- New minimalist icon: a straight note with the element symbol **Og** and atomic number 118.
- Windows: the system title bar is replaced by a custom one (drag to move, double-click to maximise, own minimise / maximise / close buttons), like Chrome.
- New notes start with a big title line again; plain-text notes show their first line as a title.
- Removed the time-grouped "temporary" list: in calendar mode the left panel shows your regular notes.
- Documentation, workflows and scripts translated to English.

### Added
- Windows installer (**Oganesson-Setup.exe**, per-user, Start menu entry, uninstaller) alongside the portable zip.
- Direct download buttons in the README and release notes generated from this changelog.

## [0.7.0] — 2026-11-21

### Added
- **Trash**: deleted notes are kept for 3 days (restore, delete forever, empty trash) and then purged automatically.
- **Calendar widget** for Android (4×2): current month plus upcoming tasks sorted by deadline.
- 10 colour themes (Cereza, Medianoche, Café, Grafito and Aurora added), each with light and dark mode.

### Changed
- Top bar only shows *All* and your folders; **calendar** and **new folder** moved to the bottom bar next to *new note*.
- Reminders only fire when 7 days, 3 days and 1 day are left, titled *"Recordatorio: …"*.
- The undo bar after deleting closes by itself after 3 seconds.
- Back to the retro animated title; new cleaner icon.

## [0.6.0] — 2026-11-21

### Added
- Custom colour per note; it also tints the note's fuse bar and its calendar bars.

### Fixed
- Mobile editor: removed the overlapping back label and moved secondary actions into a "more" menu.
- Mobile calendar: everything in a single scroll so nothing overlaps.
- Windows: minimum width of 760 px so the layout never switches while resizing; lighter repaint after resizing.

## [0.5.0] — 2026-11-21

### Added
- **Fuse-style time bar**: gradient from mint to red with an animated spark at the tip.
- Resizable panels (list | editor and calendar | tasks) that remember their width.
- Date picker with a mini calendar (start → end range) and a 24 h time wheel.
- Custom editor toolbar: paragraph styles, bold / italic / underline / strikethrough, lists, checklists, quote, code and a curated colour palette.
- New app name and icon (*BabuNotes*).

### Changed
- Redesigned calendar: left-aligned month header, grid filling the available height, day panel with weekday and task count.
- Cleaner UI: chips without clipped shadows, better contrast on cards.

## [0.4.0] — 2026-11-21

### Added
- **Folders** synced across devices.
- **Rich text editor** based on flutter_quill.
- **Temporary notes** with a deadline and reminders (flutter_local_notifications, Android + Windows).
- **Calendar** covering the current month ± 3 months, with a bar for every task.
- Retro animated title.

### Changed
- Fewer rebuilds while resizing the window (cached panels, repaint boundaries).

## [0.3.0] — 2026-11-21

### Added
- 5 colour themes with light and dark mode and animated switching; the Android widget follows the theme.
- Undo after deleting a note, with a collapsing delete animation.
- Automated Windows window test that takes screenshots in CI.

### Fixed
- The "OK" button in the editor is vertically centred.

## [0.2.0] — 2026-11-21

### Added
- Animations: iOS-like note transitions, staggered list, bouncy buttons, hover effects.

### Fixed
- Windows: the open note is kept when the window crosses the narrow/wide breakpoint; minimum window size; window opens centred.

## [0.1.0] — 2026-11-21

### Added
- First version: Flutter app for Android and Windows.
- Real-time sync with Supabase, offline cache, sign up / sign in.
- iPhone-style notes list and editor (pinning, search, swipe to delete).
- Android 2×2 home-screen widget with the latest note and a *New note* button.
- GitHub Actions builds the APK and the Windows app and publishes a release.
