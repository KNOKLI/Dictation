import AppKit
import Testing
@testable import Dictation

@Suite(.serialized) @MainActor
struct RecordingHUDTests {
    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    private var panels: [NSPanel] {
        NSApplication.shared.windows.compactMap { $0 as? NSPanel }
            .filter { $0.isVisible && $0.frame.size == HUDController.size }
    }

    @Test func recordingOnEveryDisplayThroughRepeatedSessions() async throws {
        let state = AppState()
        let controller = HUDController(state: state)
        let screens = NSScreen.screens
        _ = try #require(screens.first, "Requires a macOS desktop session")
        for _ in 0..<3 {
            for phase in [AppState.Phase.recording, .transcribing] {
                state.phase = phase
                controller.update()
                #expect(panels.count == screens.count)
                for screen in screens {
                    let origin = NSPoint(x: screen.visibleFrame.midX - HUDController.size.width / 2,
                                         y: screen.visibleFrame.minY + 12)
                    #expect(panels.contains { $0.frame.origin == origin && !$0.isKeyWindow })
                }
            }
            state.phase = .idle
            controller.update()
            #expect(panels.isEmpty)
        }
    }

    @Test func restoresPanelCoveredByAnotherWindow() async throws {
        let state = AppState()
        let controller = HUDController(state: state)
        state.phase = .recording
        controller.update()
        defer { state.phase = .idle; controller.update() }
        let panel = try #require(panels.first)
        let cover = NSWindow(contentRect: panel.frame.insetBy(dx: -4, dy: -4), styleMask: .borderless,
                             backing: .buffered, defer: false)
        cover.isOpaque = true
        cover.backgroundColor = .windowBackgroundColor
        cover.level = panel.level
        cover.collectionBehavior = panel.collectionBehavior
        cover.orderFrontRegardless()
        defer { cover.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(50))

        // Both windows remain ordered in. WindowServer reports the actual front-to-back order.
        func coverIsInFront() throws -> Bool {
            let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
            let ids = try #require(windows).compactMap { $0[kCGWindowNumber as String] as? Int }
            return try #require(ids.firstIndex(of: cover.windowNumber)) < #require(ids.firstIndex(of: panel.windowNumber))
        }
        #expect(try coverIsInFront())
        #expect(panel.isVisible)
        let deadline = ContinuousClock.now + .seconds(3)
        while try coverIsInFront(), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(try !coverIsInFront())
        #expect(!panel.isKeyWindow)
    }
}
