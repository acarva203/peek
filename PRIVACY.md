# What Peek saves

Peek runs locally on macOS and Windows. GitHub hosts the source code and downloads. The app has no account, sharing endpoint, analytics, cloud photo storage or automatic update service.

## When capture starts and stops

The menu bar or tray app checks time, lid or internal display, screen and login state, and how recently you used the laptop. It reads elapsed time without collecting typed text or mouse positions. A reminder never takes a picture.

You choose a screen, window, tab or screenshot and allow a webcam preview in the browser. Peek requests video only. The daily two-minute countdown determines lateness. A separate three-minute preview deadline starts when you begin setup, including any wait for camera permission.

Taking a picture, cancelling, leaving the page or reaching the deadline stops the streams. Review the pair carefully for private messages, work documents, account details or people in the background. A retake discards the draft. **Save privately** writes the pair.

## Browser access

The desktop app serves bundled files only on the computer's loopback interface. A launch link expires after one minute and can be exchanged once. The browser removes the grant from the address bar and keeps a session credential in tab storage. Photos, edits, exports and deletion require authorization. Local storage holds display and sound preferences.

Sessions expire after ten minutes without interaction. Background polling does not extend them. **Settings → Lock this tab** clears the credential and asks the desktop app to revoke that tab’s session. Reopen Peek from the menu bar or tray to reconnect. A system lock, sleep or app exit revokes desktop access. A running tab checks the host about every two seconds, conceals the page while hidden and clears its private view when it detects session loss. An unsaved draft can be lost.

The browser controls devices, permission prompts, background timers, extensions and tab history. A suspended tab may not process an interruption immediately. Before leaving the laptop, cancel capture or close the tab and check the camera and screen-sharing indicators. Never send anyone a local launch link.

## Local storage

| Platform | Archive | Protection for new entries |
| --- | --- | --- |
| macOS | `~/Library/Application Support/Peek/Memories/` | AES-256-GCM via CryptoKit with a local key in the login Keychain. New archive folders request owner-only permissions. |
| Windows | `%LOCALAPPDATA%\Peek\Memories\` | Windows DPAPI with current-user scope. New protected folders restrict access to that account and SYSTEM. |

The `YYYY-MM-DD/sealed/` folder holds encrypted screen, face and metadata files. Metadata includes an identifier, date, time, lateness, caption and favorite state. File sizes, date folders and filesystem timestamps remain visible. Reminder times remain in macOS preferences or `%LOCALAPPDATA%\Peek\prompt.json`. Open at Login uses your account's startup settings.

Encryption helps protect copied files. It cannot keep someone using your unlocked account out of Peek. Keep your OS account secure and use FileVault or BitLocker where available. A Mac update can prompt for Keychain access. Verify the app before granting it. Peek has no recovery server or copy of your key.

## Older versions, backups and deletion

Existing `face.jpg`, `screen.jpg` and `entry.json` files stay in their original format until you choose **Settings → Encrypt older memories** and confirm. Their captions and edits also stay unencrypted until conversion. Keep a secure backup first. Each conversion verifies the encrypted files before removing the original files for that entry. If interrupted, reopen Settings and retry. Older Peek builds cannot open protected entries.

Keep your original Keychain or Windows profile. An archive folder alone may be unreadable after reinstalling the OS or moving computers. Export important photos before changing accounts. Exported JPEGs are unencrypted and your backup or sync tools may retain independent copies.

**Delete from Peek** removes the selected pair and its metadata from the active archive. It does not erase backups, exported images or copies made elsewhere. Removing Peek leaves the archive in place. For security concerns, [report privately](SECURITY.md).
