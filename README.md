<h1 align="center"><img src="web/public/favicon.svg" width="42" alt=""> Peek</h1>

<p align="center">
  <strong>A private camera roll for your laptop life.</strong><br>
  Once a day, pair a selfie with a screenshot. Both stay on your laptop.
</p>

<p align="center">
  <a href="https://github.com/acarva203/peek/releases/download/v1.0.0-beta.3/Peek-macOS-universal.zip"><img src="docs/download-mac.svg" width="260" alt="Download Peek for Mac, beta 3 (macOS 13+, ZIP)"></a>
  <a href="https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe"><img src="docs/download-windows.svg" width="260" alt="Download Peek for Windows, beta 2 (Windows 11 x64, EXE)"></a>
</p>

<p align="center">
  The Mac beta is unnotarized. The Windows installer is unsigned.<br>
  <a href="#install-on-macos">Mac installation</a> · <a href="#install-on-windows">Windows installation</a> · <a href="#faq">FAQ</a> · <a href="PRIVACY.md">Privacy</a> · <a href="#feedback">Feedback</a>
</p>

![A 15-second demo of choosing a window, capturing a screen and selfie together, adding a caption, saving privately and reopening the day in Memories](docs/peek-demo.gif)

*This demo uses an illustrated screen and a sample portrait. [View a still preview](docs/preview.png) · [Photo credits](web/public/examples/credits.txt)*

## Why I built Peek

Like a lot of engineers and students, I spend more time on my laptop than on my phone. I wanted to be able to keep track of what I was doing, but in a fun way. Inspired by BeReal and the end of year wrappeds I've been seeing, I created Peek, an app that helps you capture what you're doing on your laptop day to day. 

## Take your first Peek

1. **Pick a moment.** Choose **Take a Peek** when the daily reminder appears, or **Start early**. Missed the two minutes? Late Peeks are welcome.
2. **Choose what to show.** Pick a tab, window or screen, then allow your webcam. Check both previews for anything private. You can also use a screenshot with the live camera.
3. Choose **Capture both** to take the photos and stop both streams. Review the pair, click the inset to swap views, or choose **Retake**. Add an optional caption and choose **Save privately**.
4. **Look back.** Open **Memories** and pick a day. You can edit the caption, mark a favorite, export either photo or delete the pair.

## Install on macOS

