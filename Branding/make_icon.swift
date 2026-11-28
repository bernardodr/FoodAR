import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, a])!
}
func white(_ a: CGFloat) -> CGColor { CGColor(colorSpace: cs, components: [1, 1, 1, a])! }
func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locations)!
}

let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setShouldAntialias(true)
let full = CGRect(x: 0, y: 0, width: S, height: S)

// 1. Background: deep forest gradient + soft sage glow (top) + faint warm oat glow (bottom).
ctx.drawLinearGradient(gradient([rgb(0x4A684F), rgb(0x2E4733), rgb(0x1A2C1E)], [0, 0.55, 1]),
                       start: CGPoint(x: S * 0.2, y: S), end: CGPoint(x: S * 0.8, y: 0),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.drawRadialGradient(gradient([rgb(0xB2CFAA, 0.45), rgb(0xB2CFAA, 0)], [0, 1]),
                       startCenter: CGPoint(x: S * 0.5, y: S * 0.86), startRadius: 0,
                       endCenter: CGPoint(x: S * 0.5, y: S * 0.86), endRadius: S * 0.62, options: [])
ctx.drawRadialGradient(gradient([rgb(0xC6A786, 0.22), rgb(0xC6A786, 0)], [0, 1]),
                       startCenter: CGPoint(x: S * 0.5, y: S * 0.12), startRadius: 0,
                       endCenter: CGPoint(x: S * 0.5, y: S * 0.12), endRadius: S * 0.5, options: [])

let c = CGPoint(x: S / 2, y: S / 2 - 8)
let outerR: CGFloat = 292
let innerR: CGFloat = 200
func circle(_ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil) }

// 2. Soft drop shadow under the glass plate.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 70, color: CGColor(colorSpace: cs, components: [0, 0.05, 0, 0.55])!)
ctx.addPath(circle(outerR)); ctx.setFillColor(white(0.10)); ctx.fillPath()
ctx.restoreGState()

// 3. Frosted glass plate body: lighter at the top, clearer at the bottom.
ctx.saveGState()
ctx.addPath(circle(outerR)); ctx.clip()
ctx.drawLinearGradient(gradient([white(0.34), white(0.16), white(0.08)], [0, 0.55, 1]),
                       start: CGPoint(x: c.x - 120, y: c.y + outerR), end: CGPoint(x: c.x + 80, y: c.y - outerR), options: [])
// Inner well: slightly deeper glass with a soft top shade for depth.
ctx.addPath(circle(innerR)); ctx.clip()
ctx.drawLinearGradient(gradient([rgb(0x0E1A10, 0.22), rgb(0x0E1A10, 0.04)], [0, 1]),
                       start: CGPoint(x: c.x, y: c.y + innerR), end: CGPoint(x: c.x, y: c.y - innerR), options: [])
ctx.restoreGState()

// 4. Rim highlights: bright on top, fading to the bottom (outer rim and well edge).
func strokeGradient(_ path: CGPath, width: CGFloat, top: CGFloat, bottom: CGFloat, r: CGFloat) {
    ctx.saveGState()
    ctx.addPath(path); ctx.setLineWidth(width); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(gradient([white(top), white(bottom)], [0, 1]),
                           start: CGPoint(x: c.x - r * 0.4, y: c.y + r), end: CGPoint(x: c.x + r * 0.3, y: c.y - r), options: [])
    ctx.restoreGState()
}
strokeGradient(circle(outerR - 3), width: 6, top: 0.95, bottom: 0.18, r: outerR)
strokeGradient(circle(innerR), width: 3.5, top: 0.15, bottom: 0.55, r: innerR)

// 5. Specular glint on the upper-left rim.
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 18, color: white(0.9))
ctx.setStrokeColor(white(0.85)); ctx.setLineWidth(12); ctx.setLineCap(.round)
ctx.addArc(center: c, radius: outerR - 26, startAngle: .pi * 0.62, endAngle: .pi * 0.86, clockwise: false)
ctx.strokePath()
ctx.restoreGState()

// 6. Cinnamon bun (kanelbulle, top view): golden bun body, cinnamon swirl, glaze highlight.
let bunR: CGFloat = 150
let bun = circle(bunR)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: CGColor(colorSpace: cs, components: [0.12, 0.06, 0.02, 0.5])!)
ctx.addPath(bun); ctx.setFillColor(rgb(0xC48D57)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(bun); ctx.clip()
ctx.drawRadialGradient(gradient([rgb(0xF0CB92), rgb(0xD9A468), rgb(0xA8713F)], [0, 0.6, 1]),
                       startCenter: CGPoint(x: c.x - 30, y: c.y + 40), startRadius: 0,
                       endCenter: c, endRadius: bunR, options: [.drawsAfterEndLocation])
// Cinnamon swirl lines.
let swirl = CGMutablePath()
let turns: CGFloat = 2.15, r0: CGFloat = 6, r1: CGFloat = 138
let steps = 400
for i in 0...steps {
    let t = CGFloat(i) / CGFloat(steps)
    let angle = t * turns * 2 * .pi + .pi * 0.3
    let r = r0 + (r1 - r0) * t
    let p = CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle))
    if i == 0 { swirl.move(to: p) } else { swirl.addLine(to: p) }
}
ctx.addPath(swirl); ctx.setLineWidth(17); ctx.setLineCap(.round); ctx.setLineJoin(.round)
ctx.setStrokeColor(rgb(0x6E4021, 0.85)); ctx.strokePath()
// Soft glaze sheen, top-left.
ctx.drawRadialGradient(gradient([white(0.42), white(0)], [0, 1]),
                       startCenter: CGPoint(x: c.x - 55, y: c.y + 60), startRadius: 0,
                       endCenter: CGPoint(x: c.x - 55, y: c.y + 60), endRadius: 110, options: [])
ctx.restoreGState()
// Bun edge.
ctx.addPath(bun); ctx.setLineWidth(3); ctx.setStrokeColor(rgb(0x8C5A30, 0.6)); ctx.strokePath()

// 7. AR viewfinder corners in cream.
let inset: CGFloat = 176, arm: CGFloat = 118, lw: CGFloat = 26
let corners = [(inset, inset, 1.0, 1.0), (S - inset, inset, -1.0, 1.0), (inset, S - inset, 1.0, -1.0), (S - inset, S - inset, -1.0, -1.0)]
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 12, color: CGColor(colorSpace: cs, components: [0, 0, 0, 0.25])!)
ctx.setStrokeColor(rgb(0xF6F4EC, 0.96)); ctx.setLineWidth(lw); ctx.setLineCap(.round); ctx.setLineJoin(.round)
for (x, y, dx, dy) in corners {
    ctx.move(to: CGPoint(x: x, y: y + CGFloat(dy) * arm))
    ctx.addLine(to: CGPoint(x: x, y: y))
    ctx.addLine(to: CGPoint(x: x + CGFloat(dx) * arm, y: y))
}
ctx.strokePath()
ctx.restoreGState()

// Export 1024 + downscaled sizes.
let image = ctx.makeImage()!
func write(_ img: CGImage, _ path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
}
func scaled(_ size: Int) -> CGImage {
    let small = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    small.interpolationQuality = .high
    small.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return small.makeImage()!
}
let out = CommandLine.arguments[1]
write(scaled(1024), "\(out)/AppIcon-1024.png")
for (name, size) in [("AppIcon60x60@2x", 120), ("AppIcon60x60@3x", 180), ("AppIcon40x40@2x", 80), ("AppIcon40x40@3x", 120)] {
    write(scaled(size), "\(out)/\(name).png")
}
print("icon ok")
