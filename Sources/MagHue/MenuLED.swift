import AppKit
import MagHueCore

// Leave the plug as a system-tinted template. Only the LED is in full colour.
final class MenuLED: NSView {
    var state = MagSafeLED.Color.off {
        didSet { if oldValue != state { needsDisplay = true } }
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        Self.paint(state, at: NSPoint(x: bounds.midX, y: bounds.midY))
    }
    static func paint(_ state: MagSafeLED.Color, at center: NSPoint) {
        let color: NSColor
        switch state {
        case .green: color = NSColor(srgbRed: 0.08, green: 0.87, blue: 0.33, alpha: 1)
        case .amber: color = NSColor(srgbRed: 1, green: 0.56, blue: 0.025, alpha: 1)
        default: return
        }
        let oval = NSBezierPath(ovalIn: NSRect(x:center.x-2.5, y:center.y-2.5, width:5, height:5))
        color.setFill()
        oval.fill()
        NSColor.black.withAlphaComponent(0.38).setStroke()
        oval.lineWidth = 0.5
        oval.stroke()
    }
    static func resolve(_ action: MagSafeLED.Color?, base: MagSafeLED.Color, battery: BatteryState?) -> MagSafeLED.Color {
        guard battery?.onACPower == true else { return .off }
        let color = action ?? base
        if color == .system { return battery?.isCharged == true ? .green : .amber }
        return color
    }
}
