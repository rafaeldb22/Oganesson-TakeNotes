<p align="center">
  <img src="docs/banner.png" alt="Oganesson TakeNotes" width="100%">
</p>

<p align="center">
  Notes that live on your phone <b>and</b> your PC — synced in real time.<br>
  Folders, rich text, <b>photos and screenshots</b>, deadlines with reminders, a calendar, a note network, a Vault and home-screen widgets.<br>
  In Spanish and English.
</p>

<p align="center">
  <a href="https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest/download/Oganesson-Setup.exe">
    <img src="https://img.shields.io/badge/Download-Windows%20installer-C9993F?style=for-the-badge&logo=windows&logoColor=white" alt="Download for Windows">
  </a>
  &nbsp;
  <a href="https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest/download/Oganesson.apk">
    <img src="https://img.shields.io/badge/Download-Android%20APK-C9993F?style=for-the-badge&logo=android&logoColor=white" alt="Download for Android">
  </a>
  &nbsp;
  <a href="https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest/download/Oganesson-Windows-portable.zip">
    <img src="https://img.shields.io/badge/Download-Windows%20portable-243049?style=for-the-badge&logo=windows&logoColor=white" alt="Windows portable zip">
  </a>
</p>

<p align="center">
  <a href="https://buymeacoffee.com/rafaeldb">
    <img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee">
  </a>
</p>

<p align="center">
  <a href="https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest"><img src="https://img.shields.io/github/v/release/rafaeldb22/Oganesson-TakeNotes?label=latest&color=C9993F" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/platforms-Windows%20%7C%20Android-243049" alt="Platforms">
  <img src="https://img.shields.io/badge/built%20with-Flutter-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/sync-Supabase-3ECF8E?logo=supabase&logoColor=white" alt="Supabase">
</p>

<p align="center">
  <img src="docs/screenshot-windows.png" width="49%" alt="Notes and calendar (dark)">
  <img src="docs/screenshot-calendar.png" width="49%" alt="Note editor (Sepia light theme)">
</p>

## New in 5.0

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/dates.gif" alt="The Dates sheet: summary card with countdown, one day / several days switch, quick times and the calendar"><br><sub><b>New Dates sheet</b> — a live countdown on top, quick times, and press-and-drag to pick several days</sub></td>
    <td align="center" width="50%"><img src="docs/smart-dates.gif" alt="Typing 'Dentista mañana a las 5' in the quick note shows a 'tomorrow, 17:00' chip"><br><sub><b>Dates in plain words</b> — "Dentist tomorrow at 5" becomes a task for tomorrow at 17:00, in Spanish or English</sub></td>
  </tr>
</table>

- 📅 **Year, Month and Week calendar** with an **hourly day panel** like Google Calendar, a current-time line and colours that follow your theme.
- 🗓️ **Events**: calendar-only items (tap a day or a free hour), separate from tasks. Google Calendar and `.ics` imports come in as events.
- 🎨 **Nine shades of your theme** for notes (blues in a blue theme, browns in Coffee), also from the Dates sheet.
- ✨ **The AI plans around your calendar** and groups what it did into one card you can open, with **Undo all**.
- ⚡ **Lighter and fixed**: typing no longer redraws the whole app, one bad note can't block sync any more, and timed tasks end at their time, not at midnight.

Full list in the [changelog](CHANGELOG.md).

## See it in action

<table>
  <tr>
    <td align="center" width="62%"><img src="docs/images.gif" alt="Images: hover actions, full-screen viewer with zoom, move below the text"><br><sub><b>Images</b> — paste screenshots with Ctrl+V, view them full screen with zoom, crop them and move them around the text</sub></td>
    <td align="center"><img src="docs/notes.gif" alt="Phone: a new note slides in, delete and archive with a swipe"><br><sub><b>Smooth notes</b> — only the note that comes or goes moves; swipe to delete or archive</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/themes.gif" alt="Themes"><br><sub><b>14 themes</b>, each with a soft light mode and a dark mode</sub><br><br><img src="docs/startup.gif" width="70%" alt="Startup animation"><br><sub><b>Startup</b> — the logo draws itself</sub></td>
    <td align="center"><img src="docs/mobile.gif" alt="Phone: notes, calendar and note network"><br><sub><b>On the phone</b> — notes, calendar and the note network</sub></td>
  </tr>
</table>

