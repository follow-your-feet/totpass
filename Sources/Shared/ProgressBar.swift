import SwiftUI
#if os(macOS)
import AppKit
private typealias PlatformView = NSView
private typealias PlatformColor = NSColor
#else
import UIKit
private typealias PlatformView = UIView
private typealias PlatformColor = UIColor
#endif

extension TOTP {
    /// Redraws only when the codes change, at each period start (instead of every second).
    static var codeSchedule: PeriodicTimelineSchedule {
        let now = Date().timeIntervalSince1970
        return .periodic(from: Date(timeIntervalSince1970: now - now.truncatingRemainder(dividingBy: period)), by: period)
    }
}

/// Fills left to right over each 30 s window, red for the last 5 s.
/// Core Animation runs the fill in the render server: the app wakes only at the colour switch and the
/// period end instead of redrawing SwiftUI 10×/s (that cost ~15 % CPU on the Mac).
struct ProgressBar: View {
    var height: CGFloat = 5

    var body: some View { Bar().frame(height: height) }

    #if os(macOS)
    private struct Bar: NSViewRepresentable {
        func makeNSView(context: Context) -> NSView { BarView() }
        func updateNSView(_ view: NSView, context: Context) {}
    }
    #else
    private struct Bar: UIViewRepresentable {
        func makeUIView(context: Context) -> UIView { BarView() }
        func updateUIView(_ view: UIView, context: Context) {}
    }
    #endif

    /// Still image of the bar for `ImageRenderer`, which cannot draw platform views.
    static func still(at date: Date = .now) -> some View {
        let elapsed = date.timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(TOTP.period - elapsed <= 5 ? Color.red : Color.accentColor)
                    .frame(width: geo.size.width * elapsed / TOTP.period)
            }
        }
        .frame(height: 5)
    }
}

private final class BarView: PlatformView {
    private let track = CALayer(), fill = CALayer()
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        #if os(macOS)
        wantsLayer = true
        let root = layer!
        #else
        let root = layer
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: BarView, _) in self.restart() }
        // Back from the background: the timer fired late or CA dropped the animation.
        NotificationCenter.default.addObserver(self, selector: #selector(restartNow), name: UIApplication.willEnterForegroundNotification, object: nil)
        #endif
        fill.anchorPoint = .zero
        root.addSublayer(track)
        root.addSublayer(fill)
    }
    required init?(coder: NSCoder) { fatalError() }

    #if os(macOS)
    override func layout() { super.layout(); restart() }
    override func viewDidMoveToWindow() { window == nil ? stop() : restart() }
    override func viewDidChangeEffectiveAppearance() { restart() }
    private var accent: PlatformColor { .controlAccentColor }
    private var trackColor: PlatformColor { .quaternaryLabelColor }
    private func resolving(_ body: () -> Void) { effectiveAppearance.performAsCurrentDrawingAppearance(body) }
    #else
    override func layoutSubviews() { super.layoutSubviews(); restart() }
    override func didMoveToWindow() { window == nil ? stop() : restart() }
    @objc private func restartNow() { restart() }
    override func tintColorDidChange() { restart() }
    private var accent: PlatformColor { tintColor }
    private var trackColor: PlatformColor { .systemFill }
    private func resolving(_ body: () -> Void) { traitCollection.performAsCurrent(body) }
    #endif

    private func stop() {
        timer?.invalidate()
        fill.removeAllAnimations()
    }

    /// Draws the bar for now and animates it linearly to the next change: red at 25 s, empty at 30 s.
    private func restart() {
        stop()
        guard window != nil, bounds.width > 0 else { return }
        let elapsed = Date().timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
        let red = TOTP.period - elapsed <= 5
        let next = red ? TOTP.period : TOTP.period - 5 // elapsed time at the next change
        let w = bounds.width, h = bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        resolving {
            track.backgroundColor = trackColor.cgColor
            fill.backgroundColor = (red ? PlatformColor.systemRed : accent).cgColor
        }
        track.frame = bounds
        track.cornerRadius = h / 2
        fill.cornerRadius = h / 2
        fill.frame = CGRect(x: 0, y: 0, width: w * next / TOTP.period, height: h)
        CATransaction.commit()
        let grow = CABasicAnimation(keyPath: "bounds.size.width")
        grow.fromValue = w * elapsed / TOTP.period
        grow.toValue = w * next / TOTP.period
        grow.duration = next - elapsed
        fill.add(grow, forKey: "grow")
        // +10 ms so the next run is past the boundary, not just before it.
        timer = Timer.scheduledTimer(withTimeInterval: next - elapsed + 0.01, repeats: false) { [weak self] _ in self?.restart() }
    }
}
