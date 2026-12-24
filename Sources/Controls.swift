import AppKit
import SwiftUI
import ApplicationServices

@MainActor
final class Controls: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "준비 중…", action: nil, keyEquivalent: "")
    private let pause = NSMenuItem(title: "일시 정지", action: #selector(toggle), keyEquivalent: "")
    let model = SettingsModel()
    private var preferencesPanel: NSPanel?
    private let access = NSButton(title: "손쉬운 사용 허용…", target: nil, action: #selector(grantAX))
    private let capture = NSButton(title: "화면 기록 허용…", target: nil, action: #selector(grantCapture))
    private let help = NSTextField(wrappingLabelWithString: "")
    private var panel: NSPanel?
    private(set) var paused = false
    var changed: () -> Void = {}

    override init() {
        super.init()
        let icon = NSImage(systemSymbolName: "circle.lefthalf.filled", accessibilityDescription: "MacDockDots")
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip = "MacDockDots"
        let menu = NSMenu()
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(withTitle: "인디케이터 설정…", action: #selector(showPreferences), keyEquivalent: ",").target = self
        pause.target = self
        menu.addItem(pause)
        menu.addItem(withTitle: "위치 다시 감지", action: #selector(reloadDots), keyEquivalent: "").target = self
        menu.addItem(withTitle: "권한 확인…", action: #selector(showSetup), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "MacDockDots 종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
    }

    func report(_ text: String) {
        if status.title != text { status.title = text; model.status = text }
    }

    @objc private func toggle() {
        paused.toggle()
        pause.title = paused ? "다시 시작" : "일시 정지"
        changed()
    }

    @objc func showPreferences() {
        if preferencesPanel == nil {
            let host = NSHostingView(rootView: SettingsView(model: model))
            let window = NSPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                 styleMask: [.titled, .closable, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
            window.title = "MacDockDots 설정"
            window.contentView = host
            window.isReleasedWhenClosed = false
            window.hidesOnDeactivate = false
            window.center()
            preferencesPanel = window
        }
        preferencesPanel?.makeKeyAndOrderFront(nil)
        preferencesPanel?.orderFrontRegardless()
    }

    @objc private func reloadDots() { changed() }

    @objc func showSetup() {
        if panel == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 436, height: 274),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "MacDockDots"
            window.isReleasedWhenClosed = false
            window.hidesOnDeactivate = false
            let title = NSTextField(labelWithString: "Dock 배경에 맞춰 점 색상 바꾸기")
            title.font = .systemFont(ofSize: 20, weight: .semibold)
            title.frame = NSRect(x: 24, y: 218, width: 390, height: 30)
            let description = NSTextField(wrappingLabelWithString:
                "손쉬운 사용으로 실행 중인 앱의 위치를 확인합니다. 화면 기록으로 Dock 가장자리의 밝기를 읽습니다. 화면 이미지는 저장하거나 전송하지 않습니다.")
            description.frame = NSRect(x: 24, y: 149, width: 388, height: 62)
            for (i, button) in [access, capture].enumerated() {
                button.frame = NSRect(x: 18 + 203 * i, y: 107, width: 194, height: 36)
                button.target = self
            }
            help.frame = NSRect(x: 24, y: 46, width: 386, height: 50)
            help.textColor = .secondaryLabelColor
            let close = NSButton(title: "닫기", target: window, action: #selector(NSWindow.performClose(_:)))
            close.frame = NSRect(x: 326, y: 12, width: 92, height: 32)
            let restart = NSButton(title: "앱 다시 실행", target: self, action: #selector(relaunch))
            restart.frame = NSRect(x: 18, y: 12, width: 130, height: 32)
            for view in [title, description, access, capture, help, close, restart] {
                window.contentView?.addSubview(view)
            }
            window.center()
            panel = window
        }
        refresh(ax: AXIsProcessTrusted(), screen: CGPreflightScreenCaptureAccess())
        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
    }

    func refresh(ax: Bool, screen: Bool) {
        access.isEnabled = !ax
        access.title = ax ? "✓ 손쉬운 사용 허용됨" : "손쉬운 사용 허용…"
        capture.isEnabled = !screen
        capture.title = screen ? "✓ 화면 기록 허용됨" : "화면 기록 허용…"
        help.stringValue = ax && screen
            ? "준비가 끝났습니다. 창을 닫아도 메뉴 막대의 ◐ 아이콘에서 점 위치를 조정하거나 종료할 수 있습니다."
            : "각 버튼을 눌러 시스템 설정에서 MacDockDots를 켜 주세요. 두 권한을 모두 켰는데도 반영되지 않으면 앱을 다시 실행해 주세요."
    }

    private func settings(_ section: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + section) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func grantAX() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        settings("Accessibility")
    }

    @objc private func grantCapture() {
        if !CGRequestScreenCaptureAccess() { settings("ScreenCapture") }
    }

    @objc private func relaunch() {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { app, _ in
            DispatchQueue.main.async {
                if app != nil { NSApp.terminate(nil) }
            }
        }
    }
}