<sub>Everything above is recorded from the real app by `flutter test tool/record_gifs_test.dart` (demo notes, no mock-ups).</sub>

## Install

### Windows
1. Download **[Oganesson-Setup.exe](https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest/download/Oganesson-Setup.exe)** and run it.
2. Windows SmartScreen may warn because the app is not code-signed: click **More info → Run anyway**.
3. It installs for your user only (no admin rights) and adds a Start menu entry. Uninstall from *Settings → Apps*.

Prefer no installer? Grab **Oganesson-Windows-portable.zip** from the [latest release](https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest), unzip it and run `Oganesson.exe`.

### Android
1. Download **[Oganesson.apk](https://github.com/rafaeldb22/Oganesson-TakeNotes/releases/latest/download/Oganesson.apk)** on your phone and open it.
2. Allow installing apps from that source when Android asks (and choose *Install anyway* if Play Protect shows a notice).
3. New versions install on top of the old one — your notes stay in your account.

Sign in with the **same account** on every device and your notes sync automatically.

## Features

- **Notes** — rich text, checklists, images (Ctrl+V screenshots, crop, full-screen zoom), nested folders, pinning, swipe to delete/archive, 3-day trash.
- **Tasks & calendar** — start and deadline with a "fuse" bar, several reminders per task, Year/Month/Week views, events, dates written in words.
- **Note network** — link notes or create sub-notes and explore them as a live graph.
- **Vault** — notes behind a master password that locks itself after 5 minutes and is never sent to the AI.
- **AI assistant** — bring your own key (free **Gemini**, **ChatGPT** or **Claude**). It reads your notes and calendar, creates and edits tasks, accepts photos and files, asks before every change and everything can be undone. Keys stay encrypted on your device.
- **Pomodoro** — floating tomato on PC, notification with progress bar on Android, synced between devices.
- **Sync** — real-time between Android and Windows through Supabase, works offline.
- **Windows** — lives in the tray, starts with Windows, **Ctrl+Alt+N** quick note from anywhere, Ctrl+K command palette, every shortcut in Ctrl+/.
- **Android** — home-screen widgets: month calendar, week, tasks, next task, pinned notes, quick actions.
- **Look** — 14 themes with light and dark modes, with 9 shades of the theme colour for notes. Spanish and English.
- **Updates** — the app checks GitHub Releases and updates itself in one click.

Open source: if you like it, you can [buy me a coffee](https://buymeacoffee.com/rafaeldb) ☕

## Build from source

**New PC?** One script installs everything (Git, Visual Studio 2022 C++ workload, Flutter, Claude Code), clones the repo and prepares the Windows project — run it in PowerShell (not as admin):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/setup_dev_windows.ps1
```

Requirements: Flutter (stable, 3.50+), Git. For Windows builds: **Visual Studio 2022** with *Desktop development with C++* (MSVC 14.52 / VS 2026 cannot build the Windows notifications plugin yet) and Windows **Developer Mode** enabled (`start ms-settings:developers`), which Flutter needs for plugin symlinks.

```powershell
# Windows
./scripts/prepare_windows.ps1
flutter run -d windows
```

```bash
# Android (device or emulator connected)
bash scripts/prepare_android.sh
flutter run
```

`android/` and `windows/` are generated by the scripts with `flutter create`; the custom Android files (widgets, manifest) live in `platform/android/` and are copied on top.

Run with sample data and no account: `--dart-define=DEMO=true`.

### Backend
The app uses a Supabase project (URL and publishable key in `lib/config.dart`; access is protected by Row Level Security). To use your own project, run the SQL files in `supabase/migrations/` in order and replace the values in `lib/config.dart`.

## Project structure

```
lib/
  main.dart                   app start, Windows window setup, theming
  config.dart                 Supabase URL + publishable key
  models/note.dart            Note and Folder models
  data/notes_repository.dart  local cache, sync queue, realtime, trash
  data/reminders.dart         scheduled notifications (Android + Windows)
  data/widget_bridge.dart     data for the Android widgets
  ui/                         screens: list, editor, calendar, sheets, themes, title bar
platform/android/             Android widgets (Kotlin + XML) and manifest
supabase/migrations/          database schema, RLS policies and realtime
installer/oganesson.iss       Windows installer (Inno Setup)
.github/workflows/            CI: builds APK + installer and publishes releases
```

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Privacy

See the [privacy policy](docs/PRIVACY.md) (Spanish and English).
