# What Peek saves

Peek runs locally on macOS and Windows. GitHub hosts the source code and downloads. The app has no sign-in, sharing endpoint, analytics, remote photo storage or automatic update service.

## Reminders and capture

- The menu bar or tray app checks time, lid or internal display, screen and login session state, and time since recent input. It uses elapsed time without reading typed characters or recording mouse positions.
- A reminder never takes a photo. You choose a screen, tab, window or screenshot and allow a webcam preview in your browser. Peek requests video only. It stops the streams on capture, cancellation or closing the page.
- Only **Save privately** writes the image pair to your archive. A retake discards the draft. Check both previews carefully for private messages, work documents, other people or account details.

## Files on your laptop

| Platform | Archive | Other local state |
| --- | --- | --- |
| macOS | `~/Library/Application Support/Peek/Memories/` | Reminder time and preferences in macOS settings |
| Windows | `%LOCALAPPDATA%\Peek\Memories\` | Last reminder time in `%LOCALAPPDATA%\Peek\prompt.json`. Enabling **Open at Login** registers Peek in the current user's Windows startup settings. |

Each daily folder, named `YYYY-MM-DD`, contains `screen.jpg`, `face.jpg` and `entry.json`. The JSON includes an ID, local day, capture time, lateness, caption and favorite state. Peek applies no additional encryption. Anyone with access to your files or unlocked account may see them. Your own backup and sync tools can copy these files.

The browser retains a few UI preferences in local storage and a session key in tab storage. Peek serves the page and images over a loopback connection on the same computer. Browser history, permissions and extensions are controlled by the browser. Treat local launch links and photo URLs as private. Quit Peek to stop its local server.

## Control and deletion

Use the menu bar or system tray to pause reminders, open the archive or quit. Revoke camera and screen permissions in browser and system settings. **Delete forever** removes that day's pair and caption. Exported copies and backups remain separate. Removing the app alone preserves memories.

If you report a problem on GitHub, use the public examples and omit personal photos, private file paths, captions, session links and unredacted logs.
