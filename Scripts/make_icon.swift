import AppKit
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let s: CGFloat = 1024
let img = NSImage(size: NSSize(width: s, height: s))
img.lockFocus()
let rect = NSRect(x: 40, y: 40, width: s - 80, height: s - 80)
let path = NSBezierPath(roundedRect: rect, xRadius: 220, yRadius: 220)
NSGradient(colors: [NSColor(red: 0.04, green: 0.35, blue: 0.25, alpha: 1), NSColor(red: 0.02, green: 0.18, blue: 0.14, alpha: 1)])!.draw(in: path, angle: -90)
let para = NSMutableParagraphStyle(); para.alignment = .center
let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 420), .foregroundColor: NSColor(red: 0.95, green: 0.85, blue: 0.5, alpha: 1), .paragraphStyle: para]
NSAttributedString(string: "الله", attributes: attrs).draw(in: NSRect(x: 0, y: 330, width: s, height: 500))
for i in 0..<11 {   // little bead row
    let x = 170 + CGFloat(i) * 68
    NSColor(white: 1, alpha: 0.75).setFill()
    NSBezierPath(ovalIn: NSRect(x: x, y: 190, width: 40, height: 40)).fill()
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
