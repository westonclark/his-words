// Draws the App Store images. From the repo root:
//   swift "App Store Screenshots/source/make.swift"
// Headlines are in `slides` below; the app screens are in the folders beside this file.
import SwiftUI
import AppKit

let out = "App Store Screenshots", src = out + "/source"

/// Sizes are in pixels of the finished image, except the frame, in the device's points.
struct Device {
    let name: String, W: CGFloat, H: CGFloat          // also the size of its screenshots
    let points, corner, bezel: CGFloat, hasIsland: Bool
    let title, top, width: CGFloat                    // headline size, top of the device, width of its screen
    let pairWidth, pairShift, pairDrop: CGFloat       // the two-device image
}
let devices = [
    Device(name: "iPhone", W: 1320, H: 2868, points: 440, corner: 60, bezel: 8, hasIsland: true,
           title: 140, top: 700, width: 1040, pairWidth: 800, pairShift: 190, pairDrop: 800),
    Device(name: "iPad", W: 2064, H: 2752, points: 1032, corner: 30, bezel: 20, hasIsland: false,
           title: 170, top: 640, width: 1580, pairWidth: 1200, pairShift: 340, pairDrop: 880),
]

func rgb(_ h: Int) -> Color { Color(red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }

func image(_ path: String) -> Image {
    guard let i = NSImage(contentsOfFile: path), let r = i.representations.first else { fatalError("missing \(path)") }
    i.size = NSSize(width: r.pixelsWide, height: r.pixelsHigh)
    return Image(nsImage: i)
}

struct Frame: View {
    let d: Device, screen: String, width: CGFloat   // width of the screen itself
    var body: some View {
        let h = width * d.H / d.W, u = width / d.points, r = d.corner * u, b = d.bezel * u, rim = width * 0.008
        image("\(src)/\(d.name)/\(screen).png").resizable().frame(width: width, height: h)
            .overlay(alignment: .top) {
                if d.hasIsland { Capsule().fill(.black).frame(width: 112 * u, height: 33 * u).padding(.top, 16 * u) }
            }
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .padding(b)
            .background(RoundedRectangle(cornerRadius: r + b, style: .continuous).fill(.black))
            .padding(rim)
            .background(RoundedRectangle(cornerRadius: r + b + rim, style: .continuous).fill(
                LinearGradient(colors: [Color(white: 0.78), Color(white: 0.42), Color(white: 0.6), Color(white: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .shadow(color: .black.opacity(0.3), radius: 70, y: 40)
    }
}

struct Slide {
    let name, title: String
    let screens: [String]
}
let slides = [
    Slide(name: "1-listen", title: "Biblical Truths\nspoken over you", screens: ["play"]),
    Slide(name: "2-setting", title: "Choose\nyour setting", screens: ["storm", "river"]),
    Slide(name: "3-piano", title: "Rest in the\nsounds of nature", screens: ["piano"]),
    Slide(name: "4-pauls-prayers", title: "Pray the\nprayers of Paul", screens: ["list"]),
    Slide(name: "5-playlists", title: "Build your\nown playlists", screens: ["pl"]),
    Slide(name: "6-read", title: "Read it aloud.\nMake it yours.", screens: ["read"]),
]

struct SlideView: View {
    let s: Slide, d: Device
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [rgb(0xFBF6EC), rgb(0xF3DFCB), rgb(0xE3C6C4)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 34) {
                Text(s.title).font(.system(size: d.title, weight: .semibold, design: .serif)).lineSpacing(-6)
            }
            .multilineTextAlignment(.center).foregroundColor(rgb(0x2B2633))
            .fixedSize().frame(height: d.top - 60).padding(.top, 50)  // centred above the device
            if s.screens.count == 2 {
                ZStack(alignment: .top) {
                    Frame(d: d, screen: s.screens[1], width: d.pairWidth).rotationEffect(.degrees(5)).offset(x: d.pairShift, y: 20)
                    Frame(d: d, screen: s.screens[0], width: d.pairWidth).rotationEffect(.degrees(-5)).offset(x: -d.pairShift, y: d.pairDrop)
                }.padding(.top, d.top)
            } else {
                Frame(d: d, screen: s.screens[0], width: d.width).padding(.top, d.top)
            }
        }
        .frame(width: d.W, height: d.H, alignment: .top).clipped()
    }
}

@MainActor func render() {
    for d in devices { for s in slides {
        let r = ImageRenderer(content: SlideView(s: s, d: d)); r.scale = 1; r.isOpaque = true
        let c = r.cgImage!
        // Redrawn without an alpha channel, which App Store Connect rejects.
        let ctx = CGContext(data: nil, width: Int(d.W), height: Int(d.H), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(c, in: CGRect(x: 0, y: 0, width: d.W, height: d.H))
        try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(d.name)/\(s.name).png"))
        print(d.name, s.name)
    } }
}
MainActor.assumeIsolated { render() }
