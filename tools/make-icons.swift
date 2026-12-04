// Draws the app icon and writes it for both apps:  swift tools/make-icons.swift
//   Resources/ios/Assets.xcassets/AppIcon.appiconset/icon-1024.png  (full square, iOS rounds it)
//   Resources/mac/AppIcon.icns                                      (rounded tile with margin and shadow)
//   Resources/mac/MenuIcon.png, MenuIcon@2x.png                     (key and ring only, template image for the menu bar)
//   extension/icons/icon{16,32,48,128}.png                          (rounded tile, no margin)
import AppKit

let blueTop = CGColor(srgbRed: 0.27, green: 0.63, blue: 1.0, alpha: 1)
let blueBottom = CGColor(srgbRed: 0.07, green: 0.31, blue: 0.86, alpha: 1)
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func context(_ size: Int) -> CGContext {
    CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// The artwork on a 1024 x 1024 square: a key whose bow sits inside a countdown ring.
/// Without `background` only key and ring are drawn, on transparency (the menu bar glyph).
func drawArt(_ c: CGContext, background: Bool = true) {
    if background {
        let gradient = CGGradient(colorsSpace: srgb, colors: [blueTop, blueBottom] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])
    }

    c.translateBy(x: 512, y: 512)
    c.rotate(by: .pi / 4)      // bow bottom left, bit top right
    c.scaleBy(x: 1.08, y: 1.08)
    c.translateBy(x: 55, y: 0) // centres ring and shaft together
    let bow = CGPoint(x: -190, y: 0)

    // Countdown ring around the bow, open where the shaft leaves: faint track, bright elapsed part.
    c.setLineWidth(34)
    c.setLineCap(.round)
    c.setStrokeColor(CGColor(gray: 1, alpha: 0.28))
    c.addArc(center: bow, radius: 218, startAngle: 0.5, endAngle: 2 * .pi - 0.5, clockwise: false)
    c.strokePath()
    c.setStrokeColor(CGColor(gray: 1, alpha: 0.95))
    c.addArc(center: bow, radius: 218, startAngle: 0.5, endAngle: 0.5 + (2 * .pi - 1) * 0.68, clockwise: false)
    c.strokePath()

    // The key: bow with hole, shaft, two teeth.
    let key = CGMutablePath()
    key.addEllipse(in: CGRect(x: bow.x - 140, y: -140, width: 280, height: 280))
    key.addRoundedRect(in: CGRect(x: -90, y: -37, width: 420, height: 74), cornerWidth: 37, cornerHeight: 37)
    key.addRoundedRect(in: CGRect(x: 168, y: -128, width: 58, height: 120), cornerWidth: 16, cornerHeight: 16)
    key.addRoundedRect(in: CGRect(x: 256, y: -104, width: 58, height: 96), cornerWidth: 16, cornerHeight: 16)
    if background { c.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(gray: 0, alpha: 0.22)) }
    c.setFillColor(CGColor(gray: 1, alpha: 1))
    c.addPath(key)
    c.fillPath(using: .winding)
    c.setShadow(offset: .zero, blur: 0, color: nil)
    // Hole of the bow, in the colour of the background behind it (punched out when there is none).
    if !background { c.setBlendMode(.clear) }
    c.setFillColor(CGColor(srgbRed: 0.17, green: 0.47, blue: 0.93, alpha: 1))
    c.fillEllipse(in: CGRect(x: bow.x - 62, y: -62, width: 124, height: 124))
}

func art() -> CGImage {
    let c = context(1024)
    drawArt(c)
    return c.makeImage()!
}

func png(_ image: CGImage, size: Int, to path: String) {
    let c = context(size)
    c.interpolationQuality = .high
    c.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

/// macOS tile: the art clipped to a rounded square of 824 pt inside 1024, with a soft shadow.
func macTile(_ art: CGImage) -> CGImage {
    let c = context(1024)
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.setShadow(offset: CGSize(width: 0, height: -12), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
    c.setFillColor(blueBottom)
    c.addPath(shape)
    c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(shape)
    c.clip()
    c.draw(art, in: tile)
    return c.makeImage()!
}

/// The art with rounded corners and no margin, for the browser toolbar.
func roundedTile(_ art: CGImage) -> CGImage {
    let c = context(1024)
    c.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 1024, height: 1024), cornerWidth: 230, cornerHeight: 230, transform: nil))
    c.clip()
    c.draw(art, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    return c.makeImage()!
}

/// Key and ring alone, enlarged to fill the square. macOS tints it (template image), so only alpha matters.
func menuGlyph() -> CGImage {
    let c = context(1024)
    c.translateBy(x: 512, y: 512)
    c.scaleBy(x: 1.36, y: 1.36)
    c.translateBy(x: -512 + 22, y: -512 + 22) // the glyph sits slightly bottom left of the centre
    drawArt(c, background: false)
    return c.makeImage()!
}

let image = art()
let browserIcon = roundedTile(image)
for size in [16, 32, 48, 128] { png(browserIcon, size: size, to: "extension/icons/icon\(size).png") }
let glyph = menuGlyph()
png(glyph, size: 18, to: "Resources/mac/MenuIcon.png")
png(glyph, size: 36, to: "Resources/mac/MenuIcon@2x.png")
png(glyph, size: 256, to: NSTemporaryDirectory() + "MenuIcon-preview.png")
let ios = "Resources/ios/Assets.xcassets/AppIcon.appiconset"
// iOS wants an opaque image; the gradient covers every pixel.
png(image, size: 1024, to: ios + "/icon-1024.png")

let iconset = NSTemporaryDirectory() + "AppIcon.iconset"
try? FileManager.default.removeItem(atPath: iconset)
try! FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)
let tile = macTile(image)
for points in [16, 32, 128, 256, 512] {
    png(tile, size: points, to: "\(iconset)/icon_\(points)x\(points).png")
    png(tile, size: points * 2, to: "\(iconset)/icon_\(points)x\(points)@2x.png")
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset, "-o", "Resources/mac/AppIcon.icns"]
try! iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "icons written" : "iconutil failed")
