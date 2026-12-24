// Draws the picture behind the disk image window: swift installer/window.swift (run it from the project folder).
import AppKit

let width = 660.0, height = 480.0  // the window shows the top 420; the rest covers Finder's path bar
let row = 188.0, labels = 258.0...284.0, horizon = 322.0  // measured from the top, like Finder does

func color(_ hex: Int, _ alpha: Double = 1) -> NSColor {
    NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: alpha)
}

func disc(_ x: Double, _ y: Double, _ radius: Double) -> NSBezierPath {
    NSBezierPath(ovalIn: NSRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
}

func text(_ string: String, size: Double, weight: NSFont.Weight, color: NSColor, middle y: Double) {
    let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    line.draw(at: NSPoint(x: (width - line.size().width) / 2, y: y - line.size().height / 2))
}

func draw() {
    // During totality the sky is dark overhead and glows like a sunset all around the horizon.
    // Finder always writes the labels in black here, so the glow is brightest right behind them.
    let sky = horizon + 14
    NSGradient(colorsAndLocations: (color(0x0B0820), 0), (color(0x1A1440), 0.28), (color(0x46285F), 0.52), (color(0xA04F72), 0.66),
               (color(0xEB8C78), labels.lowerBound / sky), (color(0xF5A978), labels.upperBound / sky), (color(0xFFC978), 1))!
        .draw(in: NSRect(x: 0, y: 0, width: width, height: sky), angle: 90)

    var random = Stars(state: 11)
    for _ in 0..<46 {
        let x = random.next(width), y = random.next(150)
        color(0xFFFFFF, 0.15 + 0.5 * random.next(1) * (1 - y / 170)).setFill()
        disc(x, y, 0.4 + random.next(0.6)).fill()
    }

    // hills
    for (hex, base, rise, phase) in [(0x2A1738, horizon - 6, 9.0, 0.6), (0x120A1E, horizon + 14, 7.0, 2.4)] {
        let hill = NSBezierPath()
        hill.move(to: NSPoint(x: 0, y: height))
        for x in stride(from: 0.0, through: width, by: 4) {
            hill.line(to: NSPoint(x: x, y: base + rise * sin(x / 97 + phase) + rise * 0.5 * sin(x / 41 + phase * 3)))
        }
        hill.line(to: NSPoint(x: width, y: height))
        color(hex).setFill()
        hill.fill()
    }

    // The way to Applications: an eclipse, from the first touch to totality.
    for step in 0..<5 {
        let cover = Double(step) / 4, x = 264 + Double(step) * 31, radius = 10.0
        if cover == 1 {
            NSGradient(colorsAndLocations: (color(0xFFE9B8, 0.9), 0), (color(0xFFB066, 0.35), 0.35), (color(0xFF8A5C, 0), 1))!
                .draw(fromCenter: NSPoint(x: x, y: row), radius: radius * 0.95, toCenter: NSPoint(x: x, y: row), radius: radius * 2.1, options: [])
            color(0x120C2C).setFill()
            disc(x, row, radius).fill()
            color(0xFFF6DF).setStroke()
            let rim = disc(x, row, radius)
            rim.lineWidth = 1.4
            rim.stroke()
        } else {
            NSGraphicsContext.saveGraphicsState()
            let sky = NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height))
            sky.append(disc(x + radius * 2.1 * (1 - cover), row - radius * 0.7 * (1 - cover), radius))
            sky.windingRule = .evenOdd
            sky.addClip()
            color(0xFFE3A3).setFill()
            disc(x, row, radius).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    text("Drag Totality to Applications", size: 22, weight: .semibold, color: color(0xFFFFFF), middle: 62)
    text("macOS blocks the first launch. Allow it in System Settings › Privacy & Security.", size: 12, weight: .regular, color: color(0xD9CDE8), middle: 380)
}

/// The same stars every time.
struct Stars {
    var state: UInt64
    mutating func next(_ limit: Double) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 40) / Double(1 << 24) * limit
    }
}

for scale in [1, 2] {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width) * scale, pixelsHigh: Int(height) * scale, bitsPerSample: 8,
                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    image.size = NSSize(width: width, height: height)
    let page = NSGraphicsContext(bitmapImageRep: image)!
    page.cgContext.translateBy(x: 0, y: height)
    page.cgContext.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: page.cgContext, flipped: true)
    draw()
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "installer/window\(scale == 1 ? "" : "@2x").png"))
}
