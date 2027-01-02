"""Compile a headless replay from a baseline or the working tree.

Only adapt temporary copies in .build. Keep production timer, callbacks, state
transitions, CALayer updates and pixel processing. No privacy prompts or live UI.
"""
from pathlib import Path
import subprocess, sys
src, out = map(Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
def splice(s, start, end, replacement):
    i = s.index(start)
    return s[:i] + replacement + s[s.index(end,i):]
def adapt(s):
    return s.replace("NSScreen.screens", "ReplayScreen.screens").replace("CADisplayLink", "ReplayLink")

if '--reader' in sys.argv[3:]:
    # Preserve the real item discovery, AX decoding and visibility decisions.
    # Swap only the clock and AXUIElement calls for deterministic fixtures.
    reader = (src / 'Dock.swift').read_text().split('@MainActor\nfinal class Overlay')[0]
    reader = reader.replace('AXUIElement', 'ReplayElement')
    reader = reader.replace('ProcessInfo.processInfo.systemUptime', 'ReaderReplay.now')
    (out / 'Reader.swift').write_text(reader)
    files = [src / (name + '.swift') for name in ['Indicator', 'Options', 'Localization', 'Tracking']]
    subprocess.run(['swiftc', '-swift-version', '5', '-module-cache-path', '.build/cache',
                    '-parse-as-library', *files, out / 'Reader.swift', Path(__file__).with_name('ReaderReplay.swift'),
                    '-o', out / 'reader'], check=True)
    sys.exit(0)

s = (src / 'main.swift').read_text().split('@main')[0]
manual = 'enum ColorMode' in (src / 'Options.swift').read_text()
flags = ['-D', 'HAS_MANUAL_MODE'] if manual else []
if 'controls.checkDock(' in s: flags.extend(['-D', 'HAS_DOCK_PROBE'])
if 'PermissionMonitor()' in s:
    flags.extend(['-D', 'HAS_PERMISSION_MONITOR'])
    s = s.replace('PermissionMonitor()', 'PermissionMonitor(preferences: Replay.preferences)')
if (src / 'DockEnvironment.swift').exists():
    flags.extend(['-D', 'HAS_PER_ICON_CONTRAST'])
    s = splice(s, '        do {\n            try ReinstallSettings', '        tracker.onRead', '')
    for module in ['DockEnvironment', 'DockTracker', 'ContrastSampler']:
        s += '\n' + (src / (module + '.swift')).read_text()
    s = splice(s, '        let prefs = UserDefaults', '        let height =',
               '        pid = 1\n        magnification = !Replay.scenario.hasPrefix("spaces-recovery")\n        let changed = false\n')
    s = splice(s, '        running.removeAll', '        lastAppCheck = now', '')
else:
    s = splice(s, '        do {\n            try ReinstallSettings', '        controls.changed', '')
    s = splice(s, '        let prefs = UserDefaults', '        let height =', '        pid = 1\n')
    s = splice(s, '        running.removeAll', '        lastSettingsCheck = clock', '')
s = s.replace('Controls()', 'ReplayControls()').replace('NSWorkspace.shared.notificationCenter','Replay.workspace')
s = s.replace('NotificationCenter.default.addObserver', 'Replay.workspace.addObserver')
s = s.replace('NSWorkspace.shared.frontmostApplication', '(nil as NSRunningApplication?)')
s = s.replace('DockReader()', 'ReplayReader()').replace('SCScreenshotManager.captureImage', 'Replay.captureImage')
s = s.replace('menuTransition: tracker.motion.', 'transition: tracker.motion.')
s = s.replace('URL.applicationSupportDirectory.appending(path: "com.apple.wallpaper/Store")', 'Replay.wallpaperStore')
s = s.replace('DockAccess.allowed()', 'Replay.allowed').replace('CGPreflightScreenCaptureAccess()', 'Replay.screenAccess')
s = s.replace('mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved)', 'Replay.mouse =')
s = s.replace('observeMenus(pid: environment.pid)', 'Replay.menuChanged = { [weak self] in self?.menuChanged(opened: $0) }')
s = s.replace('NSEvent.addGlobalMonitorForEvents(matching: events)', 'Replay.monitor(matching: events)')
s = s.replace('NSEvent.removeMonitor(mouseMonitor)', 'Replay.removeMonitor(mouseMonitor)')
s = s.replace('NSEvent.mouseLocation', 'Replay.pointer')
s = s.replace('private var magnification = false', 'private var magnification = true')
s = s.replace('@objc private func tick() {','@objc private func tick() {\n        Replay.ticks += 1')
s = s.replace('NSWorkspace.shared.accessibilityDisplayShouldReduceMotion', 'false')
if (src / 'Tracking.swift').exists():
    tracking = (src / 'Tracking.swift').read_text().replace('info.isLowPowerModeEnabled','(Replay.scenario == "low" || Replay.scenario.hasSuffix("-low"))')
    (out / 'Tracking.swift').write_text(tracking)
(out / 'Delegate.swift').write_text(adapt(s))
d = (src / 'Dock.swift').read_text()
d = splice(d, 'actor DockReader', '@MainActor\nfinal class Overlay', '')
d = splice(d, '    private let panel = NSPanel', '    private let root', '    private let panel = ReplayPanel()\n')
d = splice(d, '    init() {\n        let view = NSView()', '    func hide()', '    init() {}\n')
if manual:
    d = d.replace('let frame = row.panelFrame', '''if options.mode == .manual {
            precondition(appearance.patches.allSatisfy { $0 == nil })
            Replay.manualDraws += 1
        }
        let frame = row.panelFrame''')
d = d.replace('let frame = row.panelFrame', 'Replay.draws += 1\n        let frame = row.panelFrame')
if 'let offset = projection?' in d:
    d = d.replace('let along = horizontal ?', 'if offset != 0 { Replay.offsets += 1 }\n            let along = horizontal ?')
if 'let maskInset = native - retreat' in d:
    d = d.replace('            if applyStyle {', '''            if i == 0 && Replay.spaces {
                Replay.lastInk = appearance.ink
                Replay.dot = dot.position
                Replay.cover = mask.position
                precondition(dot.animation(forKey: "position") == nil, "animated a Space as an app launch")
            }
            if applyStyle {''')
(out / 'Overlay.swift').write_text(adapt(d))
files = [p for p in src.glob('*.swift') if p.name in ('Indicator.swift','Options.swift','DockAccess.swift','Localization.swift')]
if (src / 'Tracking.swift').exists(): files.append(out / 'Tracking.swift')
subprocess.run(['swiftc','-O','-swift-version','5','-module-cache-path','.build/cache','-parse-as-library',
                '-target','arm64-apple-macosx15.2', *flags, *files,out/'Delegate.swift',out/'Overlay.swift',
                Path(__file__).with_name('Replay.swift'),'-o',out/'replay'], check=True)
