# Locked folders — design v1 (2026-12-04)

Status: **design only, no code yet.** Source: [DECISIONS.md](../DECISIONS.md), 2026-12-04, "Lock and encrypt a folder" (Michael confirmed the plan). This page says how it will work, what it protects, and what it doesn't. Code comes after this page is committed.

## 1. The idea in one paragraph

You choose a folder to lock. Marginalia copies it into an **encrypted disk image**: a single file on your disk that macOS can open like a USB stick. It's made with the Mac's own `hdiutil`, AES-256, nothing downloaded. The image's password is a long random one that Marginalia makes. It's kept in your **login keychain**, and Marginalia only reads it after **Touch ID (or your Mac password)** says it's you. While the folder is unlocked, your Markdown files are ordinary files at a fixed place on the Mac, so Obsidian and Finder can open them. While it's locked, the image is closed and nothing can read them, Marginalia included.

True passkeys (WebAuthn) are out: they need a paid Apple developer account and a website. Touch ID on this Mac does the same job locally.

## 2. Words used on this page

| Word | Meaning |
|---|---|
| **image** | The encrypted file that holds the folder (`Something.sparsebundle`). Copying it is harmless: without the password it's noise. |
| **lock name** | A short name you choose for the locked folder. It's used for the image file, the volume and the place it opens. **It can be seen while locked**, so it defaults to a plain name (`Locked folder`, `Locked folder 2`, …) and never to the original folder's name. |
| **open place** | Where the files show up while unlocked: `~/Locked Folders/<lock name>`. The same path every time, so Obsidian finds it again. |
| **recovery key** | The image's password, shown to you once when the lock is made, for you to write on paper. Section 7 says why it's the password itself. |
| **lock ID** | A random ID (UUID) that names the lock in preferences and the keychain. It contains no names. |

## 3. Making a lock

From **File → Lock This Folder…** (or Settings → Locked Folders). If the folder is open in Marginalia, Marginalia saves your work and closes the folder's database first, so the copy is clean.

### 3.1 First sheet: what will happen

Before anything is written, a sheet shows:

- the folder, its file count and its size;
- the lock name (editable, with the line "This name can be seen while the folder is locked");
- where the image will go (default: beside the original folder; you can choose another place). Avoid iCloud Drive and Dropbox for the image: syncing an image while it's open can damage it;
- the open place (`~/Locked Folders/<lock name>`);
- anything that **won't be protected**: shortcuts (symbolic links and aliases) that point outside the folder. The shortcut is copied, but the file it points to stays where it is, unlocked;
- "If Obsidian has this folder open, close that vault first." (If Obsidian writes during the copy, the check in 3.4 fails and nothing is moved; it's only a nuisance, not a risk.)

Buttons: **Continue** and **Cancel**. Cancel leaves everything as it was.

### 3.2 Second sheet: the recovery key

Marginalia makes the password from the Mac's secure random source (`SecRandomCopyBytes`): **30 characters in 6 groups of 5**, for example `7KQ2M-XW4PD-…`. It uses only letters and digits that are hard to mix up (Crockford's base 32: no I, L, O or U), which gives 150 random bits.

The sheet says, in plain words:

> **Write this down and keep it somewhere safe.** It's the only way into this folder if your keychain is ever lost or reset. Marginalia shows it once and never again. Anyone who has this key and a copy of the image can read the folder.

To continue you type the **last group** back in. This is a check that you have it, not a security step. Cancel here: nothing has been made yet.

### 3.3 Making the image

In this order. If any step fails, the steps before it are undone and nothing of yours is touched:

1. Save the password in the login keychain (section 6). If that fails, stop.
2. Create the image:
   `hdiutil create -type SPARSEBUNDLE -fs APFS -encryption AES-256 -stdinpass -size <max> -volname <lock name> <image path>`
   - **Sparse bundle**, not sparse image: `man hdiutil` recommends sparse bundles for anything kept long-term. It is a folder of small pieces ("bands"), so a backup copies only the pieces that changed.
   - **AES-256** is named outright, since `hdiutil`'s default is AES-128.
   - **APFS, not case-sensitive**, the same as the Mac's own disk, so Obsidian links behave the same.
   - **Size** is the largest it can grow to: 20 GB or four times the folder, whichever is bigger. It only takes up the space actually used, and `hdiutil resize` can raise it later.
