// Draws the picture behind the disk image window: swift installer/window.swift (run it from the project folder).
import AppKit

let width = 660.0, height = 480.0  // the window shows the top 420; the rest covers Finder's path bar
let labels = 258.0...284.0, horizon = 322.0  // measured from the top, like Finder does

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

/// Fine stars, thinning out toward the glow and keeping clear of the title and the trail.
func drawStars() {
    var random = Stars(state: 23)
    for _ in 0..<150 {
        let x = random.next(width), y = pow(random.next(1), 1.4) * 205, size = pow(random.next(1), 5), shine = random.next(1)
        let title = abs(x - width / 2) < 160 && abs(y - 62) < 24, trail = abs(x - width / 2) < 112 && y > 135
        if title || trail { continue }
        let alpha = (0.18 + 0.6 * shine) * (1 - y / 215)
        if size > 0.45 {
            NSGradient(colorsAndLocations: (color(0xDCD3FF, alpha * 0.5), 0), (color(0xDCD3FF, alpha * 0.12), 0.4), (color(0xDCD3FF, 0), 1))!
                .draw(fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: 5.5, options: [])
        }
        color(0xFFFFFF, alpha).setFill()
        disc(x, y, 0.35 + 0.75 * size).fill()
    }
}

/// The way to Applications: a dashed trail that loops once, and the pointer that left it.
func drawTrail() {
    typealias P = (x: Double, y: Double)
    let curves: [[P]] = [[(220, 200), (268, 222), (341, 214), (341, 176)], [(341, 176), (341, 148), (303, 148), (303, 176)],
                         [(303, 176), (303, 212), (372, 214), (418, 184)]]
    var points: [P] = []
    for c in curves {
        for step in 0..<400 {
            let t = Double(step) / 400, u = 1 - t
            let k = [u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t]
            points.append((zip(k, c).reduce(0) { $0 + $1.0 * $1.1.x }, zip(k, c).reduce(0) { $0 + $1.0 * $1.1.y }))
        }
    }
    var lengths = [0.0]
    for i in 1..<points.count { lengths.append(lengths[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)) }

    let total = lengths.last! - 5, count = 27.0, step = total / count  // whole dashes, so none is cut off
    for dash in 0..<Int(count) {
        let from = Double(dash) * step, part = points.indices.filter { lengths[$0] >= from && lengths[$0] <= from + step * 0.48 }
        let path = NSBezierPath()
        path.move(to: NSPoint(x: points[part[0]].x, y: points[part[0]].y))
        part.dropFirst().forEach { path.line(to: NSPoint(x: points[$0].x, y: points[$0].y)) }
        path.lineWidth = 1.6
        path.lineCapStyle = .round
        color(0xFFFFFF, 0.14 + 0.56 * Double(dash) / (count - 1)).setStroke()
        path.stroke()
    }

    let tip = (x: 419.0, y: 180.0), size = 0.82
    let pointer = NSBezierPath()
    pointer.move(to: NSPoint(x: tip.x, y: tip.y))
    for (x, y) in [(6.2, 19.0), (9.8, 10.6), (18.4, 7.2)] { pointer.line(to: NSPoint(x: tip.x + x * size, y: tip.y + y * size)) }
    pointer.close()
    pointer.lineJoinStyle = .round
    let page = NSGraphicsContext.current!.cgContext
    page.saveGState()
    page.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: color(0x0B0820, 0.5).cgColor)
    pointer.lineWidth = 5
    color(0xFFFFFF).setStroke()
    pointer.stroke()
    page.restoreGState()
    pointer.lineWidth = 2.4
    color(0x2FD3C2).set()
    pointer.stroke()
    pointer.fill()
}

func draw() {
    // During totality the sky is dark overhead and glows like a sunset all around the horizon.
    // Finder always writes the labels in black here, so the glow is brightest right behind them.
    let sky = horizon + 14
    NSGradient(colorsAndLocations: (color(0x0A0818), 0), (color(0x15112F), 0.26), (color(0x33224F), 0.48), (color(0x6E4168), 0.62),
               (color(0xB97580), 0.71), (color(0xDC9C8E), labels.lowerBound / sky), (color(0xEBB898), labels.upperBound / sky), (color(0xF6D3A6), 1))!
        .draw(in: NSRect(x: 0, y: 0, width: width, height: sky), angle: 90)

    drawStars()

    // one calm horizon, curved like the Earth's
    let radius = 2600.0
    color(0x0E0A1A).setFill()
    disc(width / 2, horizon - 12 + radius, radius).fill()

    drawTrail()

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
