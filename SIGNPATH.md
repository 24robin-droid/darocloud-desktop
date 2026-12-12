# SignPath Foundation application (to submit by Robin)

Apply at https://signpath.org/apply (free code signing for open-source projects). Copy the answers
below. Before applying: the repo must be **public**, have at least one release built by the
workflow, and every account with write access needs **2FA** on GitHub.

## Their requirements, and how this repo meets them

| Requirement | Status |
| --- | --- |
| OSI-approved licence, no proprietary parts | GPL-2.0-or-later (upstream Nextcloud desktop client), branding files by Aegis ICT under the same licence |
| Source and build public | this repo + upstream tag; built only by GitHub Actions |
| Already released, maintained | releases `vX.Y.Z-dcN`, rebuilt for every upstream stable release |
| Code signing policy on the project page | section "Code signing policy" in README.md |
| Privacy statement | section "Privacy policy" in README.md |
| 2FA for all team members | turn on for 24robin-droid if not already |
| Signed binaries carry product name/version | `darocloud.exe` etc. have product name "DaroCloud" and the upstream version |

## Answers for the form

**Project name:** DaroCloud desktop app

**Repository URL:** https://github.com/24robin-droid/darocloud-desktop

**Homepage:** https://darocloud.com

**License:** GPL-2.0-or-later

**Short description:**
DaroCloud desktop app is a Windows file sync client for the DaroCloud self-hosted cloud. It is a
branded build of the open-source Nextcloud desktop client (GPL-2.0-or-later): it adds the DaroCloud
name, icons and server settings, turns off the updater and crash reporter, and builds an MSI
installer with GitHub Actions from unmodified upstream release tags.

**Who uses it:**
Users of DaroCloud, a self-hosted cloud run by Aegis ICT (a one-person IT service in Bergambacht,
the Netherlands) for its own use, family members and small business customers. The client gives them
Explorer integration with files on demand, like OneDrive.

**Why code signing:**
The client installs a Windows shell extension and Cloud Files API provider and is installed on
customers' PCs. Without a trusted signature Windows SmartScreen blocks or warns on every release, and
users cannot tell an authentic installer from a tampered one.

**Build process:**
GitHub Actions workflow `.github/workflows/build.yml` on `windows-2022`: clone nextcloud/desktop at
a release tag, apply `scripts/apply-branding.py`, build dependencies with KDE Craft, build with
CMake/Ninja, package with WiX 3.14. The unsigned artifact would be submitted to SignPath through the
`signpath/github-action-submit-signing-request` action; the signed MSI is then published as a GitHub
release.

**Files to sign:** `darocloud.exe`, `darocloudcmd.exe`, `darocloud*.dll` (incl. the shell
extension), `NCMsiHelper64.dll`, and the MSI.

## After approval

1. In SignPath: create the project, an artifact configuration for the MSI (deep signing of the
   files above inside it), and a signing policy "release-signing" with a trusted build system
   "GitHub.com".
2. Add the secret `SIGNPATH_API_TOKEN` and the organisation id to this repo.
3. Change the workflow: upload the unsigned collect folder/MSI as an artifact, call
   `signpath/github-action-submit-signing-request` (wait for completion), publish the signed output.
   The self-signed steps can stay as fallback when the SignPath secrets are missing.
4. The install script then no longer needs to add a root certificate (the SignPath Foundation
   certificate chains to a public CA); keep `TrustedPublisher` handling only for old PCs.

## Risk

SignPath reviews each project. A rebranded build of another project with a small user base may be
turned down. In that case the self-signed certificate keeps working on PCs that ran the install
script (Robin's PCs, and customer PCs through the Aegis toolkit).
