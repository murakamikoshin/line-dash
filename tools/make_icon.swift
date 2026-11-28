// Draws the 1024x1024 app icon: graph paper, a hand-drawn pencil road and a running stick figure.
// swift tools/make_icon.swift App/LineDash/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let c = NSGraphicsContext.current!.cgContext
c.translateBy(x: 0, y: S); c.scaleBy(x: 1, y: -1)   // y down like the game
func col(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
c.setFillColor(col(0xffffff)); c.fill(CGRect(x: 0, y: 0, width: S, height: S))
c.setStrokeColor(col(0xd6e4f3)); c.setLineWidth(6)
var g: CGFloat = 0
while g <= S { c.move(to: CGPoint(x: g, y: 0)); c.addLine(to: CGPoint(x: g, y: S)); c.move(to: CGPoint(x: 0, y: g)); c.addLine(to: CGPoint(x: S, y: g)); g += 96 }
c.strokePath()
// abyss
c.setFillColor(col(0x22222c))
c.move(to: CGPoint(x: 0, y: 900)); var x: CGFloat = 0
while x <= S { c.addLine(to: CGPoint(x: x, y: 900 + (Int(x / 48) % 2 == 0 ? -26 : 0))); x += 48 }
c.addLine(to: CGPoint(x: S, y: S)); c.addLine(to: CGPoint(x: 0, y: S)); c.closePath(); c.fillPath()
// road: drawn pencil line rising to the right, the fresh end highlighted
c.setLineCap(.round); c.setLineJoin(.round)
let road: [CGPoint] = [CGPoint(x: -20, y: 700), CGPoint(x: 220, y: 690), CGPoint(x: 420, y: 640), CGPoint(x: 620, y: 600), CGPoint(x: 820, y: 520), CGPoint(x: 960, y: 470)]
c.setStrokeColor(col(0x8fd62a, 0.55)); c.setLineWidth(70)
c.move(to: road[3]); c.addLine(to: road[4]); c.addLine(to: road[5]); c.strokePath()
c.setStrokeColor(col(0x24242c)); c.setLineWidth(34)
c.move(to: road[0]); for p in road.dropFirst() { c.addLine(to: p) }; c.strokePath()
// pencil tip at the end of the line
c.setFillColor(col(0xffd400)); c.setStrokeColor(col(0x24242c)); c.setLineWidth(14)
c.saveGState(); c.translateBy(x: 960, y: 470); c.rotate(by: -0.95)
c.addRect(CGRect(x: 10, y: -32, width: 170, height: 64)); c.drawPath(using: .fillStroke)
c.move(to: CGPoint(x: 10, y: -32)); c.addLine(to: CGPoint(x: -50, y: 0)); c.addLine(to: CGPoint(x: 10, y: 32)); c.closePath()
c.setFillColor(col(0xffe2b0)); c.drawPath(using: .fillStroke)
c.restoreGState()
// red spike
c.setFillColor(col(0xe3342f)); c.setStrokeColor(col(0x24242c)); c.setLineWidth(10)
let sc = CGPoint(x: 820, y: 250)
for i in 0..<16 { let a = CGFloat(i) / 16 * .pi * 2, r: CGFloat = i % 2 == 1 ? 50 : 105
    let p = CGPoint(x: sc.x + cos(a) * r, y: sc.y + sin(a) * r); if i == 0 { c.move(to: p) } else { c.addLine(to: p) } }
c.closePath(); c.drawPath(using: .fillStroke)
// stick runner on the road (scaled prototype figure, running pose with red scarf)
c.saveGState(); c.translateBy(x: 400, y: 630); c.scaleBy(x: 7.2, y: 7.2); c.rotate(by: -0.12 + 0.22)
c.setStrokeColor(col(0x24242c)); c.setLineWidth(4)
let legs: [[CGPoint]] = [[CGPoint(x: 0, y: -20), CGPoint(x: 10, y: -10), CGPoint(x: 12, y: -2)], [CGPoint(x: 0, y: -20), CGPoint(x: -4, y: -10), CGPoint(x: -12, y: -4)]]
for l in legs { c.move(to: l[0]); c.addLine(to: l[1]); c.addLine(to: l[2]) }
c.move(to: CGPoint(x: 1.5, y: -31)); c.addLine(to: CGPoint(x: 9, y: -25)); c.addLine(to: CGPoint(x: 14, y: -31))
c.move(to: CGPoint(x: 1.5, y: -31)); c.addLine(to: CGPoint(x: -7, y: -26)); c.addLine(to: CGPoint(x: -8, y: -18))
c.move(to: CGPoint(x: 0, y: -20)); c.addLine(to: CGPoint(x: 2, y: -36)); c.strokePath()
c.setStrokeColor(col(0xe3342f)); c.move(to: CGPoint(x: 0, y: -37)); c.addQuadCurve(to: CGPoint(x: -22, y: -33), control: CGPoint(x: -12, y: -41)); c.strokePath()
c.setFillColor(col(0xffffff)); c.setStrokeColor(col(0x24242c))
c.addEllipse(in: CGRect(x: -4, y: -53, width: 16, height: 16)); c.drawPath(using: .fillStroke)
c.restoreGState()
NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