3. Open it once in the usual place (`/Volumes/<lock name>`, hidden from Finder with `-nobrowse`) and turn Spotlight off for it (section 9.2). Set the top folder to owner-only (permissions 700, set through `FileManager`), so other user accounts on this Mac can't read it while it's open.
4. Close it, then open it at the open place (section 4, step 5).

### 3.4 Copying and checking every byte

1. Copy everything in the folder into the image, hidden files included (`.marginalia/`, `.obsidian/`, `.git/`). Use `FileManager`, which keeps dates and permissions. Shortcuts are copied as shortcuts, not followed.
2. **Check every file.** For every regular file, read the original and the copy in chunks and compare their **SHA-256**. Also check that:
   - the list of files and folders is the same on both sides, with nothing missing and nothing extra. Spotlight's and the volume's own entries at the top of the image (`.Spotlight-V100`, `.fseventsd`, `.metadata_never_index`) don't count;
   - every size matches;
   - every shortcut points to the same place.
3. Write down each original file's size and modified date at the moment it passed.

If anything differs, **stop**. Nothing goes to the Trash. The sheet lists the first files that differed. The image is closed and left where it is, and you get a button to move the unfinished image to the Trash.

### 3.5 Third sheet: the original goes to the Trash (only when you click)

Just before the sheet appears, Marginalia checks the size and modified date of every original file again. Any file that changed since its check is checked again. Then:

> **All 214 files were copied into the locked folder and checked byte for byte.**
> Move the original folder to the Trash?
> It stays in the Trash until you empty it. **Until then, anyone using this Mac can still read the unlocked copy there.** Time Machine backups made before today also still hold the unlocked files.

Buttons: **Move Original to Trash** and **Keep the Original**.

- Marginalia uses `FileManager.trashItem`, the same as dragging to the Trash in Finder. **It never deletes anything permanently**, and it never empties the Trash.
- If the disk has no Trash (some network or external drives), `trashItem` fails. The original stays where it is, and Marginalia tells you so and shows it in Finder.
- **Keep the Original** leaves both. The sheet then says plainly that the unlocked copy is still readable.

### 3.6 Afterwards

The locked folder is open at the open place, and Marginalia opens it there. If the folder was an Obsidian vault, Obsidian still points at the old place, which is now in the Trash. Open `~/Locked Folders/<lock name>` once in Obsidian ("Open folder as vault"). From then on it's the same path every time.

## 4. Unlocking

From the locked-folders list (in the folder menu and in Settings), or the **Unlock** button that Marginalia shows at launch when the last folder you had open was a locked one. Marginalia never asks for Touch ID on its own: it waits for you to click.

