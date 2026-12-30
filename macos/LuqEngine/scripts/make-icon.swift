import AppKit
import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let entries: [(String, Int)] = [("icon_16x16.png",16),("icon_16x16@2x.png",32),("icon_32x32.png",32),("icon_32x32@2x.png",64),("icon_128x128.png",128),("icon_128x128@2x.png",256),("icon_256x256.png",256),("icon_256x256@2x.png",512),("icon_512x512.png",512),("icon_512x512@2x.png",1024)]
let grid = 64
let base = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:grid,pixelsHigh:grid,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
func px(_ x:Int,_ y:Int,_ color:NSColor) {
    guard x >= 0 && x < grid && y >= 0 && y < grid else { return }
    base.setColor(color,atX:x,y:grid-1-y)
}
func rect(_ x:Int,_ y:Int,_ width:Int,_ height:Int,_ color:NSColor) {
    for yy in y..<(y+height) { for xx in x..<(x+width) { px(xx,yy,color) } }
}
let bg = NSColor(calibratedRed:0.035,green:0.055,blue:0.13,alpha:1)
let bgLight = NSColor(calibratedRed:0.08,green:0.12,blue:0.25,alpha:1)
let outline = NSColor(calibratedRed:0.015,green:0.025,blue:0.075,alpha:1)
let cyan = NSColor(calibratedRed:0.20,green:0.91,blue:0.94,alpha:1)
let blue = NSColor(calibratedRed:0.16,green:0.48,blue:0.96,alpha:1)
let blueShade = NSColor(calibratedRed:0.09,green:0.28,blue:0.68,alpha:1)
let violet = NSColor(calibratedRed:0.48,green:0.31,blue:0.98,alpha:1)
let violetShade = NSColor(calibratedRed:0.29,green:0.17,blue:0.70,alpha:1)
let white = NSColor(calibratedRed:0.88,green:0.97,blue:1,alpha:1)
let gold = NSColor(calibratedRed:1,green:0.72,blue:0.28,alpha:1)
rect(0,0,64,64,bg)
rect(5,5,54,54,bgLight)
rect(8,8,48,48,bg)
rect(12,12,40,40,bgLight)
rect(16,16,32,32,bg)
rect(19,19,26,26,outline)
rect(23,15,18,4,outline)
rect(19,19,26,4,outline)
rect(15,23,4,18,outline)
rect(45,23,4,18,outline)
rect(19,41,26,4,outline)
rect(23,45,18,4,outline)
rect(23,19,18,4,cyan)
rect(19,23,12,4,cyan)
rect(31,23,14,4,cyan)
rect(19,27,12,10,blue)
rect(31,27,14,10,violet)
rect(19,37,12,4,blueShade)
rect(31,37,14,4,violetShade)
rect(23,41,18,4,outline)
rect(25,27,4,4,white)
rect(21,29,12,4,blue)
rect(25,33,4,4,blueShade)
rect(35,29,4,4,gold)
rect(39,33,4,4,gold)
rect(35,37,4,2,violetShade)
rect(11,14,3,3,cyan)
rect(14,11,2,2,cyan)
rect(49,13,3,3,gold)
rect(52,10,2,2,gold)
rect(49,47,3,3,blue)
rect(12,48,3,3,violet)
rect(28,9,2,3,white)
rect(27,10,4,1,white)
try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
for (name,size) in entries {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let context=NSGraphicsContext(bitmapImageRep:bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=context
    context.imageInterpolation = .none
    context.cgContext.interpolationQuality = .none
    let image=NSImage(size:NSSize(width:grid,height:grid))
    image.addRepresentation(base)
    image.draw(in:NSRect(x:0,y:0,width:size,height:size),from:.zero,operation:.copy,fraction:1)
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name))
}
