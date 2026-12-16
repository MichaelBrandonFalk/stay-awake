import AppKit
let output = CommandLine.arguments[1]
let image = NSImage(size: NSSize(width: 1024, height: 1024))
image.lockFocus()
NSColor(calibratedRed: 0.08, green: 0.18, blue: 0.23, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 20, y: 20, width: 984, height: 984), xRadius: 220, yRadius: 220).fill()
NSColor(calibratedRed: 0.98, green: 0.75, blue: 0.29, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: 205, y: 200, width: 614, height: 614)).fill()
NSColor(calibratedRed: 0.08, green: 0.18, blue: 0.23, alpha: 1).setStroke()
let handle = NSBezierPath(ovalIn: NSRect(x: 610, y: 370, width: 140, height: 160)); handle.lineWidth = 38; handle.stroke()
NSColor.white.setFill()
NSBezierPath(roundedRect: NSRect(x: 300, y: 305, width: 350, height: 260), xRadius: 65, yRadius: 65).fill()
NSColor.white.setStroke()
let saucer = NSBezierPath(); saucer.move(to: NSPoint(x: 280, y: 275)); saucer.line(to: NSPoint(x: 680, y: 275)); saucer.lineWidth = 28; saucer.lineCapStyle = .round; saucer.stroke()
for x in [400.0, 500.0, 600.0] {
    let steam = NSBezierPath(); steam.move(to: NSPoint(x: x, y: 610)); steam.curve(to: NSPoint(x: x, y: 735), controlPoint1: NSPoint(x: x - 45, y: 660), controlPoint2: NSPoint(x: x + 45, y: 685)); steam.lineWidth = 22; steam.lineCapStyle = .round; steam.stroke()
}
image.unlockFocus()
let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