1. **Touch ID.** `LAContext().evaluatePolicy(.deviceOwnerAuthentication, …)`. The Mac shows Touch ID, or the Mac password if there's no finger reader (lid closed, an external keyboard without one). The reason line says "open your locked folder", with no folder or file names. Cancel or a failure: nothing happens.
2. **Read the password** from the keychain, by lock ID (section 6). If it isn't there, Marginalia offers **Unlock with Recovery Key** (section 7).
3. **Already open?** `hdiutil info -plist` lists every open image. If this image is already open (say Marginalia crashed), Marginalia just uses it.
4. **Make the open place.** Create `~/Locked Folders/<lock name>` if it isn't there. If it exists and **isn't empty** (Obsidian sometimes writes its settings into a folder it can't find), Marginalia won't open the image on top of it, which would hide those files. It shows what's there and asks you what to do.
5. **Open the image:**
   `hdiutil attach -stdinpass -nobrowse -noautoopen -mountpoint ~/Locked\ Folders/<lock name> <image>`
   - **`-stdinpass`**: the password goes in through a private pipe from Marginalia to `hdiutil`, ending in a zero byte, and the pipe is then closed. It never appears in the command (where any app could see it with `ps`), never in an environment variable, and never in a file. `man hdiutil` gives that reason for `-stdinpass`.
   - **`-nobrowse`**: no icon on the Desktop or in Finder's sidebar. The files are still at the open place for Finder and Obsidian.
   - **Same path every time**, because `-mountpoint` is fixed. The open place has to be on the Mac's own disk. In a test on 2026-12-04, opening at a place on the external SSD failed with "Permission denied", and the same image opened fine at a place on the internal disk. (The image file itself can live on the external SSD.)
6. Marginalia drops its copy of the password: the bytes are overwritten and the buffer is released. Swift can't promise that no other copy exists in memory, so this is a best effort.
7. Open the workspace at the open place, with its database at `.marginalia/app.sqlite` inside the image, and reopen the last file. The last-file name is stored **inside** the image (section 9.3).

## 5. Locking again

### 5.1 What triggers it

- **Lock Now** (File menu and the locked-folders list). This always locks; it doesn't ask the policy.
- One of four events, each passed to **`FolderLockPolicy.shouldRelock(after:idleLimit:)`** in `MarginaliaKit/FolderLockPolicy.swift`. That function decides. Its body is Michael's to write (it holds a `TODO(human)`), and the rest of the app only calls it.
  - `.idle(minutes:)`: no typing, clicking or file change in Marginalia. A timer checks once a minute. File changes come from the folder watcher, so editing in Obsidian counts as activity too. The limit is in Settings (default 15 minutes, `FolderLockPolicy.defaultIdleMinutes`).
  - `.macWillSleep`: `NSWorkspace.willSleepNotification`, on `NSWorkspace.shared.notificationCenter`.
  - `.screenLocked`: the `com.apple.screenIsLocked` notification on `DistributedNotificationCenter.default()`. This name isn't in Apple's documentation, but macOS has sent it for many years. If a future macOS stops sending it, the idle and sleep events still lock the folder.
  - `.appQuitting`: `applicationShouldTerminate`, answered with `.terminateLater` while the lock finishes.

### 5.2 What locking does

1. Save the open document now.
2. Stop review work and the folder watcher.
3. **Close the database properly** (a new `AppDatabase.close()` that merges the WAL file and closes SQLite). An open database inside the image would stop the image from closing.
4. Clear the text out of the editor, the margin and the review caches. The window shows a plain "Locked" screen with an **Unlock** button.
5. `hdiutil detach <open place>`.
6. If that works, remove the now-empty open place (only if it's empty) and show "Locked." in the status line.

### 5.3 When another app is using the files

If any app still has a file open in the folder, `detach` refuses with "Resource busy" (tested 2026-12-04: exit code 16). Marginalia never forces this without asking:

- **You're at the Mac** (Lock Now, or quitting): a sheet says
  > **Obsidian is still using files in this folder.**
  > Close them there and try again, or lock anyway. Locking anyway can lose changes that app hasn't saved yet.

  Buttons: **Try Again**, **Lock Anyway** (`hdiutil detach -force`), **Leave Open**. The sheet names the app only if macOS tells Marginalia which one refused. Otherwise it says "another app". This is still to be checked: Apple's Disk Arbitration framework gives only a status code and message, with no documented way to get the app (`DADissenter.h` in this Mac's SDK). `diskutil unmount` did name the process in the 2026-12-04 test, but Marginalia doesn't run `diskutil`.
- **Nobody's there to ask** (idle, sleep, screen lock): Marginalia does **not** force. It closes its own view of the folder (steps 1–4), so Marginalia shows nothing, but the image stays open for the other app. When you come back, a sheet says "Your locked folder stayed open because Obsidian was using it" with **Lock Now**, **Lock Anyway** and **Leave Open**.
- **Quitting with Leave Open**: Marginalia quits and the folder stays open. At the next launch Marginalia sees the open image (section 4, step 3) and shows it as open, with a Lock button.
- **Sleep**: macOS gives apps only a short time after `willSleep`. Closing an image normally takes about a second. If it doesn't finish before sleep, it finishes on wake.

### 5.4 Crash or power cut

- **Marginalia crashed but the Mac kept running**: the image stays open. At the next launch Marginalia finds it (section 4, step 3) and offers **Lock Now**.
- **The Mac restarted or lost power**: images don't reopen by themselves after a restart, so the folder is locked. APFS keeps a journal, so the folder inside is consistent when it next opens.

## 6. The keychain item

- Kind: a generic password in the **login keychain** (`kSecClassGenericPassword`).
- Service: `Marginalia folder lock`. Account: the **lock ID**. Label: `Marginalia locked folder`. No folder, file or lock names: anyone can browse these labels in Keychain Access.
- Saved when the lock is made, read only after Touch ID succeeds, and deleted only when you remove the lock for good (section 10).

**How strong the Touch ID gate is, honestly.** Touch ID is checked by Marginalia before it reads the item. The keychain item itself isn't tied to Touch ID. That would need the "data protection" keychain, which needs an Apple developer team ID, and Marginalia has none (it's signed with the local certificate "Marginalia Local Signing"). What the login keychain does do:

