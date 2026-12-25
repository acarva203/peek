**[Download Peek for Windows 11 x64](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe)** · [SHA-256](https://github.com/acarva203/peek/releases/download/windows-v1.0.0-beta.2/Peek-Windows-x64-Setup.exe.sha256)

## Security and privacy update

- New photos, captions and metadata are encrypted using your Windows user profile. Keep that account and its key material. An archive folder alone may be unreadable on a new computer.
- The preview timeout starts before the first permission request. Interrupted sessions close the preview when the tab detects the interruption. Background tabs can be delayed. Check device indicators before leaving your laptop.
- One-use launch links, ten-minute idle expiry and authenticated photo access protect the local browser session.
- Deletion preserves unrelated files. Exports and backups remain separate.

## Upgrade safely

**The installer is unsigned.** Windows may show an unknown publisher warning or block installation. Compare `Get-FileHash .\Peek-Windows-x64-Setup.exe -Algorithm SHA256` in PowerShell with the published checksum. Quit Peek, close its tabs and run the installer for your account. Reopen Peek from Start.

Keep security protections enabled. Stop if verification fails or your device blocks installation. [Verify the GitHub build record](https://github.com/acarva203/peek/blob/windows-v1.0.0-beta.2/SECURITY.md).

Existing memories stay in their original format. Keep a secure backup, then choose **Settings → Encrypt older memories** to convert them. Peek checks each encrypted copy before removing its original files. Older versions cannot read converted memories. Exported photos remain ordinary JPEGs.

[Privacy and recovery](https://github.com/acarva203/peek/blob/windows-v1.0.0-beta.2/PRIVACY.md) · [Report a security issue privately](https://github.com/acarva203/peek/security/advisories/new)
