# MacDockDots Privacy Policy

Version 1.6.4 · Effective January 2, 2027 · Developer [jsk9943](https://github.com/jsk9943)

MacDockDots processes information on your Mac to highlight the active app and other running apps in the Dock. **It never saves screen images or lists of running apps to disk or sends them off your Mac.** There are no accounts, ads, usage reports or third-party analytics.

## Permissions and their purposes

**Accessibility or Dock access**
MacDockDots reads the running status, names, paths, positions and sizes of Dock items to place indicators. Both modes stop drawing if macOS denies access to the Dock. System and app protection overrides can grant control over other apps. MacDockDots queries only the Dock through the Accessibility API.

**Screen Recording (Auto Contrast only)**
This permission allows access to the full screen. MacDockDots captures a strip 22 points deep along the Dock edge, limited to the span of running icons. It measures brightness and reconstructs the background around the built-in dots. Parts of the wallpaper or other windows may appear in this strip. The app records no video or audio.

In Auto Contrast mode, MacDockDots resamples the Dock when macOS reports changes to the wallpaper settings folder. It does not read the contents of the settings file or the original wallpaper image.

**System and app information**
MacDockDots uses app names, bundle identifiers, install paths, the active app, Dock settings, display layout and pointer position to identify the active app, place indicators and adjust refresh timing. It uses mouse clicks and Dock menu notifications to align indicators as menus open and close.

When macOS reports a change of desktop, MacDockDots briefly checks Dock icon positions more often.

**Manual Colors never requests Screen Recording or captures the screen.** Both modes need Dock access. Switching to Manual Colors stops brightness sampling. macOS keeps permissions you have already granted until you revoke them.

The app processes this information in memory and keeps no activity history. It never sends Dock items, screen images or pointer positions to the developer or third parties.

## Update checks and downloads

Automatic checks and installation are off by default. A manual check or an enabled automatic check uses [Sparkle](https://sparkle-project.org/) to request the update feed for the latest stable GitHub release. When you choose to install an update or enable automatic downloads and installation, Sparkle also requests the installer for the new version.

GitHub and its download servers may receive standard web request information, including your IP address and the app and updater versions. Sparkle system profiling is disabled. Requests contain no screen images or running app lists. See the [GitHub Privacy Statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement).

## What stays on your Mac

- **Language** defaults to Korean. Your choice is stored in the app’s local preferences.
- **Permission guide** preferences record locally whether setup is complete. On upgrade, the app uses the previous launch flag to avoid repeating the guide. It checks actual permissions with macOS.
- **Display settings** include color mode, contrast scope, active and background colors, accent color selection, style, app switching animation, border, size, bar length, position, contrast and opacity. macOS user preferences retain them between launches.
- **Update preferences** and the time of the last check are stored locally. Downloaded installers may remain temporarily in a local cache.
- **Reinstall backups** are created only when you choose Keep Settings and Quit. The app saves display settings to ~/Library/Application Support/MacDockDots/reinstall.json and deletes the backup after a successful restore. The file may remain if you never reopen the app or restoration fails.
- **Permissions and login items** are managed by macOS and excluded from the backup.
- **Copy MacDockDots Path** puts the app’s location on the system clipboard. The path may include your username. The app does not read the previous clipboard contents.

## Stopping access and removing data

1. Select **MacDockDots → Pause** in the menu bar to stop indicators and brightness sampling. Update checks run independently. Turn off **Indicator Settings… → Updates → Automatically check for updates** to disable scheduled checks and installation.
2. Revoke Dock access or Screen Recording for MacDockDots under **System Settings → Privacy & Security**. Manual Colors works without Screen Recording. Revoking Dock access stops indicators in both modes.
3. Before deleting the app, choose **MacDockDots → Reinstall or Remove… → Reset Settings and Quit…**. This removes the login item, language, display and update preferences, and the reinstall backup. If macOS refuses to remove the login item, preferences are preserved. Moving the app directly to the Trash may leave settings behind.

## Contact and changes

This policy covers MacDockDots. The privacy policy and licenses in About MacDockDots are bundled with the app and available offline. The [GitHub Privacy Statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) applies when you follow GitHub links, download releases or contact us there.

Use [GitHub Issues](https://github.com/jsk9943/MacDockDot/issues) for questions. Posts are public. Remove personal details such as email addresses, usernames and file paths before posting. Changes in how the app handles information will be documented here with the applicable version and effective date.
