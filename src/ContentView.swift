import SwiftUI
import AppKit

// MARK: - Paleta PlayStation Neon

enum Neon {
    static let bgTop = Color(red: 0.04, green: 0.05, blue: 0.11)
    static let bgBottom = Color(red: 0.02, green: 0.02, blue: 0.06)
    static let card = Color.white.opacity(0.055)
    static let cardBorder = Color.white.opacity(0.11)
    static let blue = Color(red: 0.16, green: 0.52, blue: 1.0)
    static let cyan = Color(red: 0.10, green: 0.90, blue: 0.96)
    static let violet = Color(red: 0.56, green: 0.30, blue: 1.0)
    static let mint = Color(red: 0.16, green: 0.95, blue: 0.62)
    static let amber = Color(red: 1.0, green: 0.72, blue: 0.22)
    static let rose = Color(red: 1.0, green: 0.28, blue: 0.48)
}

// MARK: - Vista principal de DualBridge

struct ContentView: View {
    @ObservedObject var hid: HIDMonitor
    @ObservedObject var engine: BridgeEngine
    @State private var pulse = false
    @State private var wavePhase: CGFloat = 0

    var isConnected: Bool { engine.phase == .connected }

    var body: some View {
        ZStack {
            // Fondo oscuro con halos neón que reaccionan al estado conectado
            LinearGradient(colors: [Neon.bgTop, Neon.bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            Circle()
                .fill(isConnected ? Neon.cyan.opacity(0.20) : Neon.blue.opacity(0.16))
                .frame(width: 420, height: 420)
                .blur(radius: 95)
                .offset(x: -220, y: -180)
                .animation(.easeInOut(duration: 0.8), value: isConnected)

            Circle()
                .fill(isConnected ? Neon.mint.opacity(0.16) : Neon.violet.opacity(0.18))
                .frame(width: 380, height: 380)
                .blur(radius: 95)
                .offset(x: 240, y: 200)
                .animation(.easeInOut(duration: 0.8), value: isConnected)

            VStack(spacing: 18) {
                headerBar

                if isConnected {
                    connectedHero
                } else {
                    readyHero
                }

                // Dos tarjetas inferiores: Mando interactivo + Telemetría PS5
                HStack(spacing: 14) {
                    controllerCard
                    consoleCard
                }

                footerBar
            }
            .padding(22)
        }
        .frame(width: 820, height: 590)
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    // MARK: - Cabecera

    private var headerBar: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [Neon.blue, Neon.violet], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 40, height: 40)
                    .shadow(color: Neon.blue.opacity(0.55), radius: 10)
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 8) {
                    Text("DualBridge")
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text("PS4 → PS5")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Neon.blue.opacity(0.22))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Neon.cyan.opacity(0.5), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(Neon.cyan)
                }
                Text("Puente ciego de ultra-baja latencia · Juega mirando tu televisor")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
            }

            Spacer()

            statusPill

            Button {
                engine.refreshStatus()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 30, height: 30)
                    .background(Neon.card)
                    .overlay(Circle().stroke(Neon.cardBorder, lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Actualizar estado del mando y la PS5")
        }
    }

    private var statusPill: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(isConnected ? Neon.mint : (engine.phase == .connecting ? Neon.amber : Neon.blue))
                .frame(width: 8, height: 8)
                .shadow(color: (isConnected ? Neon.mint : Neon.blue).opacity(0.9), radius: 5)
            Text(isConnected ? "CONECTADO" : (engine.phase == .connecting ? "CONECTANDO…" : "LISTO"))
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.92))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background((isConnected ? Neon.mint : Neon.blue).opacity(0.14))
        .overlay(Capsule().stroke((isConnected ? Neon.mint : Neon.blue).opacity(0.45), lineWidth: 1))
        .clipShape(Capsule())
    }

    // MARK: - Hero: Estado LISTO (antes de conectar)

    private var readyHero: some View {
        HStack(spacing: 22) {
            // Diagrama animado: DS4 → Mac → PS5 → TV
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    nodeBadge(icon: "gamecontroller.fill", title: "DualShock 4",
                              subtitle: hid.state.connected ? hid.state.transport : "Sin conectar",
                              accent: hid.state.connected ? Neon.mint : Neon.amber)
                    flowArrow(active: hid.state.connected)
                    nodeBadge(icon: "laptopcomputer", title: "Mac Tunnel",
                              subtitle: "Vídeo OFF",
                              accent: Neon.cyan)
                    flowArrow(active: !engine.consoleIP.isEmpty)
                    nodeBadge(icon: "tv.fill", title: engine.consoleName,
                              subtitle: engine.consoleIP.isEmpty ? "Buscando…" : engine.consoleIP,
                              accent: Neon.violet)
                }

                Text(engine.statusNote)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
            }

            Spacer()

            VStack(spacing: 8) {
                Button {
                    engine.connect()
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 15, weight: .bold))
                        Text(engine.phase == .connecting ? "Conectando…" : "Activar Puente")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(colors: [Neon.blue, Neon.violet], startPoint: .leading, endPoint: .trailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: Neon.blue.opacity(0.55), radius: 14, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(engine.phase == .connecting || engine.phase == .missingChiaki)

                if engine.phase == .needsRegistration {
                    Button("Abrir asistente chiaki-ng") {
                        engine.openChiakiSetup()
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Neon.cyan)
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .background(Neon.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(LinearGradient(colors: [Neon.blue.opacity(0.45), Neon.violet.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Hero: Estado CONECTADO (la vista que mola)

    private var connectedHero: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Neon.blue.opacity(0.22),
                            Neon.violet.opacity(0.18),
                            Neon.mint.opacity(0.14),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            HStack(spacing: 20) {
                // Orbe neón pulsante
                ZStack {
                    Circle()
                        .stroke(Neon.mint.opacity(pulse ? 0.15 : 0.45), lineWidth: 2)
                        .frame(width: pulse ? 86 : 68, height: pulse ? 86 : 68)
                    Circle()
                        .stroke(Neon.cyan.opacity(0.45), lineWidth: 2)
                        .frame(width: 64, height: 64)
                    Circle()
                        .fill(LinearGradient(colors: [Neon.cyan, Neon.mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 50, height: 50)
                        .shadow(color: Neon.mint.opacity(0.8), radius: 16)
                    Image(systemName: "bolt.horizontal.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Neon.bgBottom)
                }
                .frame(width: 90, height: 90)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text("PUENTE ACTIVO")
                            .font(.system(size: 19, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text(formatDuration(engine.elapsedSeconds))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Neon.mint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Neon.mint.opacity(0.15))
                            .clipShape(Capsule())
                    }

                    Text("Tu mando de PS4 está controlando \(engine.consoleName) (\(engine.consoleIP)). Mira directamente tu televisor.")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))

                    HStack(spacing: 7) {
                        badgeTag("VÍDEO OFF", color: Neon.cyan)
                        badgeTag("APP NAP OFF", color: Neon.mint)
                        badgeTag("60 HZ", color: Neon.blue)
                        badgeTag(hid.state.connected ? hid.state.transport.uppercased() : "MANDO", color: Neon.violet)
                    }
                    .padding(.top, 2)
                }

                Spacer()

                Button {
                    engine.disconnect()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "power")
                            .font(.system(size: 13, weight: .bold))
                        Text("Desconectar")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Neon.rose.opacity(0.28))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Neon.rose.opacity(0.75), lineWidth: 1.2))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(18)
        }
        .frame(height: 128)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(LinearGradient(colors: [Neon.cyan.opacity(0.75), Neon.mint.opacity(0.75)], startPoint: .leading, endPoint: .trailing), lineWidth: 1.5)
        )
        .shadow(color: Neon.cyan.opacity(0.18), radius: 20, y: 6)
    }

    // MARK: - Tarjeta izquierda: DualShock 4 en vivo

    private var controllerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Mando en vivo", systemImage: "gamecontroller")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(hid.state.connected ? hid.state.kind.rawValue : "Conecta tu mando de PS4")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(hid.state.connected ? Neon.mint : Neon.amber)
            }

            DualShockLivePad(state: hid.state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Text("Botones:")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
                let active = hid.state.pressed.sorted().joined(separator: "  ")
                Text(active.isEmpty ? (hid.state.connected ? "Pulsa cualquier botón para probar" : "USB recomendado (menos latencia)") : active)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(active.isEmpty ? .white.opacity(0.6) : Neon.cyan)
                    .lineLimit(1)
                Spacer()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Neon.card)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Neon.cardBorder, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Tarjeta derecha: Telemetría PS5 y latencia

    private var consoleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Telemetría de red", systemImage: "waveform.path.ecg")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(engine.consoleIP.isEmpty ? "—" : engine.consoleIP)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(engine.pingMs.map { String(format: "%.1f", $0) } ?? "—")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(pingColor)
                Text("ms")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(pingLabel)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(pingColor)
                    Text("Ida y vuelta LAN")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }

            // Sparkline de ping
            PingSparkline(values: engine.pingHistory, color: pingColor)
                .frame(height: 62)

            VStack(alignment: .leading, spacing: 6) {
                tipRow(ok: hid.state.transport.lowercased() == "usb",
                       text: hid.state.transport.lowercased() == "usb" ? "Mando por USB (óptimo)" : "Usa cable USB en el mando para 0 ms extra")
                tipRow(ok: !engine.vpnWarning,
                       text: engine.vpnWarning ? "VPN detectada: pausarla evita micro-cortes" : "Sin VPN activa en segundo plano")
                tipRow(ok: true,
                       text: "Tele en Modo Juego HDMI + PS5 por cable = top")
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 300)
        .frame(maxHeight: .infinity)
        .background(Neon.card)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Neon.cardBorder, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Pie

    private var footerBar: some View {
        HStack {
            Text("Creado con freevibe · Gemini 4 Neon · <5$ API")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            Spacer()
            Text("DualBridge · Mando PS4 → PS5 vía Mac")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    // MARK: - Componentes auxiliares

    private var pingColor: Color {
        guard let p = engine.pingMs else { return .white.opacity(0.6) }
        if p < 12 { return Neon.mint }
        if p < 25 { return Neon.cyan }
        if p < 45 { return Neon.amber }
        return Neon.rose
    }

    private var pingLabel: String {
        guard let p = engine.pingMs else { return "Midiendo…" }
        if p < 12 { return "Ultra-rápido" }
        if p < 25 { return "Muy bueno" }
        if p < 45 { return "Aceptable (WiFi)" }
        return "Alto — revisa WiFi"
    }

    private func nodeBadge(icon: String, title: String, subtitle: String, accent: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 32, height: 32)
                .background(accent.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.04))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.3), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func flowArrow(active: Bool) -> some View {
        Image(systemName: "chevron.right.2")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(active ? Neon.cyan : .white.opacity(0.25))
    }

    private func badgeTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.14))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.45), lineWidth: 0.8))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func tipRow(ok: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(ok ? Neon.mint : Neon.amber)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
        }
    }

    private func formatDuration(_ secs: Int) -> String {
        let m = secs / 60
        let s = secs % 60
        return String(format: "%02d:%02d", m, s)
    }
}

