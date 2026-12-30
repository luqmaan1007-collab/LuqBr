import AppKit
import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let entries: [(String, Int)] = [("icon_16x16.png",16),("icon_16x16@2x.png",32),("icon_32x32.png",32),("icon_32x32@2x.png",64),("icon_128x128.png",128),("icon_128x128@2x.png",256),("icon_256x256.png",256),("icon_256x256@2x.png",512),("icon_512x512.png",512),("icon_512x512@2x.png",1024)]
let grid = 64
let base = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: grid, pixelsHigh: grid, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
func pixel(_ x: Int, _ y: Int, _ color: NSColor) {
    base.setColor(color, atX: x, y: grid - 1 - y)
}
let black = NSColor(calibratedWhite: 0.015, alpha: 1)
let shadow = NSColor(calibratedWhite: 0.16, alpha: 1)
let shade = NSColor(calibratedWhite: 0.48, alpha: 1)
let white = NSColor(calibratedWhite: 1, alpha: 1)
for y in 0..<grid {
    for x in 0..<grid {
        pixel(x,y,black)
    }
}
for y in 12..<51 {
    for x in 20..<27 {
        pixel(x+2,y+2,shadow)
    }
}
for y in 12..<44 {
    for x in 19..<26 {
        pixel(x,y,white)
    }
}
for y in 38..<45 {
    for x in 19..<48 {
        pixel(x,y,white)
    }
}
for y in 44..<51 {
    for x in 19..<42 {
        pixel(x,y,shade)
    }
}
for y in 12..<19 {
    for x in 26..<29 {
        pixel(x,y,shade)
    }
}
for y in 38..<42 {
    for x in 43..<48 {
        pixel(x,y,shade)
    }
}
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for (name,size) in entries {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep:bitmap)!
    context.imageInterpolation = .none
    NSGraphicsContext.current = context
    NSGraphicsContext.current?.cgContext.interpolationQuality = .none
    let image = NSImage(size:NSSize(width:grid,height:grid))
    image.addRepresentation(base)
    image.draw(in:NSRect(x:0,y:0,width:size,height:size),from:.zero,operation:.copy,fraction:1)
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name))
}