**macOS 13 or later, Apple silicon or Intel** · [Beta 3 release notes](https://github.com/acarva203/peek/releases/tag/v1.0.0-beta.3)

1. Download the [Mac ZIP](https://github.com/acarva203/peek/releases/download/v1.0.0-beta.3/Peek-macOS-universal.zip) and [SHA-256 checksum](https://github.com/acarva203/peek/releases/download/v1.0.0-beta.3/Peek-macOS-universal.zip.sha256) into the same folder.
2. In Terminal, open that folder and verify the ZIP before extracting it.

   ```sh
   shasum -a 256 -c Peek-macOS-universal.zip.sha256
   ```

3. If verification succeeds, unzip the file, drag **Peek.app** into **Applications**, and open it. Look for the laptop icon in the menu bar. Peek opens a local page in your default browser.

This beta is ad hoc signed and has **no Apple Developer ID or notarization**. If macOS warns about an unverified developer, review [Apple’s guidance](https://support.apple.com/en-us/102445). Keep system protections enabled. Stop if verification fails, macOS reports damage or malware, or you don’t trust the download.

## Install on Windows

**Windows 11 x64** · [Beta 2 release notes](https://github.com/acarva203/peek/releases/tag/windows-v1.0.0-beta.2)

1. Download the [Windows installer](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe) and [SHA-256 checksum](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe.sha256) into the same folder.
2. In PowerShell, open that folder and run the following command. Compare the full hash with the one in the checksum file.

   ```powershell
   Get-FileHash .\Peek-Windows-x64-Setup.exe -Algorithm SHA256
   ```

3. If the hash matches and you trust the download, run the installer for your account. Open **Peek** from Start. Left-click the laptop icon in the system tray to open Peek or right-click for reminder and archive controls. The runtime is included.

The installer is **unsigned**. You may see an unknown publisher or SmartScreen warning. Leave security protections enabled. Stop if the hash differs or Windows blocks installation.

A matching checksum verifies the file contents only. See [how to verify the GitHub build record](SECURITY.md#verify-a-download) for either platform.

## FAQ

**Does the daily reminder take a photo?**

No. You start the previews and press **Capture both** yourself. Peek requests video only, without microphone audio. You can discard a draft before saving it.

**Do I need an account or an internet connection?**

No. Peek works offline without an account. The desktop app opens a local page so you can choose a window and grant camera access through your browser. Keep the launch link private.

**Who can see my Peeks?**

Peek keeps your photos and captions on your laptop. It has no social feed, analytics or cloud photo storage. Someone with access to your unlocked account may still see your memories. [What Peek saves](PRIVACY.md)

**Can I take a Peek after the two minutes are up?**

Yes. Choose **Take a late Peek**. The timer only determines whether it’s marked late. You can save one pair per local day.

**Do I need to leave the tab open?**

No. Leave the menu bar or system tray app running. Choose **Open at Login** to start Peek when you sign in. The first Mac reminder may appear right away.

Peek picks a time between 9 a.m. and 8:30 p.m. local time. If you’re away, it waits for an open, awake, unlocked laptop in use. Automatic reminders need a detectable lid state. On Mac, Peek can also check the built-in display. You can always start manually.

## Feedback

What surprised you the first time you took a Peek? Is there a day you’re glad you saved?

[Share feedback](https://github.com/acarva203/peek/issues/new?title=Feedback%20on%20Peek&body=What%20felt%20easy%20or%20confusing%20about%20taking%20your%20first%20Peek%3F%0A%0APlease%20leave%20out%20personal%20images%2C%20captions%2C%20file%20paths%20and%20local%20links.) · [Suggest a feature](https://github.com/acarva203/peek/issues/new?title=Feature%20idea&body=What%20would%20you%20like%20to%20do%20with%20Peek%2C%20and%20when%20would%20you%20use%20it%3F%0A%0APlease%20leave%20out%20personal%20images%2C%20captions%2C%20file%20paths%20and%20local%20links.) · [Report a bug](https://github.com/acarva203/peek/issues/new?template=bug-report.md)

GitHub issues are public. Leave out personal photos, captions, local links and file paths. Use the built-in examples to illustrate bugs and include your OS and browser versions. [Report security concerns privately](SECURITY.md#report-privately).

## Protect your memories

New photos and captions are encrypted locally. Keep your Mac login Keychain or original Windows user profile. Restoring only the archive folder can leave memories unreadable. Export important photos before switching computers. **Exported JPEGs are unencrypted.**

Older memories stay in their original format. Back them up securely, then choose **Settings → Encrypt older memories**. Peek verifies each encrypted pair before removing the old files. Previous versions cannot read converted entries.

**Settings → Lock this tab** ends the session. Ten minutes without interaction, a system lock or losing contact with the desktop app also locks the page. Reopen Peek from the menu bar or tray. The preview has a separate three-minute deadline, including time waiting for permissions. Close the capture dialog before leaving your laptop.

## Data and removal

Find your archive with **Show Archive in Finder** on Mac or **Show Archive in File Explorer** on Windows. See [privacy and storage](PRIVACY.md#local-storage) for exact paths.

Updates are manual. Quit Peek, close its tabs, then replace the app in Applications on Mac or run the new installer on Windows. To uninstall, disable **Open at Login**, quit Peek and move the Mac app to the Trash or use Windows **Settings → Apps → Installed apps**. Both platforms keep your archive. Back up any memories you want before removing it separately.

## Next steps

I want to build **Peek Wrapped** with an opt-in computer vision model that runs sentiment analysis on your laptop. It would use facial expressions in your saved selfies to suggest mood labels. A smile is only a clue, so you could confirm, change, or skip each suggestion.

- **Seasonal Wrapped** would let you revisit moments like your biggest smile of the season and see what was on your screen that day.
- **Yearly Wrapped** would show how the moods you confirmed varied across seasons, alongside your favorite Peeks from each one.

Your photos, mood labels, and recaps would stay on your device.

## Build from source

<details>
<summary>Developer setup and build commands for macOS and Windows</summary>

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

</details>

Peek is [MIT licensed](LICENSE). See [third-party notices](THIRD_PARTY.md) for libraries, fonts and sample photos.
