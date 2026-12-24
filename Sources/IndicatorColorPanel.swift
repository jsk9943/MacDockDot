import AppKit

// The settings window is nonactivating. Keep the shared color panel above
// its owner even when another application was frontmost before the click.
@MainActor
final class IndicatorColorPanel: NSObject {
    enum Target {
        case active, background
        var title: String { self == .active ? L("활성 앱") : L("백그라운드 앱") }
    }

    private weak var owner: NSWindow?
    private weak var model: SettingsModel?
    private var editing: Target?

    func attach(to window: NSWindow) {
        owner = window
        NotificationCenter.default.addObserver(self, selector: #selector(willClose),
                                                name: NSWindow.willCloseNotification, object: window)
    }

    func show(_ target: Target, model: SettingsModel) {
        guard let owner else { return }
        let panel = NSColorPanel.shared
        // Stop delivering changes to the previous row while seeding the new color.
        editing = nil
        panel.showsAlpha = false
        panel.isContinuous = true
        panel.color = (target == .active ? model.options.activeColor : model.options.backgroundColor).color
        panel.title = L("%@ 색상", target.title)
        self.model = model
        editing = target
        if panel.parent !== owner {
            NotificationCenter.default.addObserver(self, selector: #selector(willClose),
                                                    name: NSWindow.willCloseNotification, object: panel)
            NotificationCenter.default.addObserver(self, selector: #selector(colorChanged),
                                                    name: NSColorPanel.colorDidChangeNotification, object: panel)
            if let screen = owner.screen {
                let frame = owner.frame
                let available = screen.visibleFrame.insetBy(dx: 8, dy: 8)
                let right = frame.maxX + 10
                let left = frame.minX - panel.frame.width - 10
                let x = right + panel.frame.width <= available.maxX ? right : max(available.minX, left)
                let y = min(available.maxY, max(available.minY + panel.frame.height, frame.maxY))
                panel.setFrameTopLeftPoint(NSPoint(x: x, y: y))
            }
            owner.addChildWindow(panel, ordered: .above)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    @objc private func colorChanged(_ note: Notification) {
        guard let editing, let model, let panel = note.object as? NSColorPanel,
              let rgb = RGB(panel.color) else { return }
        switch editing {
        case .active: model.options.activeColor = rgb
        case .background: model.options.backgroundColor = rgb
        }
    }

    func close(ifEditing target: Target? = nil) {
        guard let editing, target == nil || target == editing else { return }
        NSColorPanel.shared.close()
    }

    @objc private func willClose(_ note: Notification) {
        guard let panel = note.object as? NSColorPanel else {
            close()
            return
        }
        editing = nil
        model = nil
        NotificationCenter.default.removeObserver(self, name: nil, object: panel)
        owner?.removeChildWindow(panel)
    }
}
