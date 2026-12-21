import AppKit

let image = NSImage(size: NSSize(width: 1024, height: 1024))
image.lockFocus()
let path = NSBezierPath(
  roundedRect: NSRect(x: 88, y: 88, width: 848, height: 848), xRadius: 194, yRadius: 194)
NSGradient(
  starting: NSColor(srgbRed: 0.1, green: 0.76, blue: 0.62, alpha: 1),
  ending: NSColor(srgbRed: 0.01, green: 0.31, blue: 0.3, alpha: 1))!.draw(in: path, angle: -75)
let config = NSImage.SymbolConfiguration(pointSize: 440, weight: .medium).applying(
  .init(paletteColors: [.white]))
let mark = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!
  .withSymbolConfiguration(config)!
mark.draw(
  at: NSPoint(x: 512 - mark.size.width / 2, y: 512 - mark.size.height / 2), from: .zero,
  operation: .sourceOver, fraction: 1)
image.unlockFocus()
let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: "build/mark.png"))
