import AppKit
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("Bottom pill and meeting card", .serialized)
final class BottomPillTests {
    private var pointer = NSPoint(x: -100_000, y: -100_000)

    private func withPill(_ body: (FloatingIndicatorController, AppConfig, () throws -> HoverIndicatorView) async throws -> Void) async throws {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = makeTestConfigStore(supportDirectory: directory)
        var config = AppConfig()
        config.indicatorAnchor = .bottomCenter
        config.indicatorHoverStyle = .shortcutPill
        config.dictationHotkey = HotkeyConfig(keyCode: 63, label: "Fn")
        config.holdToDictate = false
        store.save(config)
        let indicator = FloatingIndicatorController(configStore: store, pointerLocation: { [unowned self] in pointer })
        defer { indicator.close(); try? FileManager.default.removeItem(at: directory) }
        try await body(indicator, config) {
            try #require(NSApp.windows.flatMap { $0.contentView?.subviews ?? [] }
                .compactMap { $0 as? HoverIndicatorView }.first { $0.owner === indicator })
        }
    }

    /// Set MUESLI_MENU_SNAPSHOT_DIR to save what each state looks like.
    private func snapshot(_ view: NSView, _ name: String) throws {
        guard let directory = ProcessInfo.processInfo.environment["MUESLI_MENU_SNAPSHOT_DIR"], let layer = view.layer else { return }
        let scale: CGFloat = 4, pad: CGFloat = 12
        let size = CGSize(width: view.bounds.width + pad * 2, height: view.bounds.height + pad * 2)
        let context = try #require(CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                                             bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(NSColor(white: 0.75, alpha: 1).cgColor)
        context.fill(CGRect(origin: .zero, size: size))
        context.translateBy(x: pad, y: pad)
        layer.render(in: context)
        let image = try #require(context.makeImage())
        try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            .write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
    }

    @Test("the resting line sits bottom centre and a click starts hands-free")
    func clickStartsHandsFree() async throws {
        try await withPill { indicator, config, pill in
            var starts = 0, stops = 0, cancels = 0
            indicator.onStartToggleDictation = { starts += 1 }
            indicator.onStopToggleDictation = { stops += 1 }
            indicator.onCancelDictation = { cancels += 1 }
            indicator.setState(.idle, config: config)
            let visible = try #require(NSScreen.main?.visibleFrame)
            let frame = try #require(indicator.currentFrame)
            #expect(abs(frame.midX - visible.midX) <= 1)
            #expect(frame.minY - visible.minY <= 10)
            try await Task.sleep(for: .milliseconds(300))
            try snapshot(pill(), "1-resting-line")

            pointer = NSPoint(x: frame.midX, y: frame.minY + 6)
            indicator.setHovered(true)
            try await Task.sleep(for: .milliseconds(300))
            try snapshot(pill(), "2-hover")
            indicator.handleClick(atX: 60)
            #expect(starts == 1)

            indicator.isToggleDictation = true
            indicator.powerProvider = { -18 }
            indicator.setDictationState(.recording, config: config)
            try await Task.sleep(for: .milliseconds(700))
            try snapshot(pill(), "3-recording")
            indicator.handleClick(atX: 65)
            indicator.handleClick(atX: 10)
            #expect((starts, stops, cancels) == (1, 1, 1))
        }
    }

    @Test("other indicator styles keep ignoring idle clicks")
    func classicIgnoresIdleClick() async throws {
        try await withPill { indicator, config, _ in
            var config = config
            config.indicatorHoverStyle = .classic
            var starts = 0
            indicator.onStartToggleDictation = { starts += 1 }
            indicator.setState(.idle, config: config)
            indicator.handleClick(atX: 10)
            #expect(starts == 0)
        }
    }

    @Test("the meeting card opens bottom centre, clear of the pill")
    func meetingCardPlacement() async throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        var panel: NSPanel?
        let controller = MeetingNotificationController { panel = $0 }
        defer { controller.close() }
        var started = false
        #expect(controller.show(title: "Meeting detected", subtitle: "Google Meet", actionLabel: "Start Notetaker",
                                preferredScreen: screen, platform: .googleMeet, onStartRecording: { started = true }))
        let frame = try #require(panel?.frame)
        #expect(abs(frame.midX - screen.visibleFrame.midX) <= 1)
        #expect(frame.minY >= screen.visibleFrame.minY + 48)
        #expect(frame.maxY < screen.visibleFrame.midY)
        let content = try #require(panel?.contentView)
        try await Task.sleep(for: .milliseconds(500))
        content.display()
        try snapshot(content, "4-meeting-card")
        let start = try #require(content.subviews.flatMap(\.subviews).compactMap { $0 as? NSButton }.first { $0.title == "Start Notetaker" })
        #expect(start.sendAction(start.action, to: start.target))
        #expect(started)
    }
}
