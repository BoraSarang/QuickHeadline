#!/usr/bin/env swift
// Generates the app icon set and menu bar template from vector drawing.
// Usage: swift Scripts/make-icons.swift
import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Resources/Assets.xcassets")
let appIconDir = assets.appendingPathComponent("AppIcon.appiconset")
let menuBarDir = assets.appendingPathComponent("MenuBarIcon.imageset")

func render(size: CGFloat, draw: (CGContext, CGRect) -> Void) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    if let context = NSGraphicsContext.current?.cgContext {
        draw(context, CGRect(x: 0, y: 0, width: size, height: size))
    }
    image.unlockFocus()
    return image
}

func pngData(_ image: NSImage, pixels: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: pixels, height: pixels)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let rect = NSRect(x: 0, y: 0, width: CGFloat(pixels), height: CGFloat(pixels))
    image.draw(in: rect, from: .zero, operation: .copy, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

func appIconMaster() -> NSImage {
    render(size: 1024) { context, rect in
        let inset: CGFloat = 62
        let frame = rect.insetBy(dx: inset, dy: inset)
        let radius: CGFloat = 218
        let path = CGPath(
            roundedRect: frame,
            cornerWidth: radius,
            cornerHeight: radius,
            transform: nil
        )

        context.saveGState()
        context.addPath(path)
        context.clip()

        let colors = [
            CGColor(red: 1.00, green: 0.42, blue: 0.35, alpha: 1),
            CGColor(red: 0.95, green: 0.24, blue: 0.22, alpha: 1),
            CGColor(red: 0.78, green: 0.13, blue: 0.14, alpha: 1)
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1]) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: frame.minX, y: frame.maxY),
                end: CGPoint(x: frame.maxX, y: frame.minY),
                options: []
            )
        }

        // Warm light wash in the upper-left.
        let glowColors = [
            CGColor(red: 1, green: 0.86, blue: 0.76, alpha: 0.42),
            CGColor(red: 1, green: 0.86, blue: 0.76, alpha: 0)
        ] as CFArray
        if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0, 1]) {
            context.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: frame.minX + 260, y: frame.maxY - 240),
                startRadius: 0,
                endCenter: CGPoint(x: frame.minX + 260, y: frame.maxY - 240),
                endRadius: 460,
                options: []
            )
        }
        context.restoreGState()

        // Inner hairline.
        context.saveGState()
        context.addPath(CGPath(
            roundedRect: frame.insetBy(dx: 2.5, dy: 2.5),
            cornerWidth: radius - 2,
            cornerHeight: radius - 2,
            transform: nil
        ))
        context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.20))
        context.setLineWidth(4)
        context.strokePath()
        context.restoreGState()

        // あ
        let font = NSFont(name: "HiraginoSans-W6", size: 470)
            ?? NSFont.systemFont(ofSize: 470, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph
        ]
        let text = NSAttributedString(string: "あ", attributes: attributes)
        let textSize = text.size()
        let textRect = NSRect(
            x: frame.midX - textSize.width / 2,
            y: frame.midY - textSize.height / 2 + 8,
            width: textSize.width,
            height: textSize.height
        )
        text.draw(in: textRect)
    }
}

func menuBarTemplate() -> NSImage {
    render(size: 36) { context, rect in
        let font = NSFont(name: "HiraginoSans-W6", size: 27)
            ?? NSFont.systemFont(ofSize: 27, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black,
            .paragraphStyle: paragraph
        ]
        let text = NSAttributedString(string: "あ", attributes: attributes)
        let size = text.size()
        text.draw(in: NSRect(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2 + 1,
            width: size.width,
            height: size.height
        ))
    }
}

try FileManager.default.createDirectory(at: appIconDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: menuBarDir, withIntermediateDirectories: true)

let master = appIconMaster()
let slots: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]
for (name, pixels) in slots {
    guard let data = pngData(master, pixels: pixels) else {
        fatalError("failed to render \(name)")
    }
    try data.write(to: appIconDir.appendingPathComponent(name))
    print("wrote \(name) \(pixels)px")
}

let menuBar = menuBarTemplate()
for (name, pixels) in [("menubar.png", 18), ("menubar@2x.png", 36)] {
    guard let data = pngData(menuBar, pixels: pixels) else {
        fatalError("failed to render \(name)")
    }
    try data.write(to: menuBarDir.appendingPathComponent(name))
    print("wrote \(name) \(pixels)px")
}

// Template rendering so macOS tints it automatically in light/dark menu bars.
let menuContents: [String: Any] = [
    "images": [
        ["filename": "menubar.png", "idiom": "mac", "scale": "1x"],
        ["filename": "menubar@2x.png", "idiom": "mac", "scale": "2x"]
    ],
    "info": ["author": "xcode", "version": 1],
    "properties": ["template-rendering-intent": "template"]
]
let menuData = try JSONSerialization.data(withJSONObject: menuContents, options: [.prettyPrinted, .sortedKeys])
try menuData.write(to: menuBarDir.appendingPathComponent("Contents.json"))

let accentContents: [String: Any] = [
    "colors": [
        [
            "color": [
                "color-space": "srgb",
                "components": [
                    "alpha": "1.000",
                    "blue": "0x3D",
                    "green": "0x45",
                    "red": "0xF2"
                ]
            ],
            "idiom": "universal"
        ]
    ],
    "info": ["author": "xcode", "version": 1]
]
let accentData = try JSONSerialization.data(withJSONObject: accentContents, options: [.prettyPrinted, .sortedKeys])
try accentData.write(to: assets.appendingPathComponent("AccentColor.colorset/Contents.json"))
print("icons done")
