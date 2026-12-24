# Peek

BeReal but for your laptop shenanigans?

Once a day, Peek gives you two minutes to capture a window and a selfie together. Review the pair, add a caption, and save it to a private calendar on your Mac. Late Peeks are welcome.

**[Download the Mac beta](https://github.com/acarva203/peek/releases/download/v1.0.0-beta.2/Peek-macOS-universal.zip)** · [Release notes and checksum](https://github.com/acarva203/peek/releases/tag/v1.0.0-beta.2) · [Privacy](PRIVACY.md)

For Mac laptops running macOS 13 or later, on Apple silicon or Intel. Windows support is planned.

![Peek's two-minute prompt above two illustrative screen and webcam pairs](docs/preview.png)

*The example screens are illustrations. The portraits and landscapes are [CC0 photographs](web/public/examples/credits.txt).*

## Install

1. Download `Peek-macOS-universal.zip` from [Releases](https://github.com/acarva203/peek/releases). The source archives are for developers.
2. Unzip it, drag **Peek.app** into **Applications**, and open it. A laptop icon appears in the menu bar. Peek opens a local page in your default browser.
3. This beta has an ad hoc signature. It has **no Apple Developer ID or notarization**. If macOS blocks an unverified developer, check the source and download first. Only if you trust this copy, follow [Apple’s app-specific Open Anyway instructions](https://support.apple.com/en-us/102445). Keep system protections enabled. Stop if macOS reports damage or malware. Some managed Macs do not allow exceptions.

To verify the downloaded ZIP, save the matching `.sha256` file alongside it and run this in that folder before extracting.

```sh
shasum -a 256 -c Peek-macOS-universal.zip.sha256
```

## Take your first Peek

- Choose **Take a Peek** or **Start early**. Select a tab, window or screen, then allow your webcam. The browser handles both permissions. If screen capture is unavailable, you can choose a screenshot and use the live camera.
- Select **Capture both**. Both streams stop. Preview, swap the images, retake or **Save privately**. You can save one pair per local day.
- Open **Memories** to browse the calendar, edit captions, favorite a day, export a photo or delete an entry.

Keep the menu bar app running for reminders. You can close the browser tab. On first launch you may get an immediate prompt. Subsequent days have a surprise time between 9 a.m. and 8:30 p.m. local time. If you are away, the timer waits for an open, awake, unlocked laptop in use. Automatic prompts require detectable lid or built-in display state. You can always start manually. Choose **Open at Login** in the menu to start Peek when you sign in.

## Next steps

I want to build **Peek Wrapped** with an opt-in computer vision model that runs sentiment analysis on your laptop. It would use facial expressions in your saved selfies to suggest mood labels. A smile is only a clue, so you could confirm, change, or skip each suggestion.

- **Seasonal Wrapped** would let you revisit moments like your biggest smile of the season and see what was on your screen that day.
- **Yearly Wrapped** would show how the moods you confirmed varied across seasons, alongside your favorite Peeks from each one.

Your photos, mood labels, and recaps would stay on your device.

## Data and removal

The menu bar’s **Show Archive in Finder** opens `~/Library/Application Support/Peek/Memories/`. Your photos stay on the Mac. Peek works offline without an account. Read [what gets saved](PRIVACY.md) before capturing sensitive windows.

To update, quit Peek and replace the app in Applications. To uninstall, disable **Open at Login**, quit Peek and move the app to the Trash. The archive stays in place. Back up any memories you want before separately deleting the archive.

## Build from source

Use a Mac with current Xcode Command Line Tools, Node.js 22 or newer and npm. GitHub Actions uses Node.js 24.

```sh
git clone https://github.com/acarva203/peek.git
cd peek
npm ci --ignore-scripts
npm test
npm run build
```

The tests use public images in a temporary archive and need a local loopback socket. The build compiles Swift for both architectures, packages the React UI, verifies the app before and after extraction, and writes a ZIP and SHA-256 file to `dist/`. No signing account is required for this build.

[Report a bug](https://github.com/acarva203/peek/issues/new?template=bug-report.md) with your macOS and browser versions. Keep personal images, captions and local URLs out of public issues.

Peek is [MIT licensed](LICENSE). See [third-party notices](THIRD_PARTY.md) for libraries, fonts and sample photos.
