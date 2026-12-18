import AppKit
import SwiftUI

struct Mark: View {
    private let pad = Color(red: 0.15, green: 0.13, blue: 0.23)

    var body: some View {
        Canvas { context, _ in
            let tile = Path(roundedRect: CGRect(x: 86, y: 86, width: 852, height: 852), cornerRadius: 202)
            let colors = [Color(red: 0.76, green: 1, blue: 0.88), Ink.mint]
            context.fill(tile, with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 800, y: 900)))
            let heights = [65.0, 170.0, 268.0, 111.0]
            for i in heights.indices {
                for direction in [-1.0, 1.0] {
                    let x = 512 + direction * (345 - Double(i) * 37)
                    let rect = CGRect(x: x - 12, y: 528 - heights[i] / 2, width: 24, height: heights[i])
                    context.fill(Path(roundedRect: rect, cornerRadius: 12), with: .color(pad))
                }
            }
            context.translateBy(x: 512, y: 501)
            context.rotate(by: .degrees(-11))
            let digits: [(Double, Double, Double)] = [
                (-158, -20, -23), (-66, -121, -9), (62, -128, 10), (157, -31, 24)
            ]
            for (x, y, angle) in digits {
                var digit = context
                digit.translateBy(x: x, y: y)
                digit.rotate(by: .degrees(angle))
                digit.fill(Path(ellipseIn: CGRect(x: -48, y: -67, width: 96, height: 134)), with: .color(pad))
            }
            var paw = Path()
            paw.move(to: CGPoint(x: 0, y: -6))
            paw.addCurve(to: CGPoint(x: 144, y: 157), control1: CGPoint(x: 68, y: -6), control2: CGPoint(x: 144, y: 100))
            paw.addCurve(to: CGPoint(x: 0, y: 182), control1: CGPoint(x: 144, y: 257), control2: CGPoint(x: 54, y: 182))
            paw.addCurve(to: CGPoint(x: -144, y: 157), control1: CGPoint(x: -54, y: 182), control2: CGPoint(x: -144, y: 257))
            paw.addCurve(to: CGPoint(x: 0, y: -6), control1: CGPoint(x: -144, y: 100), control2: CGPoint(x: -68, y: -6))
            context.fill(paw, with: .color(pad))
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
struct Artwork {
    @MainActor static func write<V: View>(_ view: V, scale: Double, to file: String) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
        let png = image.representation(using: .png, properties: [:])!
        try png.write(to: URL(fileURLWithPath: file))
    }

    @MainActor static func main() throws {
        let _ = NSApplication.shared
        let path = CommandLine.arguments[1]
        for dimension in [16, 32, 128, 256, 512] {
            for factor in 1...2 {
                let suffix = factor == 1 ? "" : "@2x"
                let name = "icon_\(dimension)x\(dimension)\(suffix).png"
                let scale = Double(factor * dimension) / 1024
                try write(Mark(), scale: scale, to: path + "/CodeyDance.iconset/" + name)
            }
        }
        try write(Dashboard(model: Conductor()), scale: 2, to: path + "/preview.png")
    }
}
