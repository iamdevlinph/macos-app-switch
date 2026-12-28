import AppKit

@MainActor
enum MenuBarIcon {
    // A monochrome version of the two overlapping tiles in AppIcon.svg.
    // Cut out the Option symbol so the menu bar supplies both colors.
    static let normal: NSImage = {
        let image = NSImage(size: NSSize(width: 19, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.setStrokeColor(gray: 0, alpha: 1)
            context.setFillColor(gray: 0, alpha: 1)
            context.setLineCap(.round)
            context.setLineJoin(.round)

            context.setLineWidth(1.65)
            context.move(to: CGPoint(x: 5, y: 16.25))
            context.addLine(to: CGPoint(x: 14, y: 16.25))
            context.addCurve(to: CGPoint(x: 17.25, y: 13),
                             control1: CGPoint(x: 16.15, y: 16.25),
                             control2: CGPoint(x: 17.25, y: 15.15))
            context.addLine(to: CGPoint(x: 17.25, y: 5))
            context.strokePath()

            let tile = CGRect(x: 1, y: 1, width: 14, height: 13)
            context.addPath(CGPath(roundedRect: tile, cornerWidth: 3.2, cornerHeight: 3.2, transform: nil))
            context.fillPath()
            context.setBlendMode(.clear)
            context.setLineWidth(1.6)
            context.move(to: CGPoint(x: 3.85, y: 10.25))
            context.addLine(to: CGPoint(x: 6.25, y: 10.25))
            context.addLine(to: CGPoint(x: 9.75, y: 4.75))
            context.addLine(to: CGPoint(x: 12.15, y: 4.75))
            context.move(to: CGPoint(x: 10, y: 10.25))
            context.addLine(to: CGPoint(x: 12.15, y: 10.25))
            context.strokePath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "QuickSwitch"
        return image
    }()

    static let warning = NSImage(systemSymbolName: "exclamationmark.triangle",
                                 accessibilityDescription: "QuickSwitch needs attention") ?? normal
    static let paused = NSImage(systemSymbolName: "pause.circle",
                                accessibilityDescription: "QuickSwitch shortcuts paused") ?? normal
}
