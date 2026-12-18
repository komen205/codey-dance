import AppKit
import ImageIO
import UniformTypeIdentifiers

@main
struct Demo {
    static func context(_ width: Int, _ height: Int) -> CGContext {
        let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.clear(CGRect(x: 0, y: 0, width: width, height: height))
        c.translateBy(x: 0, y: Double(height))
        c.scaleBy(x: 1, y: -1)
        return c
    }

    static func main() {
        let codey = Codey(url: URL(fileURLWithPath: "Codey.webp"))!
        let grid = context(960, 720)
        for (i, beat) in [0.0, 0.41, 1.4, 2.19, 3.35, 4.5, 5.5, 7.5, 8.44, 9.5, 12.44, 15.58].enumerated() {
            grid.saveGState()
            grid.translateBy(x: CGFloat(i % 4) * 240, y: CGFloat(i / 4) * 240)
            codey.draw(grid, pose: Pose(beat: beat, energy: 0.88, amount: 1))
            grid.restoreGState()
        }
        let png = URL(fileURLWithPath: "../frames.png")
        let writer = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(writer, grid.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(writer))

        if let destination = CommandLine.arguments.dropFirst().first {
            let url = URL(fileURLWithPath: destination)
            let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, 200, nil)!
            let options = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
            CGImageDestinationSetProperties(output, options as CFDictionary)
            let delay = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.04]]
            for i in 0..<200 {
                autoreleasepool {
                    let ctx = context(240, 240)
                    let pose = Pose(beat: Double(i) * 0.08, energy: 0.88, amount: 1)
                    codey.draw(ctx, pose: pose)
                    CGImageDestinationAddImage(output, ctx.makeImage()!, delay as CFDictionary)
                }
            }
            precondition(CGImageDestinationFinalize(output))
        }
    }
}
