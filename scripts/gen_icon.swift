import AppKit
import SwiftUI

struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 224, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.05, green: 0.07, blue: 0.16),
                            Color(red: 0.03, green: 0.03, blue: 0.09),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(Color(red: 0.10, green: 0.90, blue: 0.96).opacity(0.32))
                .frame(width: 560, height: 560)
                .blur(radius: 90)
                .offset(x: -170, y: -160)

            Circle()
                .fill(Color(red: 0.56, green: 0.30, blue: 1.0).opacity(0.36))
                .frame(width: 560, height: 560)
                .blur(radius: 90)
                .offset(x: 180, y: 170)

            RoundedRectangle(cornerRadius: 224, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.10, green: 0.90, blue: 0.96).opacity(0.85),
                            Color(red: 0.56, green: 0.30, blue: 1.0).opacity(0.85),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 22
                )
                .padding(24)

            VStack(spacing: 18) {
                ZStack {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 360, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.10, green: 0.90, blue: 0.96),
                                    Color(red: 0.16, green: 0.52, blue: 1.0),
                                    Color(red: 0.62, green: 0.34, blue: 1.0),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: Color(red: 0.10, green: 0.90, blue: 0.96).opacity(0.65), radius: 36)

                    Image(systemName: "bolt.fill")
                        .font(.system(size: 130, weight: .black))
                        .foregroundStyle(Color(red: 0.16, green: 0.95, blue: 0.62))
                        .shadow(color: Color(red: 0.16, green: 0.95, blue: 0.62).opacity(0.9), radius: 22)
                        .offset(y: -155)
                }

                Text("PS4 → PS5")
                    .font(.system(size: 82, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 42)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.08))
                    .overlay(Capsule().stroke(Color(red: 0.10, green: 0.90, blue: 0.96).opacity(0.6), lineWidth: 5))
                    .clipShape(Capsule())
            }
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
struct GenIcon {
    static func main() {
        let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets/icon_1024.png"
        let renderer = ImageRenderer(content: AppIconView())
        renderer.scale = 1.0
        guard let cg = renderer.cgImage else { exit(1) }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
        do {
            try png.write(to: URL(fileURLWithPath: out))
            print("Icono generado: \(out) (\(cg.width)x\(cg.height))")
        } catch {
            fputs("Error: \(error)\n", stderr)
            exit(1)
        }
    }
}
