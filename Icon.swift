import AppKit
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for base in [16,32,128,256,512] {
    for scale in 1...2 {
        let size = base * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let k = CGFloat(size)/1024.0
        NSGraphicsContext.current!.cgContext.scaleBy(x:k,y:k)
        func color(_ rgb: Int) -> NSColor {
            NSColor(srgbRed:CGFloat(rgb >> 16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
        }
        func rect(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double) -> NSBezierPath {
            NSBezierPath(roundedRect: NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
        }
        let background = rect(84,84,856,856,202)
        NSGradient(colors:[color(0x132146),color(0x165e91),color(0x20cdbb)])!.draw(in:background, angle:54)
        let rear = rect(348,418,454,310,56)
        color(0x88fff0).setStroke()
        rear.lineWidth = 46
        rear.stroke()
        let front = rect(209,270,508,360,74)
        NSGradient(colors:[color(0x2747ac),color(0x32d5e7)])!.draw(in:front,angle:50)
        NSColor.white.setStroke()
        front.lineWidth = 50
        front.stroke()
        NSColor.white.setFill()
        rect(381,332,164,30,15).fill()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
}
