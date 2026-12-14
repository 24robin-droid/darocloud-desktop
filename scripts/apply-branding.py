#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Turns a checkout of nextcloud/desktop into the DaroCloud desktop app.

Usage: python scripts/apply-branding.py <path to nextcloud/desktop checkout>

Only uses the client's own branding switches (NEXTCLOUD.cmake, the theme folder), the way Nextcloud documents
branded clients. Every replacement must match exactly once (or the listed number of times), so a change upstream
stops the build instead of producing a half-branded app.
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "branding"

# String settings in NEXTCLOUD.cmake: set( NAME "value" ...)
STRINGS = {
    "APPLICATION_NAME": "DaroCloud",
    "APPLICATION_SHORTNAME": "DaroCloud",
    "APPLICATION_EXECUTABLE": "darocloud",
    "APPLICATION_DOMAIN": "darocloud.com",
    "APPLICATION_VENDOR": "Aegis ICT",
    # Must not be empty: config.h uses #cmakedefine, and theme.cpp needs the macro. The updater is off.
    "APPLICATION_UPDATE_URL": "https://darocloud.com/desktop-app/",
    "APPLICATION_HELP_URL": "https://darocloud.com",
    "APPLICATION_SERVER_URL": "https://darocloud.com",
    "APPLICATION_REV_DOMAIN": "com.darocloud.desktopclient",
    "APPLICATION_REV_DOMAIN_DBUS": "desktopclient.darocloud.com",
    "APPLICATION_VIRTUALFILE_SUFFIX": "darocloud",
    "LINUX_PACKAGE_SHORTNAME": "darocloud",
    "NEXTCLOUD_BACKGROUND_COLOR": "#4B2A7B",
    "APPLICATION_WIZARD_HEADER_TITLE_COLOR": "#ffffff",
    # Own GUIDs, so DaroCloud and a normal Nextcloud app can be installed side by side.
    "WIN_SHELLEXT_CONTEXT_MENU_GUID": "{947CA904-7209-42FB-AF93-70880FA25F2C}",
    "WIN_SHELLEXT_OVERLAY_GUID_ERROR": "{CE708879-207F-4D11-A44F-7EEBC978166E}",
    "WIN_SHELLEXT_OVERLAY_GUID_OK": "{8FD650A6-CD83-4106-8040-72EF99F72D00}",
    "WIN_SHELLEXT_OVERLAY_GUID_OK_SHARED": "{92089248-85CB-4405-8EFC-7E5B2A40469C}",
    "WIN_SHELLEXT_OVERLAY_GUID_SYNC": "{0C261581-8936-465D-88C1-6C957DC04D37}",
    "WIN_SHELLEXT_OVERLAY_GUID_WARNING": "{B7223F37-8DA8-4ED1-B14C-6CD4E7BB16F4}",
    # Never change this one: Windows uses it to upgrade an installed DaroCloud app in place.
    "WIN_MSI_UPGRADE_CODE": "3F0B9C52-71D4-4E7A-A8B6-5C2E9D1F7A30",
}

# Plain ON/OFF settings: set( NAME ON ) or option( NAME "description" ON )
SWITCHES = {
    "APPLICATION_SERVER_URL_ENFORCE": "ON",  # the app only connects to darocloud.com
    "BUILD_UPDATER": "OFF",  # updates come from the install script / GitHub releases
    "WITH_PROVIDERS": "OFF",  # no "sign up with a provider" button
    "ENFORCE_VIRTUAL_FILES_SYNC_FOLDER": "ON",  # files on demand, like OneDrive
    "BUILD_WIN_MSI": "ON",
}

# Class ids of the Windows "files on demand" shell extensions (top-level CMakeLists.txt), also made our own.
CLASS_IDS = {
    "E314A650-DCA4-416E-974E-18EA37C213EA": "265AC783-1FF7-440A-AAF9-CB492CA1B9E6",
    "1E62D59A-6EA4-476C-B707-4A32E88ED822": "DE2F4090-322D-4FA9-94EE-41133B2E4843",
    "6FF9B5B6-389F-444A-9FDD-A286C36EA079": "C0418B21-E5AD-489E-8392-8536DDC6900C",
}


def fail(msg: str) -> None:
    print(f"apply-branding: {msg}", file=sys.stderr)
    sys.exit(1)


def brand_cmake(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    for key, value in STRINGS.items():
        pattern = re.compile(r'(set\(\s*' + re.escape(key) + r'\s+)"[^"]*"')
        text, n = pattern.subn(lambda m: f'{m.group(1)}"{value}"', text)
        if n == 0:
            fail(f"{key} not found in {path.name}")
    for key, value in SWITCHES.items():
        pattern = re.compile(r'((?:set|option)\(\s*' + re.escape(key) + r'\s+(?:"[^"]*"\s+)?)(ON|OFF)(\s*\))')
        text, n = pattern.subn(lambda m: f"{m.group(1)}{value}{m.group(3)}", text)
        if n == 0:
            fail(f"{key} not found in {path.name}")
    path.write_text(text, encoding="utf-8")


def brand_class_ids(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    for old, new in CLASS_IDS.items():
        if old not in text:
            fail(f"class id {old} not found in {path.name}")
        text = text.replace(old, new)
    path.write_text(text, encoding="utf-8")


def copy_theme(client: Path) -> None:
    src = BRANDING / "theme"
    for f in src.rglob("*"):
        if f.is_file():
            dst = client / "theme" / f.relative_to(src)
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(f, dst)
            print(f"  theme/{f.relative_to(src).as_posix()}")


def main() -> None:
    if len(sys.argv) != 2:
        fail("usage: apply-branding.py <nextcloud/desktop checkout>")
    client = Path(sys.argv[1]).resolve()
    cmake = client / "NEXTCLOUD.cmake"
    if not cmake.exists():
        fail(f"{cmake} does not exist")
    brand_cmake(cmake)
    brand_class_ids(client / "CMakeLists.txt")
    copy_theme(client)
    print("DaroCloud branding applied to", client)


if __name__ == "__main__":
    main()
