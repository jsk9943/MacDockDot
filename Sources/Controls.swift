import AppKit
import SwiftUI
import ServiceManagement
import ApplicationServices

@MainActor
final class Controls: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: L("준비 중…"), action: nil, keyEquivalent: "")
    private let pause = NSMenuItem(title: L("일시 정지"), action: #selector(toggle), keyEquivalent: "")
    let model = SettingsModel()
    private var preferencesPanel: NSPanel?
    private var aboutPanel: NSPanel?
    private var maintenancePanel: NSPanel?
    private let guide = PermissionGuide()
    private var panel: NSPanel?
    private var dockState = DockAccess.State.checking
    private var permissionWarning: PermissionMonitor.Issue?
    private var probe: Task<Void, Never>?
    var needsRefresh: Bool { preferencesPanel?.isVisible == true || panel?.isVisible == true }
    private(set) var paused = false
    var changed: () -> Void = {}
    var dockReady: () -> Void = {}

    override init() {
        super.init()
        model.permissions = { [weak self] in self?.showSetup() }
        model.manage = { [weak self] in self?.showMaintenance() }
        model.setLogin = { [weak self] enabled in self?.changeLogin(enabled) }
        model.about = { [weak self] in self?.showAbout() }
        LanguageStore.shared.onChange = { [weak self] in self?.refreshLanguage() }
        buildMenu()
        model.updates.start()
    }

    private func refreshLanguage() {
        model.colors.close()
        preferencesPanel?.title = L("MacDockDots 설정")
        maintenancePanel?.title = L("MacDockDots 관리")
        aboutPanel?.title = L("MacDockDots 정보")
        panel?.title = L("MacDockDots 권한 안내")
        buildMenu()
    }

    private func buildMenu() {
        item.menu?.removeAllItems()
        status.title = model.status.title
        pause.title = paused ? L("다시 시작") : L("일시 정지")
        let menu = NSMenu()
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(withTitle: L("인디케이터 설정…"), action: #selector(showPreferences), keyEquivalent: ",").target = self
        pause.target = self
        menu.addItem(pause)
        menu.addItem(withTitle: L("위치 다시 감지"), action: #selector(reloadDots), keyEquivalent: "").target = self
        menu.addItem(withTitle: L("권한 확인…"), action: #selector(showSetup), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: L("MacDockDots 정보"), action: #selector(showAbout), keyEquivalent: "").target = self
        let update = menu.addItem(withTitle: L("업데이트 확인…"), action: #selector(Updates.check), keyEquivalent: "")
        update.target = model.updates
        model.updates.reminder = { [weak self, weak update] version in
            update?.title = version.map { L("새 버전 %@ 보기…", $0) } ?? L("업데이트 확인…")
            self?.refreshMenuIcon(update: version)
        }
        model.updates.reminder(model.updates.available)
        menu.addItem(withTitle: L("재설치 및 제거…"), action: #selector(showMaintenance), keyEquivalent: "").target = self
        menu.addItem(withTitle: L("MacDockDots 종료"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
    }

    func setPermissionWarning(_ issue: PermissionMonitor.Issue?) {
        guard issue != permissionWarning else { return }
        permissionWarning = issue
        refreshMenuIcon(update: model.updates.available)
    }

    // Permission warnings take priority without discarding an available update.
    private func refreshMenuIcon(update: String?) {
        guard let button = item.button else { return }
        if let permissionWarning {
            let reason = permissionWarning == .dock ? L("Dock 접근 권한 필요") : L("화면 기록 권한 필요")
            let description = "MacDockDots · " + reason
            button.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: description)
            button.toolTip = description
        } else if let update {
            button.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: L("MacDockDots 업데이트"))
            button.toolTip = L("MacDockDots %@ 업데이트", update)
        } else {
            button.image = AppArtwork.menuIcon()
            button.toolTip = "MacDockDots"
        }
    }

    func report(_ key: String, count: Int? = nil) {
        let next = IndicatorStatus(key: key, count: count)
        guard next != model.status else { return }
        model.status = next
        status.title = next.title
    }

    private func makePanel(_ title: String, content: some View, nonactivating: Bool = false) -> NSPanel {
        let host = NSHostingView(rootView: content)
        var style: NSWindow.StyleMask = [.titled, .closable]
        if nonactivating { style.insert(.nonactivatingPanel) }
        let window = NSPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                             styleMask: style, backing: .buffered, defer: false)
        window.title = title
        window.contentView = host
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.center()
        return window
    }

    @objc private func showAbout() {
        if aboutPanel == nil {
            aboutPanel = makePanel(L("MacDockDots 정보"), content: AboutView(updates: model.updates))
        }
        NSApp.activate(ignoringOtherApps: true)
        aboutPanel?.makeKeyAndOrderFront(nil)
    }

    @objc private func toggle() {
        paused.toggle()
        pause.title = paused ? L("다시 시작") : L("일시 정지")
        changed()
    }

    @objc func showPreferences() {
        model.refreshLogin()
        if preferencesPanel == nil {
            let window = makePanel(L("MacDockDots 설정"), content: SettingsView(model: model), nonactivating: true)
            model.colors.attach(to: window)
            preferencesPanel = window
        }
        preferencesPanel?.makeKeyAndOrderFront(nil)
        preferencesPanel?.orderFrontRegardless()
    }

    func showMessage(_ heading: String, _ text: String) {
        let notice = NSAlert()
        notice.messageText = heading
        notice.informativeText = text
        notice.addButton(withTitle: L("확인"))
        NSApp.activate(ignoringOtherApps: true)
        notice.runModal()
    }

    private func confirm(_ heading: String, _ text: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = heading
        alert.informativeText = text
        alert.addButton(withTitle: L("취소")).keyEquivalent = "\r"
        alert.addButton(withTitle: action).hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertSecondButtonReturn
    }

    private func loginError(_ error: Error, enabling: Bool = false) {
        let notice = NSAlert()
        notice.messageText = L("로그인 항목을 변경할 수 없습니다")
        let temporary = error as? LoginItem.Failure == .temporaryLocation
        let reason: String
        if enabling && LoginItem.registrationConflict(error) {
            reason = L("macOS가 등록을 거부했습니다. ‘로그인 시 열기’에 previous.bundle-backup 또는 예전 MacDockDots가 있으면 우클릭 → ‘Finder에서 보기’로 위치를 확인하세요.\n\nMacDockDots의 이전 사본인 경우에만 목록에서 −로 뺀 뒤 응용 프로그램 폴더의 앱에서 자동 실행을 다시 켜세요.")
        } else {
            reason = error.localizedDescription
        }
        notice.informativeText = reason + L("\n\n실행 위치  ") + Bundle.main.bundlePath
        notice.addButton(withTitle: L("닫기"))
        if !temporary { notice.addButton(withTitle: L("로그인 항목 열기")) }
        notice.addButton(withTitle: L("Finder에서 앱 보기"))
        switch notice.runModal() {
        case .alertSecondButtonReturn where !temporary: SMAppService.openSystemSettingsLoginItems()
        case .alertSecondButtonReturn, .alertThirdButtonReturn: revealApp()
        default: break
        }
    }

    private func changeLogin(_ enabled: Bool) {
        defer { model.refreshLogin() }
        do {
            let status = try LoginItem.main.setEnabled(enabled)
            if status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { loginError(error, enabling: enabled) }
    }

    @objc private func showMaintenance() {
        if maintenancePanel == nil {
            maintenancePanel = makePanel(L("MacDockDots 관리"), content: MaintenanceView(
                reinstall: { [weak self] in self?.prepareUpdate() },
                repair: { [weak self] in self?.offerRepair() },
                remove: { [weak self] in self?.prepareRemoval() }
            ))
        }
        NSApp.activate(ignoringOtherApps: true)
        maintenancePanel?.makeKeyAndOrderFront(nil)
    }

    private func prepareUpdate() {
        do {
            try ReinstallSettings.current.prepare(model.options)
            revealApp()
            NSApp.terminate(nil)
        } catch { showMessage(L("백업에 실패해 종료하지 않았습니다"), error.localizedDescription) }
    }

    private func prepareRemoval() {
        guard confirm(L("설정을 지우고 종료할까요?"),
                      L("MacDockDots의 로그인 항목, 표시 설정, 재설치 백업을 삭제합니다. 이 작업은 되돌릴 수 없습니다. 앱 파일은 Finder에서 직접 휴지통으로 옮겨 주세요."),
                      action: L("초기화 후 종료")) else { return }
        do {
            model.flushOptions()
            try ReinstallSettings.current.prepareRemoval(login: .main)
            revealApp()
            NSApp.terminate(nil)
        } catch {
            model.refreshLogin()
            if LoginItem.main.status() != .notRegistered { loginError(error) }
            else { showMessage(L("초기화를 완료하지 못했습니다"), error.localizedDescription) }
        }
    }

    // Poll only while awaiting authorization. Normal position reads take over
    // after a successful probe. A lost connection triggers a new probe.
    func checkDock(recheck: Bool = false) -> DockAccess.State {
        guard DockAccess.allowed() else {
            probe?.cancel()
            probe = nil
            dockState = .missing
            return dockState
        }
        if dockState == .ready && !recheck { return .ready }
        if dockState == .missing || dockState == .ready { dockState = .checking }
        guard probe == nil else { return dockState }
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: DockAccess.bundleID)
            .first?.processIdentifier else {
            dockState = .waiting
            return dockState
        }
        probe = Task { [weak self] in
            let result = await Task.detached(priority: .utility) { DockAccess.probe(pid: pid) }.value
            guard let self, !Task.isCancelled else { return }
            self.probe = nil
            self.dockState = result
            if result == .ready { self.dockReady() }
        }
        return dockState
    }

    private func needsRepair(_ service: PrivacyRepair) -> Bool {
        service == .dock ? !DockAccess.allowed() : model.options.mode.needsScreen && !CGPreflightScreenCaptureAccess()
    }

    @objc private func offerRepair() {
        if dockState == .denied || dockState == .checking || dockState == .waiting {
            showSetup()
            return
        }
        let choices = PrivacyRepair.allCases.filter(needsRepair)
        guard !choices.isEmpty else {
            showMessage(L("필요한 권한이 모두 허용되어 있습니다"), L("초기화할 권한이 없습니다."))
            return
        }
        let menu = NSAlert()
        menu.messageText = L("어떤 권한이 인식되지 않나요?")
        menu.informativeText = L("이미 등록한 권한이 작동하지 않을 때만 사용하세요. 처음 설치했다면 권한 확인 창에서 바로 허용할 수 있습니다.")
        menu.addButton(withTitle: L("취소"))
        for choice in choices { menu.addButton(withTitle: choice.title) }
        let index = menu.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue - 1
        guard choices.indices.contains(index) else { return }
        let service = choices[index]
        guard confirm(L("%@ 등록을 초기화할까요?", service.title),
                      L("MacDockDots의 %@ 권한 기록만 지웁니다. 다른 권한과 표시 설정은 유지됩니다. macOS에서 직접 다시 허용하세요. 앱이 종료되면 다시 열어 주세요.", service.title),
                      action: L("선택한 권한 초기화")), needsRepair(service) else { return }
        Task {
            do {
                try await Task.detached { try service.reset() }.value
                showSetup()
                if guide.progress.next == service { openSettings(service) }
            } catch {
                showMessage(L("권한 등록을 초기화하지 못했습니다"), L("시스템 설정에서 MacDockDots 항목만 제거한 뒤 다시 추가하세요. 'Finder에서 앱 보기'로 실행 중인 파일을 찾을 수 있습니다."))
                showSetup()
            }
        }
    }

    @objc private func reloadDots() { changed() }

    func showUpdatePermissionNotice(for issue: PermissionMonitor.Issue) {
        guard panel?.isVisible != true else { return }
        let alert = NSAlert()
        alert.messageText = L("업데이트 후 권한 확인이 필요합니다")
        let reason = issue == .dock
            ? L("MacDockDots가 Dock 아이콘 위치를 읽을 수 없습니다.")
            : L("자동 대비에 필요한 화면 기록 권한이 없습니다.")
        alert.informativeText = reason + L("\n\n1.5.3에서 앱 서명 방식이 변경되어 macOS에서 권한을 다시 허용해야 할 수 있습니다. 기존 앱 설정은 그대로 유지됩니다.\n\n나중에 메뉴 막대의 ‘권한 확인…’에서도 설정할 수 있습니다.")
        alert.addButton(withTitle: L("권한 설정하기"))
        alert.addButton(withTitle: L("나중에")).keyEquivalent = "\u{1b}"
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { showSetup() }
    }

    @objc func showSetup() {
        if panel == nil {
            panel = makePanel(L("MacDockDots 권한 안내"), content: PermissionGuideView(
                guide: guide,
                selectMode: { [weak self] in self?.model.options.mode = $0 },
                open: { [weak self] in self?.openSettings($0) },
                reveal: { [weak self] in self?.revealApp() },
                restart: { [weak self] in self?.relaunch() },
                repair: { [weak self] in self?.offerRepair() },
                close: { [weak self] in self?.panel?.close() }
            ))
        }
        guard let panel else { return }
        guide.stop(panel)
        panel.center()
        refresh(dock: checkDock(), screen: model.options.mode.needsScreen && CGPreflightScreenCaptureAccess())
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func refresh(dock: DockAccess.State, screen: Bool) {
        if preferencesPanel?.isVisible == true { model.refreshLogin() }
        if let panel { guide.refresh(dock: dock, screen: screen, mode: model.options.mode, window: panel) }
    }

    @objc private func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private func openSettings(_ service: PrivacyRepair) {
        guard let panel, service == guide.progress.next,
              service == .dock || model.options.mode.needsScreen else { return }
        guide.start(panel, service: service)
        if service == .dock {
            guide.failed = !DockAccess.request(open: { NSWorkspace.shared.open($0) }) {
                if self.dockState == .missing { _ = DockAccess.allowed(prompt: true) }
            }
        } else if !CGRequestScreenCaptureAccess() {
            guide.failed = !NSWorkspace.shared.open(DockAccess.screen) && !NSWorkspace.shared.open(DockAccess.privacy)
        }
        refresh(dock: checkDock(), screen: model.options.mode.needsScreen && CGPreflightScreenCaptureAccess())
    }

    @objc private func relaunch() {
        model.flushOptions()
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { app, _ in
            DispatchQueue.main.async {
                if app != nil { NSApp.terminate(nil) }
            }
        }
    }
}
