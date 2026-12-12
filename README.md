# DaroCloud desktop app

Windows sync client for [DaroCloud](https://darocloud.com), the self-hosted cloud of Aegis ICT.
It works like OneDrive: your files appear in Explorer with cloud and check-mark icons,
files are downloaded on demand ("Always keep on this device" / "Free up space"), and
changes sync both ways.

This is a **branded build of the [Nextcloud desktop client](https://github.com/nextcloud/desktop)**
(GPL-2.0-or-later). DaroCloud speaks the Nextcloud server API, so the client works unchanged;
this repository only adds the DaroCloud name, logo and settings, and the build pipeline.
DaroCloud and this build are not affiliated with or endorsed by Nextcloud GmbH.

## Install

PowerShell (it asks for administrator rights):

```powershell
irm https://github.com/24robin-droid/darocloud-desktop/releases/latest/download/DaroCloud-Desktop.ps1 | iex
```

The script trusts the DaroCloud code-signing certificate, downloads the newest MSI from
[Releases](https://github.com/24robin-droid/darocloud-desktop/releases), checks its SHA-256 and
signature, and installs it. Then click **Log in**, sign in at darocloud.com (2FA works) and
choose **Allow**.

You can also download the MSI from Releases and install it by hand. Without the certificate
Windows SmartScreen warns about an unknown publisher.

## What is changed compared to upstream

`scripts/apply-branding.py` edits a clean upstream checkout:

| Setting | Value |
| --- | --- |
| Name / executable | DaroCloud / `darocloud.exe` |
| Server | `https://darocloud.com`, fixed (`SERVER_URL_ENFORCE`) |
| Virtual files | on by default (Windows Cloud Files API) |
| Updater, crash reporter, providers | off |
| Shell extension and MSI ids | own GUIDs, so it installs side by side with Nextcloud |
| Theme | `branding/theme` (app icon, folder icon, wizard logo, Start menu tile) |

The script fails loudly when upstream renames a setting, so a broken build never ships silently.

## Build

`.github/workflows/build.yml` (GitHub Actions, `windows-2022`):

1. Every Monday it checks the latest stable release of nextcloud/desktop; it builds only when
   there is no `vX.Y.Z-dcN` release for it yet. Run it by hand under *Actions > Build > Run workflow*
   (optionally with an upstream tag, or *force* for a rebuild).
2. Dependencies come from KDE Craft with Nextcloud's prebuilt cache, as in upstream CI.
3. CMake/Ninja build, collect, WiX 3.14 MSI (same steps as nextcloud/client-building).
4. Signing with the certificate in the `CODESIGN_PFX_BASE64` / `CODESIGN_PFX_PASSWORD` secrets
   (unsigned when they are missing), then a GitHub release with the MSI, `SHA256SUMS.txt`,
   the public certificate and the install script.

Local test of the branding script on Linux:

```bash
git clone --depth 1 --branch v35.0.5 https://github.com/nextcloud/desktop.git /tmp/nc
python3 scripts/apply-branding.py /tmp/nc && git -C /tmp/nc diff --stat
```

## Code signing

Current: a self-signed certificate (`scripts/new-codesign-cert.ps1`); its public part is
`certs/DaroCloud-codesign.cer`. The private key exists only in the GitHub secret and an offline
backup. The install script adds the certificate to *Trusted Root* and *Trusted Publishers* on the PC.

Planned: free signing by the [SignPath Foundation](https://signpath.org) for open-source projects.
See [SIGNPATH.md](SIGNPATH.md).

### Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by
[SignPath Foundation](https://signpath.org) (once approved).

- Committers and reviewers: [24robin-droid](https://github.com/24robin-droid)
- Approvers: [24robin-droid](https://github.com/24robin-droid)
- Only binaries built by the GitHub Actions workflow in this repository, from an unmodified upstream
  release tag plus the files in this repository, are signed.

### Privacy policy

This program will not transfer any information to other networked systems unless specifically
requested by the user or the person installing or operating it. It only connects to the DaroCloud
server the user signs in to (`darocloud.com`). Update checks and crash reports are switched off.

## Licence

GPL-2.0-or-later, like the upstream client (see `LICENSE`). The DaroCloud logo and name belong to
Aegis ICT. "Nextcloud" is a trademark of Nextcloud GmbH; this build does not use its name or logo.
