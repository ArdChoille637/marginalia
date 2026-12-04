# Encryption-ready rules (2026-12-04)

**Michael, 2026-12-04:** "Skip the encryption steps now but make sure that code moving forward is compatible with the eventual encryption sweep."

The encryption sweep will put a folder inside an encrypted disk image that opens with Touch ID. The design is in `docs/FOLDER-LOCK.md` on branch `folder-lock`, and the unfinished code is parked there too. For the sweep to work, nothing about the writing may live outside the folder. Every change from now on follows these rules. `tools/check-encryption-ready.sh` checks the ones a script can check. Run it before every merge into master.

## The rules

1. **Your writing stays inside the folder.** This covers:
   - the text and the lines;
   - headings, titles and file names;
   - words picked out of the text;
   - stress marks and meter choices;
   - claims, review results, vectors and metrics.

   All of it is stored only in the folder's database (`.marginalia/app.sqlite`, via `Workspace.dataFolder()`) or in files inside the folder. It is never stored in any of these:
   - preferences (`UserDefaults`, `@AppStorage`);
   - `~/Library` (Application Support, Caches);
   - temporary folders;
   - logs (`print`, `os_log`, `Logger`);
   - the pasteboard, unless you copied something yourself.
2. **Preferences hold how the app looks and behaves, nothing else.** That means theme, font, sizes and on/off switches. They never hold text or file names. Two exceptions exist today, and the sweep fixes both:
   - `folderPath`: the sweep turns it into the lock's open place;
   - `lastFile`: the sweep moves it into the database's `meta` table.
3. **Paths in the database are relative to the folder** (`relativePath`), never absolute. A locked folder may open at a different place each time.
4. **One door to the folder.** Files are opened, saved, renamed and listed only through `Workspace` and `AppModel.open(folder:)`, never by building a path somewhere else. The sweep adds its unlock check at that one door.
5. **The folder can vanish at any moment.** Relocking, sleep or an unplugged drive can take it away. Code that reads or writes it must fail quietly:
   - no crash;
   - no write that recreates the folder's path outside the image;
   - no backup copy saved anywhere else.
6. **The database must be closable.** There is one `AppDatabase` per open folder. No code keeps its own SQLite connection, and no code holds file handles open after use. The sweep adds `close()`, and it can then trust that nothing else is still using the database.
7. **No new helper writes outside the folder.** Read-only resources are fine because they hold none of your writing: the pronouncing dictionary in the app, and the word lists and models in the build kit on ExtSSD.
8. **No new place that remembers titles.** Don't add recent-documents lists (`NSDocumentController.noteNewRecentDocument`), Handoff or `NSUserActivity`, or Spotlight items (`CSSearchableItem`). Don't add any window title that state restoration would save.

## Known leaks today (for the sweep, not now)

- `folderPath` and `lastFile` in preferences (rule 2).
- Window restoration saves the window title (the document's name) in `~/Library/Saved Application State`. The sweep turns it off while a locked folder is open.
- Spotlight can index an open image. The sweep's plan covers this (`FOLDER-LOCK.md` §9.2).
- Obsidian keeps its own cache outside the folder. Marginalia can't lock that.

## Where the work that runs now stands

- **Beat view:** meter choices (`beat_choice`) and stress marks (`stress_mark`) are kept in the folder's database, keyed by relative path. `beatsShown` in preferences is an on/off switch. This meets the rules.
- **research/27 (meter detection):** changes the scanner only and stores nothing.
- **Detection wired into the beat view (2026-12-04):** stores nothing. A suggested meter is worked out again from the text and kept only in memory, by the poem's opening, while the file is open; opening another file empties it. It is never written to `beat_choice`, to preferences, or anywhere else. Only "Use this meter", your own choice, stores a meter, in `beat_choice` like any choice. No new preference key, no logging, no file written.
