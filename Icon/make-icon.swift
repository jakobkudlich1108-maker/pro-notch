// Zeichnet das App-Icon. Aufruf über Icon/make-icon.sh
import AppKit
import SwiftUI

struct Notch: Shape {
    func path(in r: CGRect) -> Path {
        let flare = r.height * 0.24, corner = r.height * 0.46
        let left = r.minX + flare, right = r.maxX - flare
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addArc(center: CGPoint(x: r.minX, y: r.minY + flare), radius: flare,
                 startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: left, y: r.maxY - corner))
        p.addArc(center: CGPoint(x: left + corner, y: r.maxY - corner), radius: corner,
                 startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: right - corner, y: r.maxY))
        p.addArc(center: CGPoint(x: right - corner, y: r.maxY - corner), radius: corner,
                 startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        p.addLine(to: CGPoint(x: right, y: r.minY + flare))
        p.addArc(center: CGPoint(x: r.maxX, y: r.minY + flare), radius: flare,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// Apples Raster: 1024er Fläche, Kachel 824 × 824.
struct Icon: View {
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        ZStack(alignment: .top) {
            tile.fill(LinearGradient(colors: [.white, Color(white: 0.93)], startPoint: .top, endPoint: .bottom))
            Notch().fill(.black).frame(width: 400, height: 145)
        }
        .clipShape(tile)
        .overlay(tile.strokeBorder(.black.opacity(0.08), lineWidth: 3))
        .frame(width: 824, height: 824)
        .compositingGroup() // Schatten nur für die Kachel, nicht für die Notch
        .shadow(color: .black.opacity(0.28), radius: 14, y: 10)
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: Icon())
            renderer.scale = CGFloat(size * scale) / 1024
            let png = NSBitmapImageRep(cgImage: renderer.cgImage!).representation(using: .png, properties: [:])!
            try! png.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
        }
    }
}
