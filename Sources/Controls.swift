import AppKit
import SwiftUI
import ServiceManagement
import ApplicationServices

@MainActor
final class Controls: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "준비 중…", action: nil, keyEquivalent: "")
    private let pause = NSMenuItem(title: "일시 정지", action: #selector(toggle), keyEquivalent: "")
    let model = SettingsModel()
    private var preferencesPanel: NSPanel?
    private var maintenancePanel: NSPanel?
    private let access = NSButton(title: "손쉬운 사용 허용…", target: nil, action: #selector(grantAX))
    private let capture = NSButton(title: "화면 기록 허용…", target: nil, action: #selector(grantCapture))
    private let help = NSTextField(wrappingLabelWithString: "")
    private var panel: NSPanel?
    private var settingsFailed = false
    private(set) var paused = false
    var changed: () -> Void = {}

    override init() {
        super.init()
        model.manage = { [weak self] in self?.showMaintenance() }
        model.setLogin = { [weak self] enabled in self?.changeLogin(enabled) }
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
        menu.addItem(withTitle: "재설치 및 제거…", action: #selector(showMaintenance), keyEquivalent: "").target = self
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
        model.refreshLogin()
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

    func showMessage(_ heading: String, _ text: String) {
        let notice = NSAlert()
        notice.messageText = heading
        notice.informativeText = text
        notice.addButton(withTitle: "확인")
        NSApp.activate(ignoringOtherApps: true)
        notice.runModal()
    }

    private func confirm(_ heading: String, _ text: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = heading
        alert.informativeText = text
        alert.addButton(withTitle: "취소").keyEquivalent = "\r"
        alert.addButton(withTitle: action).hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertSecondButtonReturn
    }

    private func loginError(_ error: Error) {
        let notice = NSAlert()
        notice.messageText = "로그인 항목을 변경할 수 없습니다"
        notice.informativeText = error.localizedDescription + "\n응용 프로그램 폴더의 MacDockDots를 사용하고 시스템 설정에서 로그인 항목을 확인하세요."
        notice.addButton(withTitle: "닫기")
        notice.addButton(withTitle: "로그인 항목 열기")
        if notice.runModal() == .alertSecondButtonReturn {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    private func changeLogin(_ enabled: Bool) {
        defer { model.refreshLogin() }
        do {
            let status = try LoginItem.main.setEnabled(enabled)
            if status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { loginError(error) }
    }

    @objc private func showMaintenance() {
        if maintenancePanel == nil {
            let host = NSHostingView(rootView: MaintenanceView(
                reinstall: { [weak self] in self?.prepareUpdate() },
                repair: { [weak self] in self?.offerRepair() },
                remove: { [weak self] in self?.prepareRemoval() }
            ))
            let window = NSPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "MacDockDots 관리"
            window.contentView = host
            window.isReleasedWhenClosed = false
            window.hidesOnDeactivate = false
            window.center()
            maintenancePanel = window
        }
        NSApp.activate(ignoringOtherApps: true)
        maintenancePanel?.makeKeyAndOrderFront(nil)
    }

    private func prepareUpdate() {
        do {
            try ReinstallSettings.current.prepare(model.options)
            revealApp()
            NSApp.terminate(nil)
        } catch { showMessage("백업에 실패해 종료하지 않았습니다", error.localizedDescription) }
    }

    private func prepareRemoval() {
        guard confirm("설정을 지우고 종료할까요?",
                      "MacDockDots의 로그인 항목, 표시 설정, 재설치 백업을 삭제합니다. 이 작업은 되돌릴 수 없습니다. 앱 파일은 Finder에서 직접 휴지통으로 옮겨 주세요.",
                      action: "초기화 후 종료") else { return }
        do {
            try ReinstallSettings.current.prepareRemoval(login: .main)
            revealApp()
            NSApp.terminate(nil)
        } catch {
            model.refreshLogin()
            if LoginItem.main.status() != .notRegistered { loginError(error) }
            else { showMessage("초기화를 완료하지 못했습니다", error.localizedDescription) }
        }
    }

    private func needsRepair(_ service: PrivacyRepair) -> Bool {
        service == .dock ? !DockAccess.allowed() : !CGPreflightScreenCaptureAccess()
    }

    @objc private func offerRepair() {
        let choices = PrivacyRepair.allCases.filter(needsRepair)
        guard !choices.isEmpty else {
            showMessage("두 권한이 모두 허용되어 있습니다", "초기화할 권한이 없습니다.")
            return
        }
        let menu = NSAlert()
        menu.messageText = "어떤 권한이 인식되지 않나요?"
        menu.informativeText = "이미 등록한 권한이 작동하지 않을 때만 사용하세요. 처음 설치했다면 권한 확인 창에서 바로 허용할 수 있습니다."
        menu.addButton(withTitle: "취소")
        for choice in choices { menu.addButton(withTitle: choice.title) }
        let index = menu.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue - 1
        guard choices.indices.contains(index) else { return }
        let service = choices[index]
        guard confirm("\(service.title) 등록을 초기화할까요?",
                      "MacDockDots의 \(service.title) 권한 기록만 지웁니다. 다른 권한과 표시 설정은 유지됩니다. macOS에서 직접 다시 허용하세요. 앱이 종료되면 다시 열어 주세요.",
                      action: "선택한 권한 초기화"), needsRepair(service) else { return }
        Task {
            do {
                try await Task.detached { try service.reset() }.value
                showSetup()
                if service == .dock { grantAX() } else { grantCapture() }
            } catch {
                showMessage("권한 등록을 초기화하지 못했습니다", "시스템 설정에서 MacDockDots 항목만 제거한 뒤 다시 추가하세요. 'Finder에서 앱 보기'로 실행 중인 파일을 찾을 수 있습니다.")
                showSetup()
            }
        }
    }

    @objc private func reloadDots() { changed() }

    @objc func showSetup() {
        if panel == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 436, height: 334),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "MacDockDots"
            window.isReleasedWhenClosed = false
            window.hidesOnDeactivate = false
            let title = NSTextField(labelWithString: "두 가지 권한을 허용하면 바로 시작합니다")
            title.font = .systemFont(ofSize: 20, weight: .semibold)
            title.frame = NSRect(x: 24, y: 278, width: 390, height: 30)
            let description = NSTextField(wrappingLabelWithString:
                "손쉬운 사용으로 실행 중인 앱의 위치를 확인합니다. 화면 기록으로 Dock 가장자리의 밝기를 읽습니다. 화면 이미지는 저장하거나 전송하지 않습니다.")
            description.frame = NSRect(x: 24, y: 209, width: 388, height: 62)
            for (i, button) in [access, capture].enumerated() {
                button.frame = NSRect(x: 18 + 203 * i, y: 167, width: 194, height: 36)
                button.target = self
            }
            help.frame = NSRect(x: 24, y: 82, width: 388, height: 76)
            help.textColor = .secondaryLabelColor
            let close = NSButton(title: "닫기", target: window, action: #selector(NSWindow.performClose(_:)))
            close.frame = NSRect(x: 326, y: 12, width: 92, height: 32)
            let restart = NSButton(title: "앱 다시 실행", target: self, action: #selector(relaunch))
            restart.frame = NSRect(x: 18, y: 12, width: 130, height: 32)
            let locate = NSButton(title: "Finder에서 앱 보기", target: self, action: #selector(revealApp))
            locate.frame = NSRect(x: 144, y: 12, width: 155, height: 32)
            let repair = NSButton(title: "권한 등록 복구…", target: self, action: #selector(offerRepair))
            repair.frame = NSRect(x: 18, y: 49, width: 140, height: 30)
            let hint = NSTextField(labelWithString: "업데이트 후 권한이 인식되지 않을 때")
            hint.font = .systemFont(ofSize: 11)
            hint.textColor = .secondaryLabelColor
            hint.frame = NSRect(x: 162, y: 56, width: 256, height: 18)
            for view in [title, description, access, capture, help, close, restart, locate, repair, hint] {
                window.contentView?.addSubview(view)
            }
            window.center()
            panel = window
        }
        refresh(ax: DockAccess.allowed(), screen: CGPreflightScreenCaptureAccess())
        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
    }

    func refresh(ax: Bool, screen: Bool) {
        if preferencesPanel?.isVisible == true { model.refreshLogin() }
        access.isEnabled = !ax
        access.title = ax ? "✓ 손쉬운 사용 허용됨" : "손쉬운 사용 허용…"
        capture.isEnabled = !screen
        capture.title = screen ? "✓ 화면 기록 허용됨" : "화면 기록 허용…"
        if ax && screen {
            settingsFailed = false
            help.stringValue = "설정이 끝났습니다. 이 창을 닫아도 계속 작동합니다. 크기와 위치는 메뉴 막대의 ◐ 아이콘에서 조절하세요."
        } else if settingsFailed {
            help.stringValue = "시스템 설정을 열 수 없습니다. 개인정보 보호 및 보안에서 직접 MacDockDots를 추가하세요. 아래 버튼으로 실행 중인 앱의 위치를 확인할 수 있습니다."
        } else if !ax {
            if #available(macOS 27.3, *) {
                help.stringValue = "개인정보 보호 및 보안 → 시스템 및 앱 보호 기능 오버라이드에서 +를 눌러 MacDockDots를 추가하세요. 제어할 앱을 선택할 수 있으면 Dock을 선택하세요."
            } else {
                help.stringValue = "개인정보 보호 및 보안에서 MacDockDots의 손쉬운 사용을 켜세요. 목록에 없다면 +를 눌러 실행 중인 앱을 추가하세요."
            }
        } else {
            help.stringValue = "화면 및 시스템 오디오 녹음에서 MacDockDots의 화면 기록을 켜세요. 이미 허용하셨다면 앱 다시 실행을 눌러 주세요."
        }
    }

    @objc private func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    @objc private func grantAX() {
        settingsFailed = !DockAccess.request(open: { NSWorkspace.shared.open($0) }) {
            _ = DockAccess.allowed(prompt: true)
        }
        refresh(ax: DockAccess.allowed(), screen: CGPreflightScreenCaptureAccess())
    }

    @objc private func grantCapture() {
        settingsFailed = false
        if !CGRequestScreenCaptureAccess() {
            settingsFailed = !NSWorkspace.shared.open(DockAccess.screen) && !NSWorkspace.shared.open(DockAccess.privacy)
        }
        refresh(ax: DockAccess.allowed(), screen: CGPreflightScreenCaptureAccess())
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
