// Draws the app icon as a 1024×1024 PNG: the Today card's gauge doing really well, every zone in Locked in's
// blue and the needle on Locked in.
//   swift scripts/make-icon.swift Dialed/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let side: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Flip to a top-left origin.
context.translateBy(x: 0, y: side)
context.scaleBy(x: 1, y: -1)

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

// Theme.ink, the Today card's background.
context.setFillColor(color(0x0E1A2B))
context.fill(CGRect(x: 0, y: 0, width: side, height: side))

// The gauge is a half circle open at the bottom, so its centre sits low to look centred.
let centre = CGPoint(x: side / 2, y: 676)

/// The angle `degrees` clockwise from the top, as the context measures it: from the x-axis towards y,
/// which points down.
func angle(_ degrees: CGFloat) -> CGFloat { (degrees - 90) * .pi / 180 }

/// The point `radius` from the centre, `degrees` clockwise from the top.
func point(_ degrees: CGFloat, _ radius: CGFloat) -> CGPoint {
    CGPoint(x: centre.x + cos(angle(degrees)) * radius, y: centre.y + sin(angle(degrees)) * radius)
}

// Building up, Dialed in and Locked in as thirds from left over the top to right, as on the Today card, with
// small gaps between them. All three in Theme.blueOnDark.
let gap: CGFloat = 3.5
context.setStrokeColor(color(0x7FA2FF))
context.setLineWidth(112)
for (from, to) in [(-90, -30), (-30, 30), (30, 90)] as [(CGFloat, CGFloat)] {
    let start = from == -90 ? from : from + gap
    let end = to == 90 ? to : to - gap
    context.addArc(center: centre, radius: 326, startAngle: angle(start), endAngle: angle(end), clockwise: false)
    context.strokePath()
}

// The needle in the middle of Locked in, where the Today card puts it.
context.setStrokeColor(color(0xFFFFFF))
context.setLineWidth(40)
context.setLineCap(.round)
context.move(to: centre)
context.addLine(to: point(60, 222))
context.strokePath()
context.setFillColor(color(0xFFFFFF))
context.fillEllipse(in: CGRect(x: centre.x - 56, y: centre.y - 56, width: 112, height: 112))

let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
try png.write(to: output)
