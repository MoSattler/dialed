// Draws the app icon as a 1024×1024 PNG: a check made of seven day cells, one week.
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

// Theme.blue behind white cells.
context.setFillColor(CGColor(srgbRed: 0x1F / 255, green: 0x4F / 255, blue: 0xD1 / 255, alpha: 1))
context.fill(CGRect(x: 0, y: 0, width: side, height: side))

// Rounded square cells on a grid turned so the check's corner points down, tilted 6° to make the long arm steeper.
let cell: CGFloat = 104, gap: CGFloat = 16, radius: CGFloat = 24
let angle = -51 * CGFloat.pi / 180
let longArm = CGVector(dx: cos(angle) * (cell + gap), dy: sin(angle) * (cell + gap))
let shortArm = CGVector(dx: longArm.dy, dy: -longArm.dx)
// Two cells up the short arm, the corner, four up the long arm.
let grid: [(long: CGFloat, short: CGFloat)] = [(0, 2), (0, 1), (0, 0), (1, 0), (2, 0), (3, 0), (4, 0)]

func cellPath(_ position: (long: CGFloat, short: CGFloat), offset: CGPoint) -> CGPath {
    let x = offset.x + position.long * longArm.dx + position.short * shortArm.dx
    let y = offset.y + position.long * longArm.dy + position.short * shortArm.dy
    var transform = CGAffineTransform(translationX: x, y: y).rotated(by: angle)
    return CGPath(roundedRect: CGRect(x: -cell / 2, y: -cell / 2, width: cell, height: cell),
                  cornerWidth: radius, cornerHeight: radius, transform: &transform)
}

// Centre the check.
let bounds = grid.reduce(CGRect.null) { $0.union(cellPath($1, offset: .zero).boundingBoxOfPath) }
let offset = CGPoint(x: side / 2 - bounds.midX, y: side / 2 - bounds.midY)
context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
for position in grid {
    context.addPath(cellPath(position, offset: offset))
}
context.fillPath()

let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
try png.write(to: output)
