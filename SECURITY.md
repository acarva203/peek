# Security policy

## Report privately

Use [GitHub private vulnerability reporting](https://github.com/acarva203/peek/security/advisories/new). Include the Peek release, OS, browser and a description using sample data. Leave out personal photos, captures, captions, local paths, session links, keys and unredacted logs.

## Supported builds

Security fixes target the most recent macOS and Windows betas. Updates are manual. Watch [releases](https://github.com/acarva203/peek/releases), quit Peek, close its tabs and replace the Mac app or run the new Windows installer. Read the [archive migration notes](PRIVACY.md) first. Windows bundles .NET, so runtime fixes require a new Peek build.

## Verify a download

Starting with Mac beta 3 and Windows beta 2, releases are immutable and the build workflow attests the downloadable app. Compare the SHA-256 with the matching checksum. With the GitHub CLI installed, verify the build record from your download folder using the command for your platform.

```sh
gh attestation verify Peek-macOS-universal.zip --repo acarva203/peek
```

```powershell
gh attestation verify .\Peek-Windows-x64-Setup.exe --repo acarva203/peek
```

The attestation ties the download to a GitHub workflow. The Mac beta has an ad hoc signature and no Apple notarization. The Windows installer has no publisher signature. Leave OS protections enabled. Stop if verification fails or your device blocks installation.

## Release checks

Keep dependencies and action references pinned. Review OS, browser, npm and .NET security updates before tagging. Rebuild self-contained Windows packages for applicable runtime fixes. Require archive and browser checks, verify both architectures on Mac, and test the installed Windows app and uninstaller. Use a new tag for any corrected download.
