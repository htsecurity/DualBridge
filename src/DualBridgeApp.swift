import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let hid = HIDMonitor()
    let engine = BridgeEngine()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        let args = CommandLine.arguments
        let isDemoConnected = args.contains("--demo-connected")
        let isDemoReady = args.contains("--demo-ready")

        if isDemoConnected || isDemoReady {
            // Modo captura limpia para el README (sin exponer IPs reales ni tokens).
            engine.consoleName = "PS5-LivingRoom"
            engine.consoleIP = "192.168.1.50"
            engine.isRegistered = true
            engine.vpnWarning = false
            engine.pingMs = isDemoConnected ? 6.4 : 7.8
            engine.pingHistory = [9.2, 7.1, 6.8, 8.4, 6.2, 5.9, 6.5, 7.0, 6.1, 5.8, 6.4, 6.3, 6.9, 6.4]
            hid.state.connected = true
            hid.state.name = "Wireless Controller"
            hid.state.kind = .ds4
            hid.state.transport = "USB"
            if isDemoConnected {
                engine.phase = .connected
                engine.elapsedSeconds = 1842
                engine.statusNote = "Puente activo — juega mirando tu televisor"
                hid.state.pressed = ["✕", "R1"]
                hid.state.l2 = 40
                hid.state.r2 = 215
                hid.state.lx = 185
                hid.state.ly = 90
                hid.state.rx = 128
                hid.state.ry = 128
                hid.state.dpad = "→"
            } else {
                engine.phase = .idle
                engine.statusNote = "Listo · PS5-LivingRoom en 192.168.1.50"
            }
        } else {
            hid.start()
            engine.bootstrap()
        }

        if let idx = args.firstIndex(of: "--screenshot"), idx + 1 < args.count {
            let outPath = args[idx + 1]
            let snapView = ContentView(hid: hid, engine: engine)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            let renderer = ImageRenderer(content: snapView)
            renderer.scale = 2.0
            if let cg = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: cg)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: outPath))
                    print("Captura guardada en \(outPath) (\(cg.width)x\(cg.height))")
                }
            }
            NSApp.terminate(nil)
            return
        }

        let content = ContentView(hid: hid, engine: engine)
        let hosting = NSHostingView(rootView: content)

        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 590),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        w.title = "DualBridge"
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isMovableByWindowBackground = true
        w.backgroundColor = NSColor(red: 0.03, green: 0.04, blue: 0.09, alpha: 1)
        w.contentView = hosting
        w.center()
        w.makeKeyAndOrderFront(nil)
        self.window = w

        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        hid.stop()
    }
}

@main
struct DualBridgeMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--selftest") || args.first == "selftest" {
            let ok = runSelfTest()
            print(ok ? "\nTodo correcto." : "\nFallaron comprobaciones.")
            exit(ok ? 0 : 1)
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
