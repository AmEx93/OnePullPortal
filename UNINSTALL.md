# Deinstallation / Uninstall

## Windows client (once signed MSIX is released)
1. Open Settings in One Pull Portal Sync and choose **Community trennen** / **Disconnect community**. This stops further community API requests from the client; it does not delete data already submitted to the server.
2. Close the app completely, including its notification-area icon.
3. In Windows Settings > Apps, choose One Pull Portal Sync > Uninstall (standard MSIX uninstallation).
4. If you also want to remove local client configuration, after closing the client and backing up any access code you still need, check whether the folder `%LOCALAPPDATA%\OnePullPortalSync-MSIX` remains. Remove only this app-specific folder manually if desired. Old legacy client data in `OnePullPortalSync` is separate and is not modified automatically.

## WoW addon
1. Log out and close WoW.
2. Back up your game settings if you want to keep them.
3. Remove only the `Interface\AddOns\OnePullPortal` folder from your actual WoW Forever game directory; do not remove other addons or the whole Interface folder.
4. SavedVariables under WTF are intentionally not removed by the installer. Remove only OnePullPortal's SavedVariables if you explicitly want to delete your local history, after backing up any data you wish to keep. Optional sibling .OnePullPortal-backup-* folders can also be inspected and removed manually if no longer needed.

The app never deletes server-side reports, approved blacklist entries or statistics as a side effect of uninstalling. A documented server-side data request/removal process remains a prerequisite to production release.

Deutsch: Die Deinstallation erfolgt regulär über Windows. Das WoW-Addon und eventuell verbliebene lokale Konfiguration kannst du getrennt manuell entfernen. Deine übrigen WoW-Dateien werden nicht gelöscht.