- Only Marginalia may read the item without asking. If any other app asks for it, macOS shows "*App* wants to use your confidential information stored in 'Marginalia locked folder'". Click **Deny**.
- Keep signing Marginalia with the same local certificate. If the signature changes, macOS asks once whether Marginalia may use the item. That's expected; click **Always Allow** only for Marginalia.
- Someone who knows your Mac password can open the item in Keychain Access. That's the same reach Touch ID's own password fallback gives, so it's no weaker than the plan.

## 7. The recovery key

**What can go wrong without one:** the keychain item is the only copy of a password nobody chose. If the login keychain is reset (for example after resetting a forgotten Mac password), the folder would be lost for good.

**Why the recovery key is the image's password itself, and not a second key.** Checked on a test image on 2026-12-04 (`hdiutil isencrypted`): a passphrase-encrypted image reports `passphrase-count: 1` and `max-key-count: 1`. It has one password slot, and `hdiutil` has no command to add a second password. `hdiutil chpass` only *replaces* the one password. The only second way in that `hdiutil` offers is a **certificate** (`-certificate` when making the image, `-recover <keychain file>` to open it). That's a file holding a private key, not something you can write on paper, and it has the same "what if the file is lost" problem. Making the certificate would also need `openssl` or hand-written certificate code. So:

- **The recovery key is the password.** It's random, 150 bits, and shown once (section 3.2).
- **Unlock with Recovery Key**: you type it into Marginalia. Case, spaces and dashes don't matter: Marginalia puts it back into the exact form, and O→0 and I/L→1 are fixed for you. The image opens. Then Marginalia offers to save it back into the keychain, which needs Touch ID again.
- **Opening without Marginalia**: double-click the image in Finder and type the key **exactly as written, dashes included, in capitals**. Leave "Remember password in my keychain" **unticked**: ticking it stores a second copy that opens without Touch ID. The folder then opens at `/Volumes/<lock name>` instead of the open place. That's fine for getting files out.
- **Make a New Recovery Key** (if the paper is lost or someone saw it): Touch ID, then `hdiutil chpass -oldstdinpass -newstdinpass <image>` (both passwords through the pipe, never in the command), save the new one in the keychain, and show it once, as in 3.2. Marginalia says plainly: **any copy of the image made before the change (a Time Machine backup, say) still opens with the old key.** `chpass` changes the lock on the key, not the encryption of the files.

## 8. The database lives inside the image

The folder's database is `.marginalia/app.sqlite` inside the folder (`Workspace.dataFolder()`). Once the folder is the open place, the database, its `-wal` and `-shm` files, the thesis notes, review cache, dismissals, metrics and stress marks are all **inside the image**. Nothing about the writing is stored in a plain file elsewhere. Settings → Data shows the database path; for a locked folder that path is under the open place.

## 9. What is protected, and what isn't

### 9.1 Plainly

| | While locked | While unlocked |
|---|---|---|
| The Markdown files, the database, `.obsidian/` settings inside the folder | **Protected.** The image is AES-256; without the password it's noise. | **Readable by any app you run, as you.** That's what lets Obsidian work. |
| The image file | It can be copied, backed up or synced, but **not read**. | Same. Don't sync it while it's open. |
| Other user accounts on this Mac | Can't read it. | Can't read it: the top folder is owner-only (permissions 700). An admin using `sudo` can. |
| The lock name, image file name and open place | **Visible.** Choose a plain name. | Visible. |
| The original folder in the Trash | **Readable** until you empty the Trash. | Same. |
| Old Time Machine backups of the original | **Readable.** Locking doesn't change the past. | Same. |
| Emptied Trash on an SSD | The drive may keep old blocks for a while. FileVault (whole-disk encryption) is the fix for that, not Marginalia. | Same. |
| Obsidian's own cache | Obsidian keeps a cache of file names, headings and links in its own app data (`~/Library/Application Support/obsidian/`), **outside** the folder. Marginalia can't lock that. | Same. |
| Finder previews | Quick Look thumbnails of files you previewed in Finder may be cached by macOS outside the image. | Same. |

### 9.2 Spotlight

So that Spotlight doesn't copy your words into its index outside the image, Marginalia:

- runs `mdutil -i off` on the volume while it's open in `/Volumes` during creation (step 3.3.3). A test on 2026-12-04 showed this works there without an admin password. (In that test Spotlight already reported indexing off for the new image before the command ran.) At a custom open place the same command needs admin ("Try as root"). The setting should be stored on the volume itself (`.Spotlight-V100`) and so carry over to later openings. That hasn't been proven yet; the check after each unlock (below) is what catches it if not;
- puts an empty `.metadata_never_index` file at the top of the volume, as a second signal;
- after each unlock, asks Spotlight (`NSMetadataQuery` scoped to the open place) whether it has any file from the folder. If it has, Marginalia says so plainly. It can't fix that without an admin password.

