// Draws the app icon as a 1024×1024 PNG: a dial turned to the top mark of its scale, dialed in.
//   swift scripts/make-icon.swift Daymark/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let side: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Flip to a top-left origin.
context.translateBy(x: 0, y: side)
context.scaleBy(x: 1, y: -1)

// Theme.blue behind a white dial.
let blue = CGColor(srgbRed: 0x1F / 255, green: 0x4F / 255, blue: 0xD1 / 255, alpha: 1)
context.setFillColor(blue)
context.fill(CGRect(x: 0, y: 0, width: side, height: side))

// The scale leaves the bottom open and reaches higher than the knob, so the knob sits low to look centred.
let centre = CGPoint(x: side / 2, y: side / 2 + 56)

/// The point `radius` from the centre, `degrees` clockwise from the top.
func point(_ degrees: CGFloat, _ radius: CGFloat) -> CGPoint {
    let angle = degrees * .pi / 180
    return CGPoint(x: centre.x + sin(angle) * radius, y: centre.y - cos(angle) * radius)
}

// The scale: 13 ticks over 270°, from lower left over the top to lower right. The top one is longer and bright.
context.setLineCap(.round)
for index in -6...6 {
    let degrees = CGFloat(index) * 22.5
    let isTop = index == 0
    context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: isTop ? 1 : 0.5))
    context.setLineWidth(isTop ? 34 : 26)
    context.move(to: point(degrees, 300))
    context.addLine(to: point(degrees, isTop ? 380 : 340))
    context.strokePath()
}

// The knob, its pointer turned to the top tick.
let knob: CGFloat = 236
context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
context.fillEllipse(in: CGRect(x: centre.x - knob, y: centre.y - knob, width: knob * 2, height: knob * 2))
context.setStrokeColor(blue)
context.setLineWidth(46)
context.move(to: point(0, knob * 0.28))
context.addLine(to: point(0, knob * 0.74))
context.strokePath()

let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
try png.write(to: output)
