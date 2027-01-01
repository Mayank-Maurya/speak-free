import CoreGraphics
import Foundation

/// Pressing Fn on its own also sends a separate Globe key, which opens Emoji & Symbols
/// (even with "Press 🌐 key to" set to Do Nothing, until every app notices) and takes the
/// cursor from the app being dictated into. This drops that key and passes everything else.
final class GlobeKeyBlocker {
    static let globeKeyCode: Int64 = 179

    private let tap: CFMachPort
    private let source: CFRunLoopSource
    private let runLoop: CFRunLoop

    static func blocks(_ type: CGEventType, keyCode: Int64) -> Bool {
        (type == .keyDown || type == .keyUp) && keyCode == globeKeyCode
    }

    /// Nil without Accessibility permission.
    init?() {
        final class Port { var tap: CFMachPort? }
        let port = Port()
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, info in
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput, let info {
                    if let tap = Unmanaged<Port>.fromOpaque(info).takeUnretainedValue().tap {
                        CGEvent.tapEnable(tap: tap, enable: true)
                    }
                    return Unmanaged.passUnretained(event)
                }
                return GlobeKeyBlocker.blocks(type, keyCode: event.getIntegerValueField(.keyboardEventKeycode))
                    ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(port).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return nil }
        port.tap = tap
        self.tap = tap
        self.source = source

        // Its own thread: every keystroke passes through, so a busy main thread must not delay typing.
        let ready = DispatchSemaphore(value: 0)
        var loop: CFRunLoop?
        let thread = Thread {
            loop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(loop, source, .commonModes)
            ready.signal()
            withExtendedLifetime(port) { CFRunLoopRun() }
        }
        thread.name = "Globe key blocker"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        runLoop = loop!
    }

    deinit {
        CGEvent.tapEnable(tap: tap, enable: false)
        CFMachPortInvalidate(tap)
        CFRunLoopStop(runLoop)
    }
}
