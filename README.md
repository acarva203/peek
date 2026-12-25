# Peek

BeReal but for your laptop shenanigans?

Once a day, Peek gives you two minutes to capture a window and a selfie together. Review the pair, add a caption, and save it to a private calendar on your laptop. Late Peeks are welcome.

| Download | Requirements | Details |
| --- | --- | --- |
| [Mac beta 3](https://github.com/acarva203/peek/releases/download/v1.0.0-beta.3/Peek-macOS-universal.zip) | macOS 13+, Apple silicon or Intel | [Notes and checksum](https://github.com/acarva203/peek/releases/tag/v1.0.0-beta.3) |
| [Windows beta 2](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe) | Windows 11 x64 | [Notes and checksum](https://github.com/acarva203/peek/releases/tag/windows-v1.0.0-beta.2) |

The Mac beta is ad hoc signed and unnotarized. The Windows installer is unsigned. Read the installation notes before running either download. [What stays on your laptop](PRIVACY.md)

![Peek's two-minute prompt above two illustrative screen and webcam pairs](docs/preview.png)

*The example screens are illustrations. The portraits and landscapes are [CC0 photographs](web/public/examples/credits.txt).*

## Install on macOS

1. Download `Peek-macOS-universal.zip` from [Releases](https://github.com/acarva203/peek/releases). The source archives are for developers.
2. Unzip it, drag **Peek.app** into **Applications**, and open it. A laptop icon appears in the menu bar. Peek opens a local page in your default browser.
3. This beta has an ad hoc signature. It has **no Apple Developer ID or notarization**. If macOS blocks an unverified developer, check the source and download first. Only if you trust this copy, follow [Apple’s app-specific Open Anyway instructions](https://support.apple.com/en-us/102445). Keep system protections enabled. Stop if macOS reports damage or malware. Some managed Macs do not allow exceptions.

To verify the downloaded ZIP, save the matching `.sha256` file alongside it and run this in that folder before extracting.

```sh
shasum -a 256 -c Peek-macOS-universal.zip.sha256
```

## Install on Windows

1. Download the Windows installer and its SHA-256 checksum using the links above. In PowerShell, run `Get-FileHash .\Peek-Windows-x64-Setup.exe -Algorithm SHA256` in your download folder and compare the full result to the checksum.
2. This beta has **no publisher signature**. You may see an unknown publisher or SmartScreen warning. A matching checksum checks the download contents only. Leave security protections enabled. Stop if the hash differs, you do not trust the source or Windows blocks installation.
3. Run the installer for your account, then open **Peek** from Start. Left-click the laptop icon in the system tray to open the browser. Right-click for reminder and archive controls. The runtime is bundled.

## Protect your memories

New photos and captions are encrypted locally. Keep your Mac login Keychain or original Windows user profile. Copying the archive to a different account or restoring only the archive folder can leave the memories unreadable.

Older memories stay readable in their original format. Back them up securely, then choose **Settings → Encrypt older memories** to convert them. Peek verifies each encrypted pair before removing the old files. Previous versions cannot read converted entries. Downloads are ordinary JPEGs.

**Settings → Lock this tab** closes a session. Ten minutes without interaction, a system lock or losing contact with the desktop app also locks the page. Open a fresh tab from the menu bar or tray. A preview has a separate three-minute deadline, including time waiting for permissions. Close the capture dialog before leaving the laptop.

See [privacy and storage](PRIVACY.md) and [download verification and private reporting](SECURITY.md).

## Take your first Peek

- Choose **Take a Peek** or **Start early**. Select a tab, window or screen, then allow your webcam. The browser handles both permissions. If screen capture is unavailable, you can choose a screenshot and use the live camera.
- Select **Capture both**. Both streams stop. Preview, swap the images, retake or **Save privately**. You can save one pair per local day.
- Open **Memories** to browse the calendar, edit captions, favorite a day, export a photo or delete an entry.

Keep the menu bar or system tray app running for reminders. You can close the browser tab. On first launch the Mac app may prompt immediately. The daily surprise time falls between 9 a.m. and 8:30 p.m. local time. If you are away, the timer waits for an open, awake, unlocked laptop in use. Automatic prompts require a detectable lid state. On Mac, Peek can also check the built-in display. You can always start manually. Choose **Open at Login** in the menu to start Peek when you sign in.

## Next steps

I want to build **Peek Wrapped** with an opt-in computer vision model that runs sentiment analysis on your laptop. It would use facial expressions in your saved selfies to suggest mood labels. A smile is only a clue, so you could confirm, change, or skip each suggestion.

- **Seasonal Wrapped** would let you revisit moments like your biggest smile of the season and see what was on your screen that day.
- **Yearly Wrapped** would show how the moods you confirmed varied across seasons, alongside your favorite Peeks from each one.

Your photos, mood labels, and recaps would stay on your device.

## Data and removal

Use **Show Archive in Finder** on Mac or **Show Archive in File Explorer** on Windows. The app works offline without an account. See [privacy and storage](PRIVACY.md) for exact paths.

Quit Peek before updating. Replace the app in Applications on Mac or run the new installer on Windows. To uninstall, disable **Open at Login**, quit Peek and move the Mac app to the Trash or use Windows **Settings → Apps → Installed apps**. Both platforms keep your archive. Back up any memories you want before removing it separately.

## Build from source

Start with Node.js 22 or newer and npm. GitHub Actions uses Node.js 24.

```sh
git clone https://github.com/acarva203/peek.git
cd peek
npm ci --ignore-scripts
```

### macOS

Install Xcode Command Line Tools, then run the following commands.

```sh
npm test
npm run build
```

For the synthetic camera and screen tests, install Chrome and run `npm run test:privacy` after the native tests.

The build compiles Swift for both architectures, verifies the packaged app and writes a ZIP and SHA-256 file to `dist/`.

### Windows

Use the .NET 10 SDK and Inno Setup 6 on Windows. In PowerShell, with `ISCC.exe` on the path, run the following commands.

```powershell
npm run build:web:windows
dotnet publish windows/Peek.csproj -c Release -r win-x64 --self-contained true -o build/windows-publish
$check = Start-Process .\build\windows-publish\Peek.exe -ArgumentList "--self-test" -Wait -PassThru
if ($check.ExitCode -ne 0) { throw "Self-test failed" }
ISCC.exe windows/installer.iss
```

The installer goes to `dist/`. Tests on both platforms use sample images and temporary archives. They require a local loopback socket.

[Report a bug](https://github.com/acarva203/peek/issues/new?template=bug-report.md) with your OS and browser versions. Keep personal images, captions and local URLs out of public issues.

Peek is [MIT licensed](LICENSE). See [third-party notices](THIRD_PARTY.md) for libraries, fonts and sample photos.
