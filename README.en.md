# <img src="docs/icon.png" width="44" alt=""> MacDockDots

[한국어](README.md) · **English**

MacDockDots is a macOS menu bar app that highlights the active app and other running apps in your Dock. Let the indicators adapt to the background or choose your own colors and shapes.

[Privacy Policy](PRIVACY.en.md) · [MIT License](LICENSE)

**Manual Colors needs only Dock access.** Auto Contrast also needs Screen Recording. Screen images and lists of running apps stay in memory on your Mac. MacDockDots never writes them to disk or sends them elsewhere.

## Language and About

**Korean is the default.** Starting with 1.5.1, select **English** at the top of the permissions window on first launch. If you already use MacDockDots, open **MacDockDots → 인디케이터 설정… → 일반 → 언어 → English**. You can switch back under **Indicator Settings… → General → Language**. Your choice applies immediately and persists across launches. macOS permission prompts and Sparkle dialogs may follow your system language.

Open **About MacDockDots** from the menu bar or General settings to see the developer, version and build number. You can check for updates, visit GitHub, report a bug, or read the bundled privacy policy and licenses offline.

<img src="docs/about.en.png" alt="About MacDockDots with the installed version and links to updates and documents" width="330">

## Install

Requires an Apple Silicon Mac and macOS 15.2 or later. The disk image includes the app. You don’t need Xcode to run it.

