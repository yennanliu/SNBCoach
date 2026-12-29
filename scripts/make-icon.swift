// Draws the app icon. Usage: swift scripts/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit

let side = 1024
let context = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!
let gradient = CGGradient(
    colorsSpace: nil,
    colors: [CGColor(red: 0.02, green: 0.2, blue: 0.45, alpha: 1), CGColor(red: 0.1, green: 0.47, blue: 0.86, alpha: 1)] as CFArray,
    locations: nil
)!
context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: side), options: [])
context.setFillColor(CGColor(red: 0.95, green: 0.97, blue: 1, alpha: 1))
context.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 330), CGPoint(x: 1024, y: 130), CGPoint(x: 1024, y: 0)])
context.fillPath()

let yellow = CGColor(red: 1, green: 0.82, blue: 0.1, alpha: 1), red = CGColor(red: 0.9, green: 0.13, blue: 0.22, alpha: 1)
func bones(_ points: [(Int, Int)], _ color: CGColor) {
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setLineWidth(52)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
    context.strokePath()
    for point in points { context.fillEllipse(in: CGRect(x: point.0 - 44, y: point.1 - 44, width: 88, height: 88)) }
}
bones([(330, 560), (560, 680), (770, 610)], yellow)
bones([(560, 680), (470, 455)], yellow)
bones([(470, 455), (640, 375), (560, 235)], red)
context.setFillColor(yellow)
context.fillEllipse(in: CGRect(x: 545, y: 745, width: 150, height: 150))

let image = NSBitmapImageRep(cgImage: context.makeImage()!)
try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
