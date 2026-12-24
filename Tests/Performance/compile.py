"""Compile a headless replay from either 71070ac or the working tree.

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

s = (src / 'main.swift').read_text().split('@main')[0]
s = splice(s, '        do {\n            try ReinstallSettings', '        controls.changed', '')
s = splice(s, '        let prefs = UserDefaults', '        let height =', '        pid = 1\n')
s = splice(s, '        running.removeAll', '        lastSettingsCheck = clock', '')
s = s.replace('Controls()', 'ReplayControls()').replace('NSWorkspace.shared.notificationCenter','Replay.workspace')
s = s.replace('DockReader()', 'ReplayReader()').replace('SCScreenshotManager.captureImage', 'Replay.captureImage')
s = s.replace('DockAccess.allowed()', 'Replay.allowed').replace('CGPreflightScreenCaptureAccess()', 'Replay.allowed')
if 'private func monitorMouse(' in s:
    s = splice(s,'    private func monitorMouse(', '    func applicationShouldHandleReopen', '    private func monitorMouse(_ enabled: Bool) {}\n')
s = s.replace('NSEvent.mouseLocation', 'CGPoint(x: 700, y: 450)')
s = s.replace('@objc private func tick() {','@objc private func tick() {\n        Replay.ticks += 1')
s = s.replace('NSWorkspace.shared.accessibilityDisplayShouldReduceMotion', 'false')
if (src / 'Tracking.swift').exists():
    tracking = (src / 'Tracking.swift').read_text().replace('info.isLowPowerModeEnabled','(Replay.scenario == "low")')
    (out / 'Tracking.swift').write_text(tracking)
(out / 'Delegate.swift').write_text(adapt(s))
d = (src / 'Dock.swift').read_text()
d = splice(d, 'actor DockReader', '@MainActor\nfinal class Overlay', '')
d = splice(d, '    private let panel = NSPanel', '    private let root', '    private let panel = ReplayPanel()\n')
d = splice(d, '    init() {\n        let view = NSView()', '    func hide()', '    init() {}\n')
d = d.replace('let frame = row.panelFrame', 'Replay.draws += 1\n        let frame = row.panelFrame')
(out / 'Overlay.swift').write_text(adapt(d))
files = [p for p in src.glob('*.swift') if p.name in ('Indicator.swift','Options.swift','DockAccess.swift')]
if (src / 'Tracking.swift').exists(): files.append(out / 'Tracking.swift')
subprocess.run(['swiftc','-O','-swift-version','5','-module-cache-path','.build/cache','-parse-as-library',
                '-target','arm64-apple-macosx15.2', *files,out/'Delegate.swift',out/'Overlay.swift',
                Path(__file__).with_name('Replay.swift'),'-o',out/'replay'], check=True)