### 9.3 Preferences and recent folders don't leak titles

- The locked-folders list in preferences holds, per lock: lock ID, lock name, image path, open place. **No original folder name, no file names, no document titles.**
- For a locked folder, `folderPath` is the open place (its name is the lock name). The **last-opened file** (`lastFile` today, which contains a document title) is stored **inside the image**, in the database's `meta` table, and not in preferences. Any `lastFile` left in preferences is removed when a locked folder opens.
- The window title shows the document title. So while a locked folder is open, Marginalia **turns off window restoration**, and macOS doesn't save the window's title in `~/Library/Saved Application State`.
- Marginalia never logs file names or titles for a locked folder (no `print`, no `os_log`).
- The Touch ID reason line, the keychain label and every alert shown while locked use the lock name at most.
- The `NSOpenPanel` folder picker isn't used to open a locked folder (Marginalia opens it by path), so it doesn't go into the panel's recent places.

## 10. Removing a lock for good (later, not in the first build)

This is the reverse of section 3. Copy out to an ordinary folder that you choose, check every byte, then a sheet asks before moving the image to the Trash. After that, the keychain item is deleted. It isn't needed for the first build, but the parts are built so it can reuse them.

## 11. How it's built and tested (for the code that follows)

Every outside effect goes behind a small Swift protocol, so the self-test can use stand-ins and nothing real is touched:

| Part | Protocol | Real one | Stand-in for tests |
|---|---|---|---|
| Disk images | `DiskImageTool` (create, attach, detach, force-detach, change password, list open) | `HdiutilTool`: runs `/usr/bin/hdiutil` with `Process`, the password through a stdin `Pipe` | A plain folder in the scratch area, playing the "image" |
| Keychain | `SecretStore` (save, read, delete by lock ID) | `LoginKeychainStore` (Security framework) | In-memory dictionary |
| Touch ID | `OwnerCheck` (ask, answer yes or no) | `LocalAuthOwnerCheck` (`LAContext`, `.deviceOwnerAuthentication`) | Says yes or no as told |

- **Rules for testing** (Michael's): the real keychain store and the real Touch ID check are **checked by compiling and reading the code only, never run by the self-test**. They would touch the login keychain or put up a Touch ID prompt that only Michael can answer. The self-test never reads, writes or opens any of Michael's real folders. Any real disk image it makes lives under `/Volumes/ExtSSD/Claude/marginalia-build/lock-scratch`, uses a throwaway password (never stored in the keychain), and is closed and deleted before the test ends.
- **The self-test checks** (`marginalia-selftest`):
  - recovery key: format, randomness source, putting typed keys back into form;
  - copy and check: a changed byte, a missing file, an extra file or a changed shortcut each stops the lock, and nothing goes to the Trash;
  - the recheck before the Trash notices a file changed after its check;
  - the order of steps in 3.3, with each failure undone;
  - unlock: the stand-in Touch ID saying no means no password is read;
  - lock: the database is closed before detach; "busy" with nobody to ask never forces; "busy" plus **Lock Anyway** forces;
  - preferences hold no title or original folder name after a lock and an unlock;
  - `FolderLockPolicy.shouldRelock` is called for each of the four events (whatever Michael's body decides).
- **One real `hdiutil` round trip on a scratch image**: create, open at a place on the internal disk, write, close, then fail to open with a wrong password, using `-stdinpass` throughout.
- `hdiutil` prints a notice on this macOS that its verbs are "deprecated" in favour of `diskutil image` (seen 2026-12-04). It still works, and Marginalia checks its exit code and ignores the notice. If a future macOS removes it, `diskutil image` (also built in, with the same `--stdinpass`) replaces it inside `HdiutilTool` alone.

## 12. Open choices (defaults are used until you change them)

1. **Which events relock**: `FolderLockPolicy.shouldRelock`, your `TODO(human)`. Until you write it, everything relocks except idle time under the limit.
2. **The open place**: `~/Locked Folders/<lock name>`. It has to be on the Mac's own disk (see 4.5).
3. **Where images go by default**: beside the original folder.
4. **Idle limit**: 15 minutes.
