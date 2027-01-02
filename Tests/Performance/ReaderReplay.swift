// Deterministic AX transport for the DockReader copy compiled with --reader.
import ApplicationServices
import Foundation

final class ReplayElement: NSObject {
    let index: Int
    init(_ index: Int) { self.index = index }
}

func ReplayElementCreateApplication(_ pid: pid_t) -> ReplayElement {
    ReaderReplay.pid = pid
    return ReplayElement(-2)
}

func ReplayElementSetMessagingTimeout(_ item: ReplayElement, _ timeout: Float) {}

func ReplayElementCopyAttributeValue(_ item: ReplayElement, _ key: CFString, _ value: inout CFTypeRef?) -> AXError {
    if key as String == kAXRoleAttribute {
        value = kAXListRole as CFString
    } else if item.index == -2 {
        ReaderReplay.scans += 1
        value = [ReplayElement(-1)] as CFArray
    } else {
        value = (0..<36).map(ReplayElement.init) as CFArray
    }
    return .success
}

func ReplayElementCopyMultipleAttributeValues(_ item: ReplayElement, _ keys: CFArray,
                                              _ options: AXCopyMultipleAttributeOptions,
                                              _ result: inout CFArray?) -> AXError {
    if CFArrayGetCount(keys) == 4 {
        let running = item.index < ReaderReplay.running
        result = [kAXApplicationDockItemSubrole as NSString, NSNumber(value: running),
                  NSNull(), "App \(item.index)" as NSString] as CFArray
    } else {
        ReaderReplay.positions += 1
        if ReaderReplay.error != .success { return ReaderReplay.error }
        var p = CGPoint(x: 100 + item.index * 50, y: ReaderReplay.hidden ? 950 : 850)
        var size = CGSize(width: 48, height: 48)
        result = [AXValueCreate(.cgPoint, &p)!, AXValueCreate(.cgSize, &size)!] as CFArray
    }
    return .success
}

func ReplayElementCopyElementAtPosition(_ dock: ReplayElement, _ x: Float, _ y: Float,
                                        _ hit: inout ReplayElement?) -> AXError {
    hit = dock
    return .success
}

func ReplayElementGetPid(_ hit: ReplayElement, _ owner: inout pid_t) -> AXError {
    owner = ReaderReplay.pid
    return .success
}

@main enum ReaderReplay {
    static var now = 0.0, pid: pid_t = 1
    static var running = 21, scans = 0, positions = 0
    static var hidden = false
    static var error = AXError.success

    static func main() async {
        let reader = DockReader()
        func expect(_ time: Double, scans expected: Int, force: Bool = false,
                    transition: Bool = false, pid: pid_t = 1) async {
            now = time
            scans = 0
            positions = 0
            let state = await reader.read(pid: pid, screens: [CGRect(x: 0, y: 0, width: 1440, height: 900)],
                                          edge: .bottom, running: [:], force: force,
                                          discoveryInterval: 4, transition: transition)
            precondition(scans == expected, "unexpected inventory count at \(time)")
            switch state {
            case .visible(let row, let apps):
                precondition(!hidden && error == .success && row.icons.count == running && apps.count == running)
            case .hidden:
                precondition(hidden && error == .success && positions == 1)
            case .unavailable:
                precondition(error != .success)
            }
        }
        await expect(0, scans: 1)
        error = .cannotComplete
        for i in 1...6 { await expect(Double(i) / 60, scans: 0) }
        error = .success
        await expect(0.12, scans: 0)
        hidden = true
        for time in [0.3, 4.4, 8.4, 29.9] { await expect(time, scans: 0) }
        await expect(30, scans: 1)
        // Miss a launch while hidden and return during a Space transition.
        running += 1
        hidden = false
        await expect(35, scans: 1, transition: true)
        hidden = true
        await expect(35.2, scans: 0)
        // A missed quit and a timeout on the overdue probe need one repair.
        running -= 2
        hidden = false
        error = .cannotComplete
        await expect(40, scans: 0, transition: true)
        error = .success
        await expect(40.1, scans: 1, transition: true)
        await expect(40.2, scans: 0)
        hidden = true
        await expect(41, scans: 0)
        await expect(45, scans: 1, force: true)
        await expect(46, scans: 1, pid: 2)
        error = .invalidUIElement
        await expect(47, scans: 0, pid: 2)
        error = .success
        hidden = false
        await expect(47.1, scans: 1, pid: 2)
        print("Passed hidden Dock probes, missed launches and quits, timeouts and invalid AX items")
    }
}
