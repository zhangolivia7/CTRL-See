import AppKit
import Carbon.HIToolbox

/// A system-wide shortcut (Control + Option + V) that opens the CtrlSee popup
/// from any app. Uses the Carbon hot key API, which needs no special permission.
@MainActor
final class HotKey {
    static let shared = HotKey()
    /// Shown in the popup header so people know it exists.
    static let display = "⌃⌥V"

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    func register() {
        guard hotKeyRef == nil else { return }

        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            Task { @MainActor in HotKey.shared.fire() }
            return noErr
        }, 1, &spec, nil, &handlerRef)

        let id = EventHotKeyID(signature: OSType(0x43545253), id: 1) // "CTRS"
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_V), UInt32(controlKey | optionKey), id,
            GetApplicationEventTarget(), 0, &hotKeyRef
        )
        if status != noErr {
            NSLog("CTRL-See: could not register \(Self.display) (status \(status)); another app may be using it")
        }
    }

    /// MenuBarExtra has no API to open itself on macOS 13, so click its status item.
    func fire() {
        guard let button = Self.statusButton() else { return }
        NSApp.activate(ignoringOtherApps: true)
        button.performClick(nil)
    }

    private static func statusButton() -> NSStatusBarButton? {
        for window in NSApp.windows where String(describing: type(of: window)).contains("StatusBarWindow") {
            if let button = find(NSStatusBarButton.self, in: window.contentView) { return button }
        }
        return nil
    }

    private static func find<T: NSView>(_ type: T.Type, in view: NSView?) -> T? {
        guard let view else { return nil }
        if let match = view as? T { return match }
        for sub in view.subviews { if let match = find(type, in: sub) { return match } }
        return nil
    }
}

