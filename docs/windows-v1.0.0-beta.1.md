**[Download Peek for Windows 11 x64](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.1/Peek-Windows-x64-Setup.exe)** · [SHA-256 checksum](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.1/Peek-Windows-x64-Setup.exe.sha256) · [Mac beta](https://github.com/acarva203/peek/releases/tag/v1.0.0-beta.2)

The first Windows beta brings Peek to the system tray. Capture a window and a webcam photo, save a caption, then find the pair in your private calendar. The installer includes the .NET runtime and installs for your Windows account.

## Before installing

**This beta is unsigned.** Windows may show “Unknown publisher,” warn about an unrecognized app, or block installation. Download only from this repository. Leave Windows security protections enabled. If installation is blocked or you cannot verify the download, stop.

To check the installer, open PowerShell in your download folder and run the following command. Compare the full hash with the checksum linked above. A match verifies the file contents, without authenticating a publisher.

```powershell
Get-FileHash .\Peek-Windows-x64-Setup.exe -Algorithm SHA256
```

## Try it

1. Run the installer and open **Peek** from Start. A laptop icon appears in the system tray, sometimes under hidden icons. Left-click to open Peek in your browser or right-click for controls.
2. Select **Start early** or **Take a Peek**. Choose a window, tab or screen, then allow your webcam. If necessary, choose an existing screenshot and take a live webcam photo.
3. Review both images, retake if needed and select **Save privately**. A reminder never captures a photo on its own.

## Known limits and data

- This build targets Windows 11 x64. Keep the tray app running. **Open at Login** is optional.
- Automatic prompts wait for an open, awake, unlocked laptop in use. Windows must report lid state. If it cannot, take a Peek manually. The timer lasts two minutes and late saves are welcome.
- The archive is in `%LOCALAPPDATA%\Peek\Memories`. Use **Show Archive in File Explorer** to find it. [What Peek stores](https://github.com/acarva203/peek/blob/windows-v1.0.0-beta.1/PRIVACY.md)
- To remove Peek, quit it from the tray and uninstall it in **Settings → Apps → Installed apps**. Your memories stay in place.

[Report a problem](https://github.com/acarva203/peek/issues/new?template=bug-report.md) with your Windows version, browser and laptop model. Please use the sample images and leave private captures, captions and local URLs out of public issues.