// MARK: - Visualizador interactivo del DualShock 4

struct DualShockLivePad: View {
    let state: PadState

    var body: some View {
        VStack(spacing: 12) {
            // Gatillos L2 / L1 — barra de luz — R1 / R2
            HStack(spacing: 16) {
                triggerMeter(label: "L2", value: state.l2, bumperPressed: state.pressed.contains("L1"), bumperLabel: "L1")
                // Barra de luz LED del DualShock 4
                VStack(spacing: 4) {
                    Capsule()
                        .fill(LinearGradient(colors: state.connected ? [Neon.blue, Neon.cyan] : [.gray.opacity(0.3), .gray.opacity(0.2)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: 96, height: 8)
                        .shadow(color: state.connected ? Neon.cyan.opacity(0.85) : .clear, radius: 8)
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(state.pressed.contains("TOUCHPAD") ? Neon.cyan.opacity(0.45) : Color.white.opacity(0.06))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.16), lineWidth: 1))
                        .frame(width: 96, height: 34)
                        .overlay(Text("TOUCHPAD").font(.system(size: 8.5, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.45)))
                }
                triggerMeter(label: "R2", value: state.r2, bumperPressed: state.pressed.contains("R1"), bumperLabel: "R1")
            }

            // Cruceta — Sticks — Botones de acción (△ ○ ✕ □)
            HStack(spacing: 22) {
                dpadView(dir: state.dpad)

                HStack(spacing: 16) {
                    stickView(label: "L3", x: state.lx, y: state.ly, clicked: state.pressed.contains("L3"))
                    stickView(label: "R3", x: state.rx, y: state.ry, clicked: state.pressed.contains("R3"))
                }

                faceButtonsView(pressed: state.pressed)
            }
        }
        .padding(.vertical, 6)
    }

    private func triggerMeter(label: String, value: Int, bumperPressed: Bool, bumperLabel: String) -> some View {
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                Text(bumperLabel)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(bumperPressed ? Neon.bgBottom : .white.opacity(0.75))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(bumperPressed ? Neon.cyan : Color.white.opacity(0.08))
                    .clipShape(Capsule())
                Text(label)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [Neon.blue, Neon.cyan], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, geo.size.width * CGFloat(value) / 255.0))
                }
            }
            .frame(width: 90, height: 7)
        }
    }

    private func stickView(label: String, x: Int, y: Int, clicked: Bool) -> some View {
        let dx = CGFloat(x - 128) / 128.0 * 18.0
        let dy = CGFloat(y - 128) / 128.0 * 18.0
        return ZStack {
            Circle()
                .fill(Color.white.opacity(0.05))
                .overlay(Circle().stroke(clicked ? Neon.mint : Color.white.opacity(0.18), lineWidth: clicked ? 2 : 1))
                .frame(width: 64, height: 64)
            Circle()
                .fill(LinearGradient(colors: [Neon.blue, Neon.violet], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 24, height: 24)
                .shadow(color: Neon.blue.opacity(0.7), radius: 6)
                .offset(x: dx, y: dy)
                .overlay(
                    Text(label)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .offset(x: dx, y: dy)
                )
        }
    }

    private func dpadView(dir: String) -> some View {
        let up = dir == "↑" || dir == "↗" || dir == "↖"
        let down = dir == "↓" || dir == "↘" || dir == "↙"
        let left = dir == "←" || dir == "↖" || dir == "↙"
        let right = dir == "→" || dir == "↗" || dir == "↘"
        return VStack(spacing: 3) {
            dpadCell("▲", active: up)
            HStack(spacing: 3) {
                dpadCell("◀", active: left)
                Circle().fill(Color.white.opacity(0.08)).frame(width: 16, height: 16)
                dpadCell("▶", active: right)
            }
            dpadCell("▼", active: down)
        }
    }

    private func dpadCell(_ glyph: String, active: Bool) -> some View {
        Text(glyph)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(active ? Neon.bgBottom : .white.opacity(0.6))
            .frame(width: 22, height: 22)
            .background(active ? Neon.cyan : Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private func faceButtonsView(pressed: Set<String>) -> some View {
        VStack(spacing: 3) {
            faceButton("△", color: Neon.mint, active: pressed.contains("△"))
            HStack(spacing: 18) {
                faceButton("□", color: Color(red: 0.92, green: 0.45, blue: 0.95), active: pressed.contains("□"))
                faceButton("○", color: Neon.rose, active: pressed.contains("○"))
            }
            faceButton("✕", color: Neon.blue, active: pressed.contains("✕"))
        }
    }

    private func faceButton(_ symbol: String, color: Color, active: Bool) -> some View {
        Text(symbol)
            .font(.system(size: 12, weight: .heavy))
            .foregroundStyle(active ? .white : color)
            .frame(width: 26, height: 26)
            .background(active ? color : color.opacity(0.14))
            .overlay(Circle().stroke(color.opacity(active ? 1 : 0.5), lineWidth: 1.2))
            .clipShape(Circle())
            .shadow(color: active ? color.opacity(0.9) : .clear, radius: 8)
    }
}

// MARK: - Gráfico Sparkline de Ping

struct PingSparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.035))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.07), lineWidth: 1))

                if values.count >= 2 {
                    let maxV = max(values.max() ?? 30, 20)
                    let w = geo.size.width - 14
                    let h = geo.size.height - 14
                    let step = w / CGFloat(max(values.count - 1, 1))

                    Path { path in
                        for (i, v) in values.enumerated() {
                            let x = 7 + CGFloat(i) * step
                            let y = 7 + h * (1 - CGFloat(min(v, maxV) / maxV))
                            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .shadow(color: color.opacity(0.6), radius: 5)
                } else {
                    Text("Midiendo ping en tiempo real…")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
        }
    }
}