1. [Download the latest release](https://github.com/jsk9943/MacDockDot/releases/latest) and open the DMG.
2. Drag **MacDockDots.app** to **Applications**. Once copying finishes, eject the disk image in Finder.
3. Open **Applications → MacDockDots**, then select **English**. To skip Screen Recording, choose **Manual · No Screen Recording**. In either mode, click **Open Dock Access Settings** and enable MacDockDots. The app checks that the Dock actually returns its list of icons.
4. Manual Colors is ready once Dock access works. For **Auto Contrast**, click **Open Screen Recording Settings**, enable MacDockDots and reopen it if prompted. Granted permissions are skipped.

Look for **three squares above two dots and a bar** in the menu bar. With the Standard style, a short bar marks the active app and dots mark other running apps. MacDockDots itself has no Dock tile.

To launch automatically, enable **MacDockDots → Indicator Settings… → General → Open at Login**. It starts off.

<details>
<summary><strong>If macOS blocks the first launch</strong></summary>

The build script uses local signing by default. macOS may block an unnotarized build.

- If macOS can’t verify the developer, check the source and file first. Only if you trust the release, use **Open Anyway** next to MacDockDots in **System Settings → Privacy & Security** and follow the prompts.
- Stop if macOS reports malware or a damaged file. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

</details>

<details>
<summary><strong>Grant permissions step by step</strong></summary>

Reopen the guide from **MacDockDots → Check Permissions…**. The guide moves beside System Settings. The blue outline and moving pointer are examples. Click the actual controls in System Settings. Drag the guide by its title bar if it overlaps the controls.

| 1. Dock access | 2. Screen Recording for Auto Contrast |
| --- | --- |
| <img src="docs/dock-access.en.png" alt="Dock access instructions" width="310"> | <img src="docs/screen-recording.en.png" alt="Screen Recording instructions" width="310"> |
| Enable MacDockDots under **Accessibility** or **System & App Protection Overrides** to find running apps and icon positions. | Enable screen access under **Screen & System Audio Recording**. Audio-only access cannot measure brightness. |

- If the app is missing, choose **App Missing? → Copy MacDockDots Path**. Click **+** below the list in System Settings. Press **⇧⌘G**, paste the path and press Return. Confirm it points to the running app and add it.
- Names vary by macOS version. On macOS 27.3 or later, look for **System & App Protection Overrides**. See [Apple’s guide to app control permissions](https://support.apple.com/en-us/149699).
- Grant access only to apps you trust. These permissions can expose other apps or screen contents. MacDockDots never requests Full Disk Access or microphone access.
- Reopen the app if macOS asks. If the guide doesn’t advance after you grant access, select **Help → Relaunch App**.

</details>

### If the Dock denies access

On macOS 27.3.1, choosing only the Dock under **Choose Apps** can pass the initial permission check while the Dock still refuses to return its icons. Neither color mode can display indicators in this case. Screen Recording and Full Disk Access won’t resolve this issue.

1. Check the access scope for MacDockDots under **System Settings → Privacy & Security → System & App Protection Overrides**.
2. A broader override can allow control of your Mac and other apps. Read [Apple’s explanation](https://support.apple.com/en-us/149699) and enable it only if you understand and accept that access. If the options are missing, remove only MacDockDots from the list and use **+** to add the copy in Applications again.
3. MacDockDots retries the connection. Reopen it if macOS asks.

## Customize the indicators

Open **MacDockDots → Indicator Settings…**. Click icons in the preview to move the active indicator. Use the sun and moon to compare backgrounds. These preview controls leave real apps and the system appearance unchanged.

- **Design** lets you choose from six styles, set colors and toggle borders.
- **Adjustments** controls size, position, contrast and opacity. Use − and + to move one step at a time.
- **General** includes language, About, Open at Login, permissions, reinstallation and removal.
- **Updates** offers manual checks and automatic check and installation options.

Changes apply to the Dock immediately and are saved automatically.

<img src="docs/manual-colors.en.png" alt="Setting separate active and background colors in Manual Colors" width="520">

### Color modes

- **Auto Contrast** is the default. It chooses black or white from the median brightness at the indicator positions. You can override the active app with **Custom** or **macOS Accent**.
- **Manual Colors** lets you choose separate active and background colors, including the macOS accent for the active app. It skips screen capture and never requests Screen Recording. Revoke any earlier grant in System Settings if you wish.
- Click **Change Color…** to open the macOS color panel in front of settings. Choose **Custom** first for the active app. The panel title identifies the color being edited.
- **If dots overlap in Manual Colors**, turn off **Show indicators for open applications** in **System Settings → Desktop & Dock**. Manual Colors leaves the built-in dots visible. MacDockDots leaves your Dock settings unchanged, so turn this option back on yourself if needed.

### Styles and sizes

| Style | Active app | Background apps |
| --- | --- | --- |
| Standard | Short bar | Round dot |
| Classic | Round dot | Round dot |
| Minimal | Longer, thicker line | Shorter, thinner line |
| Neon | Glowing dot | Glowing dot |
| Ring | Ring with a center dot | Hollow ring |
| Diamond | Filled diamond | Hollow diamond |

| Setting | Default | How it works |
| --- | --- | --- |
| Contrast / Opacity | 100% | Adjust contrast in Auto Contrast or opacity in Manual Colors. At 0% the added indicators disappear. |
| Dot Size | 6 pt | Choose 3–10 pt in 0.5 pt steps. This also changes bar thickness. |
| Bar Length | Automatic | Up to 20 pt in Standard and Minimal. Click ↺ to return to twice the dot size. |
| Position | Automatic | Move right to approach the icon. Click ↺ to restore the detected position. The fallback is 8 pt from the screen edge in Manual Colors or when detection fails. |
| Border | On | Adds a light or dark outline. |
| Halve background contrast / opacity | On | At 80% for the active app, other running apps use 40%. |

**Restore Defaults** resets only the design. It preserves language, color mode and login preferences. Settings and reinstall backups from earlier versions remain compatible.

## Open at Login

Copy the app to Applications before enabling **Indicator Settings… → General → Open at Login**. This launches MacDockDots in the menu bar when you sign in.

- **Approval Required…** opens **System Settings → General → Login Items & Extensions**. Allow MacDockDots there to complete registration.
- Disabling this switch takes effect at the next login. The current session continues.
- The switch reflects the registration reported by macOS, even after a design reset.

### If registration fails

A login item may still point to an older copy after the app moves.

1. Under **System Settings → General → Login Items & Extensions → Open at Login**, right-click a previous MacDockDots entry or `previous.bundle-backup` and choose **Show in Finder**.
2. Use **−** only for a confirmed old MacDockDots copy, such as `MacDockDots/.build/build.…/previous.bundle-backup`. Leave unfamiliar entries alone.
3. Quit the older copy, open the app in Applications, enable **Open at Login** again and verify the entry. You can keep your existing permissions.

## Updates and reinstallation

**In-app updates are available from 1.5.0 build 13.** For an older build, replace the app manually once. Your display settings carry over.

- Select **MacDockDots → Check for Updates…** or **Indicator Settings… → Updates → Check Now…** at any time.
- Enable **Automatically check for updates** to check the latest stable GitHub release about once a day while the app runs. A download arrow in the menu bar signals an available update.
- **Automatically download and install** downloads the update in advance and installs it when you quit. macOS may ask for approval. Turning off automatic checks also disables automatic installation. Both start off.

<img src="docs/updates.en.png" alt="Updates tab showing the build, manual check button and automatic update options" width="520">

### Replace or reinstall manually

Quit the app and replace it in the same location. To make a backup first, follow these steps.

1. From 1.3.0 onward, choose **MacDockDots → Reinstall or Remove… → Keep Settings and Quit**. Finder selects the app before it quits.
2. Replace it with the new copy and open it from the same folder.
3. The app keeps existing settings, fills missing values from the backup and deletes the backup after a successful restore. Verify login items and permissions separately.

The backup at `~/Library/Application Support/MacDockDots/reinstall.json` contains display preferences including color mode and style. It excludes permissions and account information. Avoid **Reset Settings and Quit…** when reinstalling.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Missing menu bar icon | Reopen MacDockDots from Applications. A crowded menu bar can hide icons. |
| Indicators don’t change | Use **Check Permissions…**, select **Resume** if paused and raise contrast or opacity above 0%. |
| Duplicate dots or visible traces | In Manual Colors, disable built-in indicators. In Auto Contrast, click ↺ next to Position under Adjustments. Move the pointer away from the Dock and choose **Detect Positions Again**. |
| Missing active bar | With Standard selected, alternate between two apps with Dock icons. If the active app can’t be uniquely identified, only dots appear. |
| Update check fails | Check your connection and the [latest release](https://github.com/jsk9943/MacDockDot/releases/latest). The release must include a signed `appcast.xml`. |
| Permissions requested again after an update | Review the permissions for your mode and reopen the app. |

### Repair a stale permission

1. First try **Check Permissions… → Help → Relaunch App**.
2. If a granted permission still appears missing, use **Help → Repair Permissions…** and choose only that permission. New installations can skip repair.
3. Confirm and grant the permission again in macOS. Repair clears the selected record only for this user’s MacDockDots and cannot grant access. Reopen the app if macOS quits it.
4. If needed, remove only MacDockDots with **−** in System Settings and add it again with **+**. Use **Help → Show App in Finder** to locate the running copy.

A rebuilt, locally signed app may require renewed approval. Your settings and other apps’ permissions can stay in place.

## Pause, reset or remove

- **Pause** stops indicators and brightness sampling.
- **Indicator Settings… → Restore Defaults** resets the design.
- **Reinstall or Remove… → Reset Settings and Quit…** removes the login item first, then clears language, display preferences, update settings and the reinstall backup. If login item removal fails, preferences are preserved.
- Move the selected `MacDockDots.app` to the Trash in Finder. Optionally remove its Accessibility and Screen Recording entries in Privacy & Security. Keep unrelated files and project sources.

## How it works

- The Accessibility API provides running apps and icon positions. When apps launch or quit, existing indicators follow the Dock until it settles, for up to one second per change.
- Pointer movement indicates when the cursor approaches a magnified Dock. The app collects no clicks or keystrokes and avoids queuing overlapping position requests.
- For fast motion along a magnified Dock, measured icon velocity predicts positions up to one frame (16.7 ms) and 5 pt ahead. Prediction stops on pauses and reversals. It is disabled during launches and quits and with Reduce Motion enabled.
- The default target is 60 updates per second. Low Power Mode, 8 GB of memory or less, six or fewer active CPU cores, high thermal pressure or repeated slow reads disable prediction and lower the target to 30. See the [performance tests](Tests/Performance/README.md).
- Auto Contrast samples brightness about every three seconds while idle, or five seconds under constraints. Colors stay stable during motion. Sampling stops when the Dock hides, and periodic checks stop when the screen sleeps.
- Screen Recording permits full-screen access. Auto Contrast captures only a strip 22 pt deep spanning running icons along the Dock edge, independently of position tracking. Images are never saved or sent. No audio is collected.
- With built-in dots enabled, Auto Contrast reconstructs the background from pixels on either side of each dot. Animated or complex backgrounds may leave traces. This step is skipped when built-in indicators are disabled.

## Build and distribution

Install Xcode Command Line Tools on an Apple Silicon Mac and run `./build.command` in the project folder. The first build downloads [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.1) and checks its SHA-256 checksum and framework signature.

- `./package.command` creates a local DMG without an update signing key.
- `./package.command --release` uses the maintainer’s keychain to sign the installer and feed. See the [release guide in Korean](docs/RELEASING.md).
- `./build.command --test` checks display logic, preferences and translations. `./Tests/Updates/check.command` uses a temporary key and local server to test update settings and detection.

## License

MacDockDots uses the [MIT License](LICENSE). Keep the copyright and license notice with copies or substantial portions of the software.

Updates use [Sparkle](https://sparkle-project.org/). The app includes its license at `Contents/Resources/Sparkle-LICENSE`.
