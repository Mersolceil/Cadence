import AppKit
let image = NSImage(size:NSSize(width:1024,height:1024))
image.lockFocus()
let tile = NSBezierPath(roundedRect:NSRect(x:66,y:66,width:892,height:892),xRadius:204,yRadius:204)
NSGradient(starting:NSColor(srgbRed:0.39,green:0.29,blue:0.98,alpha:1),ending:NSColor(srgbRed:0.08,green:0.10,blue:0.30,alpha:1))!.draw(in:tile,angle:-55)
for (index,h) in [136,306,508,368,200,338,148].enumerated() {
    let rect = NSRect(x:229+83*index,y:512-h/2,width:68,height:h)
    (index < 4 ? NSColor.white : NSColor(srgbRed:0.40,green:0.90,blue:0.90,alpha:1)).setFill()
    NSBezierPath(roundedRect:rect,xRadius:34,yRadius:34).fill()
}
image.unlockFocus()
let rep = NSBitmapImageRep(data:image.tiffRepresentation!)!
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
