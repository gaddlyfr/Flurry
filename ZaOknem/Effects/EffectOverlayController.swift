import AppKit

/// Gdzie rysować efekty.
enum EffectPlacement: String, CaseIterable, Identifiable, Sendable {
    /// Nad oknami (pod paskiem menu i Dockiem).
    case aboveWindows
    /// Tylko na pulpicie: nad tapetą, pod ikonami i oknami.
    case desktopOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aboveWindows: String(localized: "Na oknach")
        case .desktopOnly: String(localized: "Tylko pulpit")
        }
    }

    /// Poziom okna nakładki.
    var windowLevel: NSWindow.Level {
        switch self {
        case .aboveWindows:
            .floating
        case .desktopOnly:
            // Tuż pod ikonami pulpitu — nad tapetą (także nad tapetą MacGlow).
            NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
        }
    }
}

/// Przezroczyste okna z efektami, po jednym na ekran. Nie przechwytują kliknięć.
@MainActor
final class EffectOverlayController {
    struct Configuration: Equatable {
        var effect: ScreenEffect = .none
        var strength: Double = 1
        var slant: Double = 0
        var opacity: Double = 0.85
        var hideInFullScreen = true
        var placement: EffectPlacement = .aboveWindows
    }

    private var windows: [NSWindow] = []
    private var configuration = Configuration()
    private var screenObserver: NSObjectProtocol?

    func apply(_ configuration: Configuration) {
        let rebuild = windows.isEmpty
            || configuration.hideInFullScreen != self.configuration.hideInFullScreen
            || configuration.placement != self.configuration.placement
        self.configuration = configuration
        if configuration.effect == .none && windows.isEmpty { return }
        if rebuild { rebuildWindows() }
        for window in windows {
            window.alphaValue = configuration.opacity
            (window.contentView as? WeatherEffectView)?.apply(effect: configuration.effect, strength: configuration.strength, slant: configuration.slant)
        }
    }

    func start() {
        guard screenObserver == nil else { return }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.windows.isEmpty else { return }
                self.rebuildWindows()
                self.apply(self.configuration)
            }
        }
    }

    func stopAll() {
        windows.forEach { $0.orderOut(nil) }
        windows = []
    }

    private func rebuildWindows() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.isReleasedWhenClosed = false
            window.level = configuration.placement.windowLevel
            // Bez .fullScreenAuxiliary okno nie pojawia się nad aplikacjami na pełnym ekranie (filmy, gry).
            window.collectionBehavior = configuration.hideInFullScreen || configuration.placement == .desktopOnly
                ? [.canJoinAllSpaces, .stationary, .ignoresCycle]
                : [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            window.setFrame(screen.frame, display: false)
            window.contentView = WeatherEffectView(frame: CGRect(origin: .zero, size: screen.frame.size))
            window.orderFrontRegardless()
            return window
        }
    }
}
