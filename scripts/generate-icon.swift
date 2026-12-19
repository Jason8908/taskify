#!/usr/bin/env swift
// Generates the 1024x1024 master macOS app icon for Taskify ("Rising T").
// Run from the repository root: swift scripts/generate-icon.swift
import AppKit
import SwiftUI
import UniformTypeIdentifiers

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppBundle/AppIcon-1024.png"
let outputURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

func rgb(_ hex: Int, alpha: CGFloat = 1) -> CGColor {
    func channel(_ shift: Int) -> CGFloat { CGFloat((hex >> shift) & 255) / 255 }
    return CGColor(srgbRed: channel(16), green: channel(8), blue: channel(0), alpha: alpha)
}

let ink = rgb(0x171719)
let charcoal = rgb(0x292826)
let ivory = rgb(0xF4F1EA)
let bounds = CGRect(x: 100, y: 100, width: 824, height: 824)
let tile = RoundedRectangle(cornerRadius: 185.4, style: .continuous).path(in: bounds).cgPath

let context = CGContext(
    data: nil,
    width: 1024,
    height: 1024,
    bitsPerComponent: 8,
    bytesPerRow: 1024 * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
context.translateBy(x: 0, y: 1024)
context.scaleBy(x: 1, y: -1)

context.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: rgb(0, alpha: 0.22))
context.beginTransparencyLayer(auxiliaryInfo: nil)
context.addPath(tile)
context.clip()

context.setFillColor(ink)
context.fill(bounds)

// Rising T: edge-to-edge inclined ivory crossbeam dividing charcoal and obsidian planes.
context.setFillColor(ivory)
context.saveGState()
context.translateBy(x: bounds.minX, y: 448)
context.concatenate(CGAffineTransform(a: 1, b: -0.4, c: 0, d: 1, tx: 0, ty: 0))
context.setFillColor(charcoal)
context.fill(CGRect(x: 0, y: -400, width: bounds.width, height: 410))
// A 207px vertical span gives a 192px stroke at this incline, matching the stem.
context.setFillColor(ivory)
context.fill(CGRect(x: 0, y: 0, width: bounds.width, height: 207))
context.restoreGState()
context.fill(CGRect(x: 416, y: 384, width: 192, height: 540))

context.addPath(tile)
context.setLineWidth(2) // Clipped to 1px inside the silhouette for Dark Mode separation.
context.setStrokeColor(rgb(0xFFFFFF, alpha: 0.20))
context.strokePath()
context.endTransparencyLayer()

let image = context.makeImage()!
let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
)!
CGImageDestinationAddImage(destination, image, nil)
precondition(CGImageDestinationFinalize(destination), "Could not save \(outputURL.path)")
print(outputURL.path)
