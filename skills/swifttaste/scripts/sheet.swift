import AppKit

// sheet compose <out.png> <height> <image>[=label] ...   places screenshots side by side
// sheet blank <image>                                    exit 3 if the picture has almost no content

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func bitmap(_ path: String) -> NSBitmapImageRep {
    guard let data = FileManager.default.contents(atPath: path), let rep = NSBitmapImageRep(data: data) else { fail("Cannot read image: \(path)") }
    return rep
}

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.count == 2, arguments[0] == "blank" {
    // Look below the status bar only: a launching app shows one flat color there.
    let rep = bitmap(arguments[1])
    guard let first = rep.colorAt(x: rep.pixelsWide / 2, y: rep.pixelsHigh / 2)?.usingColorSpace(.deviceRGB) else { fail("Cannot read pixels") }
    var different = 0, total = 0
    for row in 0..<60 {
        for column in 0..<30 {
            let x = rep.pixelsWide * (2 * column + 1) / 60
            let y = rep.pixelsHigh / 10 + (rep.pixelsHigh * 17 / 20) * row / 60
            guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
            total += 1
            let distance = abs(color.redComponent - first.redComponent) + abs(color.greenComponent - first.greenComponent)
                + abs(color.blueComponent - first.blueComponent)
            if distance > 0.06 { different += 1 }
        }
    }
    exit(Double(different) / Double(max(total, 1)) < 0.005 ? 3 : 0)
}

guard arguments.count >= 4, arguments[0] == "compose", let height = Double(arguments[2]) else {
    fail("usage: sheet compose <out.png> <height> <image>[=label] ... | sheet blank <image>")
}
let items = arguments[3...].map { argument -> (rep: NSBitmapImageRep, label: String) in
    if FileManager.default.fileExists(atPath: argument) { return (bitmap(argument), "") }
    // Paths and labels may both contain "=", so split where the left side is a file.
    guard let split = argument.indices.first(where: {
        argument[$0] == "=" && FileManager.default.fileExists(atPath: String(argument[..<$0]))
    }) else { fail("Cannot read image: \(argument)") }
    return (bitmap(String(argument[..<split])), String(argument[argument.index(after: split)...]))
}
let gap = height * 0.03
let header = items.contains { !$0.label.isEmpty } ? height * 0.045 : 0
let widths = items.map { height * Double($0.rep.pixelsWide) / Double($0.rep.pixelsHigh) }
let size = NSSize(width: widths.reduce(gap) { $0 + $1 + gap }, height: height + 2 * gap + header)
guard let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                                    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
                                    bitsPerPixel: 0), let context = NSGraphicsContext(bitmapImageRep: canvas) else { fail("Cannot create image") }
NSGraphicsContext.current = context
context.imageInterpolation = .high
NSColor(white: 0.94, alpha: 1).setFill()
NSRect(origin: .zero, size: size).fill()
var x = gap
for (item, width) in zip(items, widths) {
    let frame = NSRect(x: x, y: gap, width: width, height: height)
    context.saveGraphicsState()
    // Tall phones have rounder corners than the nearly square displays of a folding phone or an iPad.
    let short = min(width, height), radius = short * (max(width, height) / short > 1.8 ? 0.12 : 0.06)
    NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius).addClip()
    item.rep.draw(in: frame)
    context.restoreGraphicsState()
    (item.label as NSString).draw(at: NSPoint(x: x + 4, y: gap + height + header * 0.3), withAttributes: [
        .font: NSFont.systemFont(ofSize: height * 0.024, weight: .semibold), .foregroundColor: NSColor(white: 0.1, alpha: 1),
    ])
    x += width + gap
}
guard let png = canvas.representation(using: .png, properties: [:]) else { fail("Cannot encode PNG") }
do { try png.write(to: URL(fileURLWithPath: arguments[1])) } catch { fail("Cannot write \(arguments[1]): \(error.localizedDescription)") }
