// Draws the App Store header image. From the repo root:
//   swift "App Store Screenshots/source/make-banners.swift"
// Apple crops these on smaller screens: anything that matters (the words) stays in the
// centred "art safe area" each banner lists below.
import SwiftUI
import AppKit

let out = "App Store Screenshots/Banners"
let photo = "his-words/Assets.xcassets/ambience-ocean-waves.imageset/ambience-ocean-waves.jpg"

struct Banner {
    let name: String, W, H: CGFloat
    let safeW, safeH: CGFloat       // Apple's art safe area, centred
    let horizon: CGFloat            // where the sea meets the sky, from the top
    let title: CGFloat
}
let banners = [
    Banner(name: "header", W: 3840, H: 1646, safeW: 1646, safeH: 661, horizon: 560, title: 128),
]

func image(_ path: String) -> Image {
    guard let i = NSImage(contentsOfFile: path), let r = i.representations.first else { fatalError("missing \(path)") }
    i.size = NSSize(width: r.pixelsWide, height: r.pixelsHigh)
    return Image(nsImage: i)
}

struct BannerView: View {
    let b: Banner
    var body: some View {
        ZStack {
            // The photo's horizon is a third of the way down; it is square, so scaled to the
            // banner's width it is W tall and the horizon is at W / 3.
            image(photo).resizable().frame(width: b.W, height: b.W)
                .offset(y: b.horizon - b.W / 3 + (b.W - b.H) / 2)
            // Darker at the edges and the foot, where Apple puts the app's name and button.
            RadialGradient(colors: [.black.opacity(0.05), .black.opacity(0.4)], center: .center, startRadius: b.safeH * 0.3, endRadius: b.W * 0.6)
            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom)
            Text("Daily Affirmations\nrooted in scripture")
                .font(.system(size: b.title, weight: .semibold, design: .serif)).lineSpacing(-4)
                .multilineTextAlignment(.center).foregroundColor(.white)
                .shadow(color: .black.opacity(0.35), radius: b.title * 0.35, y: b.title * 0.05)
                .fixedSize()
        }
        .frame(width: b.W, height: b.H).clipped()
    }
}

@MainActor func render() {
    try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
    for b in banners {
        let r = ImageRenderer(content: BannerView(b: b)); r.scale = 1; r.isOpaque = true
        let c = r.cgImage!
        // Redrawn without an alpha channel, which App Store Connect rejects.
        let ctx = CGContext(data: nil, width: Int(b.W), height: Int(b.H), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(c, in: CGRect(x: 0, y: 0, width: b.W, height: b.H))
        try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(b.name).png"))
        print(b.name)
    }
}
MainActor.assumeIsolated { render() }
