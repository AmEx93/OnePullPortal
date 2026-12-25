# One Pull Portal

Open-source World of Warcraft Forever addon and optional Windows community-sync client for mage portal and conjured-item services. It organizes requests, group invitations, payment tracking and the optional shared, moderated blacklist. Protected in-game actions are subject to the game's API and player input requirements.

**Status: 1.0.4 RC5 – source preview, security review in progress. No production installer or update is currently offered.** Do not install unsigned development binaries. Do not disable Defender or SmartScreen, create antivirus exclusions, or accept untrusted certificates.

## Components
- `addon/`: Lua addon source.
- `windows/`: .NET Framework Windows client source. Only data sync and local package-based addon file updates; desktop installation and updates are handled by Windows.
- `packaging/`: MSIX manifest, App Installer template and build scripts.
- `tests/`: static consistency tests.

The public web service is a separate deployment. This repository does not contain production credentials, private signing keys, databases, server deployment configuration, player reports or local player data.

## Development
Python 3 and Pillow are needed for generating the small MSIX logos. Run `python tests/check_candidate.py` and `python packaging/create_assets.py`; then the Windows build uses `packaging\build-candidate.cmd` and Microsoft's SDK MakeAppx. See [security and build instructions](README_SECURITY.md). The publisher in the manifest is a placeholder for a future verified signing identity.

Official website: https://onepullportal.duckdns.org

## Security
The RC5 development candidate replaces the previous custom EXE installer/update mechanism. Signed releases require independent signing, Defender checks, and successful Windows installation/update tests. Please report suspected vulnerabilities privately through GitHub if private vulnerability reporting is enabled; never post credentials or player data in an issue.

See [Code signing policy (proposed)](SECURITY.md) and [uninstallation](UNINSTALL.md). The SignPath application is pending; the project does not claim a signing certificate.

## License
Copyright 2026 One Pull Portal contributors.
The source is licensed under GNU General Public License, version 3 (GPL-3.0-only). See [LICENSE](LICENSE). No Blizzard or other third-party game assets are included.
