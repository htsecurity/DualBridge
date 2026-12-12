// mandops — utilidad para macOS que detecta y prueba mandos de PlayStation
// y lanza el puente ciego (chiaki-ng sin vídeo ni audio) para jugar mirando la tele de la PS5.
//
// Compilar:  ./build.sh     (o: swiftc -O -o mandops main.swift -framework IOKit -framework Foundation)
// Uso:       ./mandops list | ./mandops test | ./mandops play

import Foundation
import CoreGraphics
import IOKit
import IOKit.hid
import Darwin

// MARK: - Salida

let out = FileHandle.standardOutput
let err = FileHandle.standardError

func print(_ s: String) { out.write((s + "\n").data(using: .utf8)!) }
func eprint(_ s: String) { err.write((s + "\n").data(using: .utf8)!) }
func writeRaw(_ s: String) { out.write(s.data(using: .utf8)!) }

func pad(_ s: String, _ width: Int) -> String {
    if s.count >= width { return s }
    return s + String(repeating: " ", count: width - s.count)
}

// MARK: - Modelo de mando

enum PadKind {
    case ds4, ds5, unknown

    var label: String {
        switch self {
        case .ds4: return "DualShock 4 (PS4)"
        case .ds5: return "DualSense (PS5)"
        case .unknown: return "Genérico"
        }
    }
}

// Sony = 0x054C
func padKind(vendor: Int, product: Int) -> PadKind {
    guard vendor == 0x054C else { return .unknown }
    switch product {
    case 0x05C4, 0x09CC, 0x0BA0: return .ds4   // DS4 v1, DS4 v2, adaptador USB oficial
    case 0x0CE6, 0x0DF2: return .ds5           // DualSense, DualSense Edge
    default: return .unknown
    }
}

struct PadState {
    var name = "—"
    var kind: PadKind = .unknown
    var transport = "—"
    var vendor = 0
    var product = 0
    var reportID: UInt8 = 0
    var reports = 0
    var lx = 128, ly = 128, rx = 128, ry = 128
    var l2 = 0, r2 = 0
    var dpad = "—"
    var pressed: Set<String> = []
    var lastReport: [UInt8] = []
}

// MARK: - Propiedades de dispositivos

func strProp(_ d: IOHIDDevice, _ key: String) -> String? {
    IOHIDDeviceGetProperty(d, key as CFString) as? String
}

func intProp(_ d: IOHIDDevice, _ key: String) -> Int? {
    (IOHIDDeviceGetProperty(d, key as CFString) as? NSNumber)?.intValue
}

let matchDicts: [[String: Any]] = [
    [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x05], // Game Pad
    [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x04], // Joystick
    [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x08], // Multiaxis
]

func makeManager() -> IOHIDManager {
    let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    IOHIDManagerSetDeviceMatchingMultiple(manager, matchDicts as CFArray)
    return manager
}

func devices(from manager: IOHIDManager) -> [IOHIDDevice] {
    IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    guard let set = IOHIDManagerCopyDevices(manager) else { return [] }
    let count = CFSetGetCount(set)
    guard count > 0 else { return [] }
    var values = [UnsafeRawPointer?](repeating: nil, count: count)
    CFSetGetValues(set, &values)
    return values.compactMap { ptr in
        guard let ptr else { return nil }
        return Unmanaged<IOHIDDevice>.fromOpaque(ptr).takeUnretainedValue()
    }
}

// MARK: - Parseo de informes

func dpadName(_ hat: Int) -> String {
    switch hat {
    case 0: return "↑"
    case 1: return "↗"
    case 2: return "→"
    case 3: return "↘"
    case 4: return "↓"
    case 5: return "↙"
    case 6: return "←"
    case 7: return "↖"
    default: return "—"
    }
}

/// bytes incluye el report ID en la posición 0.
func parseReport(_ bytes: [UInt8], kind: PadKind, into st: inout PadState) -> Bool {
    guard let id = bytes.first else { return false }
    st.reportID = id
    var p = Set<String>()

    switch kind {
    case .ds4, .unknown:
        // DS4: USB = report 0x01, Bluetooth = report 0x11 (2 bytes de cabecera extra)
        var o = -1
        if id == 0x01 { o = 1 } else if id == 0x11 { o = 3 }
        guard o >= 0, bytes.count >= o + 9 else { return false }
        st.lx = Int(bytes[o]); st.ly = Int(bytes[o + 1]); st.rx = Int(bytes[o + 2]); st.ry = Int(bytes[o + 3])
        let b4 = bytes[o + 4], b5 = bytes[o + 5], b6 = bytes[o + 6]
        st.l2 = Int(bytes[o + 7]); st.r2 = Int(bytes[o + 8])
        if b4 & 0x01 != 0 { p.insert("□") }
        if b4 & 0x02 != 0 { p.insert("✕") }
        if b4 & 0x04 != 0 { p.insert("○") }
        if b4 & 0x08 != 0 { p.insert("△") }
        st.dpad = dpadName(Int(b4 >> 4))
        if b5 & 0x01 != 0 { p.insert("L1") }
        if b5 & 0x02 != 0 { p.insert("R1") }
        if b5 & 0x04 != 0 { p.insert("L2") }
        if b5 & 0x08 != 0 { p.insert("R2") }
        if b5 & 0x10 != 0 { p.insert("SHARE") }
        if b5 & 0x20 != 0 { p.insert("OPTIONS") }
        if b5 & 0x40 != 0 { p.insert("L3") }
        if b5 & 0x80 != 0 { p.insert("R3") }
        if b6 & 0x01 != 0 { p.insert("PS") }
        if b6 & 0x02 != 0 { p.insert("TOUCHPAD") }

    case .ds5:
        // DualSense: USB = 0x01, Bluetooth = 0x31 (1 byte de cabecera extra)
        var o = -1
        if id == 0x01 { o = 1 } else if id == 0x31 { o = 2 }
        guard o >= 0, bytes.count >= o + 10 else { return false }
        st.lx = Int(bytes[o]); st.ly = Int(bytes[o + 1]); st.rx = Int(bytes[o + 2]); st.ry = Int(bytes[o + 3])
        st.l2 = Int(bytes[o + 4]); st.r2 = Int(bytes[o + 5])
        let b0 = bytes[o + 7], b1 = bytes[o + 8], b2 = bytes[o + 9]
        if b0 & 0x10 != 0 { p.insert("□") }
        if b0 & 0x20 != 0 { p.insert("✕") }
        if b0 & 0x40 != 0 { p.insert("○") }
        if b0 & 0x80 != 0 { p.insert("△") }
        st.dpad = dpadName(Int(b0 & 0x0F))
        if b1 & 0x01 != 0 { p.insert("L1") }
        if b1 & 0x02 != 0 { p.insert("R1") }
        if b1 & 0x04 != 0 { p.insert("L2") }
        if b1 & 0x08 != 0 { p.insert("R2") }
        if b1 & 0x10 != 0 { p.insert("CREATE") }
        if b1 & 0x20 != 0 { p.insert("OPTIONS") }
        if b1 & 0x40 != 0 { p.insert("L3") }
        if b1 & 0x80 != 0 { p.insert("R3") }
        if b2 & 0x01 != 0 { p.insert("PS") }
        if b2 & 0x02 != 0 { p.insert("TOUCHPAD") }
        if b2 & 0x04 != 0 { p.insert("MUTE") }
    }

    st.pressed = p
    st.reports += 1
    st.lastReport = bytes
    return true
}

// MARK: - Sesión HID para modo "test"

final class Session {
    let device: IOHIDDevice
    let buffer: UnsafeMutablePointer<UInt8>
    let size = 128

    init?(device: IOHIDDevice) {
        self.device = device
        self.buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: size)
        self.buffer.initialize(repeating: 0, count: size)
        IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    deinit { buffer.deallocate() }
}

final class AppState {
    var latest = PadState()
}

var state = AppState()
var sessions: [Session] = []
var shouldQuit = false

let reportCallback: IOHIDReportCallback = { context, _, sender, _, reportID, report, reportLength in
    guard let context, let sender else { return }
    let app = Unmanaged<AppState>.fromOpaque(context).takeUnretainedValue()
    let body = [UInt8](UnsafeBufferPointer(start: report, count: reportLength))
    var bytes = [UInt8](repeating: 0, count: body.count + 1)
    bytes[0] = UInt8(reportID & 0xFF)
    for (i, b) in body.enumerated() { bytes[i + 1] = b }

    let dev = Unmanaged<IOHIDDevice>.fromOpaque(sender).takeUnretainedValue()
    let vendor = intProp(dev, kIOHIDVendorIDKey) ?? 0
    let product = intProp(dev, kIOHIDProductIDKey) ?? 0

    var st = app.latest
    st.name = strProp(dev, kIOHIDProductKey) ?? "Mando"
    st.vendor = vendor
    st.product = product
    st.kind = padKind(vendor: vendor, product: product)
    st.transport = strProp(dev, kIOHIDTransportKey) ?? "—"
    if parseReport(bytes, kind: st.kind, into: &st) {
        app.latest = st
    }
}

// MARK: - Terminal

struct RawTerminal {
    var original = termios()

    init?() {
        guard tcgetattr(STDIN_FILENO, &original) == 0 else { return nil }
        var t = original
        t.c_lflag &= ~(UInt(ICANON) | UInt(ECHO))
        t.c_cc.16 = 0 // VMIN
        t.c_cc.17 = 0 // VTIME
        guard tcsetattr(STDIN_FILENO, TCSANOW, &t) == 0 else { return nil }
    }

    func restore() {
        var t = original
        tcsetattr(STDIN_FILENO, TCSANOW, &t)
    }
}

func bar(_ value: Int, width: Int = 12) -> String {
    let filled = max(0, min(width, Int((Double(value) / 255.0 * Double(width)).rounded())))
    return String(repeating: "█", count: filled) + String(repeating: "·", count: width - filled)
}

func stick(_ x: Int, _ y: Int) -> [String] {
    let dx = (x - 128) / 32
    let dy = (128 - y) / 32
    var grid = Array(repeating: Array(repeating: "·", count: 5), count: 5)
    grid[2][2] = "+"
    let cx = max(0, min(4, 2 + dx))
    let cy = max(0, min(4, 2 + dy))
    if cx != 2 || cy != 2 { grid[cy][cx] = "O" }
    var rows: [String] = []
    for (idx, row) in grid.enumerated() {
        let line: String = row.joined(separator: " ")
        if idx == 2 {
            rows.append(line + "   (\(x),\(y))")
        } else {
            rows.append(line + "   " + String(repeating: " ", count: 10))
        }
    }
    return rows
}

func render() -> String {
    let st = state.latest
    var lines: [String] = []
    lines.append("\u{1B}[1mmandops\u{1B}[0m — prueba de mando (Q para salir)")
    lines.append("")
    lines.append("  Mando: \(st.name)")
    lines.append("  Tipo:  \(st.kind.label)   IDs: \(String(format: "%04x:%04x", st.vendor, st.product))   Conexión: \(st.transport)")
    lines.append("  Informes recibidos: \(st.reports)   (último ID: 0x\(String(format: "%02x", st.reportID)))")
    lines.append("")

    let left = stick(st.lx, st.ly)
    let right = stick(st.rx, st.ry)
    for i in 0..<left.count {
        let l: String = left[i]
        let r: String = right[i]
        lines.append("  " + l + "      " + r)
    }
    lines.append("")
    lines.append("  L2 [" + bar(st.l2) + "] \(st.l2)")
    lines.append("  R2 [" + bar(st.r2) + "] \(st.r2)")
    lines.append("")
    lines.append("  Cruceta: \(st.dpad)")
    let pressed = st.pressed.sorted().joined(separator: "  ")
    lines.append("  Botones: \(pressed.isEmpty ? "—" : pressed)")
    lines.append("")
    if st.reports == 0 {
        lines.append("  \u{1B}[33mSin datos todavía: comprueba que el mando está encendido y emparejado,\u{1B}[0m")
        lines.append("  \u{1B}[33my que Terminal/Ghostty tiene permiso de \"Monitorización de entrada\".\u{1B}[0m")
    }
    return lines.map { $0 + "\u{1B}[K" }.joined(separator: "\n")
}

// MARK: - Comandos

func cmdList() {
    let manager = makeManager()
    let list = devices(from: manager)
    if list.isEmpty {
        print("No se detecta ningún mando conectado al Mac.")
        print("")
        print("Para emparejar un DualShock 4 por Bluetooth:")
        print("  1. Enciende el Mac con el Bluetooth activo.")
        print("  2. Mantén pulsados SHARE + botón PS hasta que la barra de luz parpadee rápido.")
        print("  3. Aparecerá como \"Wireless Controller\" en Ajustes del Sistema > Bluetooth.")
        print("")
        print("Para usarlo por cable: conéctalo con un cable micro-USB/USB-C al Mac.")
        exit(1)
    }
    print("Mandos detectados (\(list.count)):")
    print("")
    print("  " + pad("Nombre", 34) + pad("Tipo", 20) + pad("IDs", 11) + "Conexión")
    for d in list {
        let name = strProp(d, kIOHIDProductKey) ?? "(sin nombre)"
        let vendor = intProp(d, kIOHIDVendorIDKey) ?? 0
        let product = intProp(d, kIOHIDProductIDKey) ?? 0
        let transport = strProp(d, kIOHIDTransportKey) ?? "—"
        let kind = padKind(vendor: vendor, product: product)
        let ids = String(format: "%04x:%04x", vendor, product)
        print("  " + pad(name, 34) + pad(kind.label, 20) + pad(ids, 11) + transport)
    }
    print("")
    if list.contains(where: { padKind(vendor: intProp($0, kIOHIDVendorIDKey) ?? 0,
                                      product: intProp($0, kIOHIDProductIDKey) ?? 0) == .ds4 }) {
        print("✔ Hay un mando de PS4 conectado al Mac.")
        print("  · Con el puente ciego (./mandops bridge) también sirve en juegos de PS5:")
        print("    el vídeo de la consola sale por HDMI y el Mac solo reenvía los botones.")
        print("  · Conectado directamente a la consola, solo funciona en juegos de PS4.")
    }
}

func cmdTest() {
    let manager = makeManager()
    let found = devices(from: manager)

    guard let term = RawTerminal() else {
        eprint("No se pudo preparar la terminal.")
        exit(1)
    }

    signal(SIGINT, SIG_IGN)
    writeRaw("\u{1B}[?25l")

    for d in found {
        if let s = Session(device: d) {
            IOHIDDeviceRegisterInputReportCallback(s.device, s.buffer, s.size, reportCallback,
                                                  Unmanaged.passUnretained(state).toOpaque())
            IOHIDDeviceScheduleWithRunLoop(s.device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
            sessions.append(s)
        }
    }

    let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { _ in
        var buf = [UInt8](repeating: 0, count: 16)
        let n = read(STDIN_FILENO, &buf, buf.count)
        if n > 0 {
            for b in buf[0..<n] where b == 0x71 || b == 0x51 || b == 0x03 { // q, Q, Ctrl-C
                shouldQuit = true
            }
        }
        if shouldQuit { CFRunLoopStop(CFRunLoopGetCurrent()); return }
        writeRaw("\u{1B}[H" + render() + "\n")
    }
    RunLoop.current.add(timer, forMode: .common)

    writeRaw("\u{1B}[2J")
    CFRunLoopRun()

    timer.invalidate()
    for s in sessions {
        IOHIDDeviceUnscheduleFromRunLoop(s.device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDDeviceClose(s.device, IOOptionBits(kIOHIDOptionsTypeNone))
    }
    writeRaw("\u{1B}[?25h\n")
    term.restore()
    print("Fin de la prueba.")
}

func openApp(paths: [String], name: String) -> Bool {
    for p in paths where FileManager.default.fileExists(atPath: p) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = [p]
        try? task.run()
        return true
    }
    return false
}

let remotePlayPaths = [
    "/Applications/PS Remote Play.app",
    NSHomeDirectory() + "/Applications/PS Remote Play.app",
]
let chiakiPaths = ["/Applications/chiaki-ng.app"]

func activeDisplayCount() -> Int {
    var count: UInt32 = 0
    CGGetActiveDisplayList(0, nil, &count)
    return Int(count)
}

/// Abre la app de streaming disponible, prefiriendo la oficial (más simple).
@discardableResult
func launchStreamingApp() -> String? {
    if openApp(paths: remotePlayPaths, name: "PS Remote Play") { return "PS Remote Play" }
    if openApp(paths: chiakiPaths, name: "chiaki-ng") { return "chiaki-ng" }
    return nil
}

let chiakiBin = "/Applications/chiaki-ng.app/Contents/MacOS/chiaki"
let chiakiPrefsDir = NSHomeDirectory() + "/Library/Preferences"
let chiakiDefaultPlist = chiakiPrefsDir + "/com.chiaki.Chiaki.plist"
let chiakiBridgePlist = chiakiPrefsDir + "/com.chiaki.Chiaki-bridge.plist"

func readPlist(_ path: String) -> [String: Any] {
    guard let data = FileManager.default.contents(atPath: path),
          let obj = try? PropertyListSerialization.propertyList(from: data, format: nil),
          let dict = obj as? [String: Any] else {
        return [:]
    }
    return dict
}

func writePlist(_ dict: [String: Any], to path: String) -> Bool {
    guard let data = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
        return false
    }
    do {
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
        // Refresca la caché de cfprefsd para que QSettings lea los valores al instante.
        let sync = Process()
        sync.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        sync.arguments = ["read", path]
        sync.standardOutput = FileHandle.nullDevice
        sync.standardError = FileHandle.nullDevice
        try? sync.run()
        sync.waitUntilExit()
        return true
    } catch {
        return false
    }
}

/// Crea o actualiza el perfil "bridge" de chiaki-ng:
/// - audio_video_disabled = 3 (CHIAKI_AUDIO_VIDEO_DISABLED: sin vídeo ni audio)
/// - resolución 360p, 30 fps, bitrate mínimo por si la consola negocia perfil mínimo
/// - allow_joystick_background_events = true (el mando funciona aunque la ventana no esté en foco)
/// - hereda hosts registrados/manuales del perfil por defecto si el perfil bridge aún no los tiene
func configureBridgeProfile() -> (ok: Bool, hostIP: String?, registeredCount: Int) {
    let base = readPlist(chiakiDefaultPlist)
    var bridge = readPlist(chiakiBridgePlist)

    let bridgeHasHosts = ((bridge["registered_hosts.size"] as? Int) ?? 0) > 0
        || ((bridge["manual_hosts.size"] as? Int) ?? 0) > 0

    if !bridgeHasHosts {
        for (k, v) in base {
            if k.hasPrefix("registered_hosts.") || k.hasPrefix("manual_hosts.") || k.hasPrefix("controller_mappings.") {
                bridge[k] = v
            }
        }
    }

    bridge["version"] = 2
    bridge["settings.audio_video_disabled"] = 3       // 3 = sin audio ni vídeo (solo mando)
    bridge["settings.resolution_local_ps5"] = "360p"
    bridge["settings.fps_local_ps5"] = 60             // 60 Hz de ciclo en la consola
    bridge["settings.bitrate_local_ps5"] = 500        // bitrate mínimo para no saturar el WiFi
    bridge["settings.codec_local_ps5"] = "h264"
    bridge["settings.vsync"] = false
    bridge["settings.allow_joystick_background_events"] = true
    bridge["settings.start_mic_unmuted"] = false
    bridge["settings.automatic_connect"] = true
    bridge["settings.log_verbose"] = false
    bridge["settings.rumble_haptics_intensity"] = 0   // Off: evita tráfico extra USB al mando
    bridge["settings.idr_on_fec_failure"] = false

    let saved = writePlist(bridge, to: chiakiBridgePlist)

    // Desactivar App Nap de macOS para chiaki-ng: si entra en App Nap, macOS frena el
    // QTimer de lectura del mando de 4 ms a 100–200 ms cuando la ventana no tiene vídeo.
    let nap = Process()
    nap.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
    nap.arguments = ["write", "org.streetpea.chiaking", "NSAppSleepDisabled", "-bool", "YES"]
    nap.standardOutput = FileHandle.nullDevice
    nap.standardError = FileHandle.nullDevice
    try? nap.run()
    nap.waitUntilExit()

    let regCount = (bridge["registered_hosts.size"] as? Int) ?? 0
    let hostIP = bridge["manual_hosts.1.host"] as? String
    return (saved, hostIP, regCount)
}

func measurePingMs(host: String) -> String? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/sbin/ping")
    p.arguments = ["-c", "3", "-W", "800", host]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do {
        try p.run()
        p.waitUntilExit()
    } catch { return nil }
    let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    for line in text.split(separator: "\n") where line.contains("min/avg/max") {
        let parts = line.split(separator: "=")
        if parts.count >= 2 {
            let nums = parts[1].trimmingCharacters(in: .whitespaces).split(separator: "/")
            if nums.count >= 2 { return String(nums[1]) }
        }
    }
    return nil
}

func chiakiRegisteredNicknames(profile: String) -> [String] {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: chiakiBin)
    p.arguments = ["--profile", profile, "list"]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do {
        try p.run()
        p.waitUntilExit()
    } catch { return [] }
    let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return text.split(separator: "\n").compactMap { raw in
        var s = String(raw).trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("Host:") {
            s = String(s.dropFirst("Host:".count)).trimmingCharacters(in: .whitespaces)
        }
        return s.isEmpty ? nil : s
    }
}

func stopExistingChiaki() {
    for args in [["-f", "chiaki-ng.app/Contents/MacOS/chiaki"], ["-9", "-f", "chiaki-ng.app/Contents/MacOS/chiaki"]] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        usleep(250_000)
    }
}

func cmdBridge(dryRun: Bool = false) {
    print("============================================================")
    print("  PUENTE CIEGO — mando de PS4 → Mac → PS5 (mirando la tele)")
    print("============================================================")
    print("")

    guard FileManager.default.isExecutableFile(atPath: chiakiBin) else {
        eprint("No encuentro chiaki-ng en /Applications/chiaki-ng.app.")
        eprint("Instálalo con:  brew install --cask streetpea/streetpea/chiaki-ng")
        exit(1)
    }

    // 1. Comprobar mandos conectados
    let manager = makeManager()
    let pads = devices(from: manager)
    if pads.isEmpty {
        print("⚠  No hay ningún mando conectado al Mac todavía.")
        print("   Conecta tu mando de PS4 por CABLE USB (menos retardo que Bluetooth)")
        print("   o emparéjalo por Bluetooth con SHARE + botón PS.")
    } else {
        for d in pads {
            let name = strProp(d, kIOHIDProductKey) ?? "Mando"
            let vendor = intProp(d, kIOHIDVendorIDKey) ?? 0
            let product = intProp(d, kIOHIDProductIDKey) ?? 0
            let transport = strProp(d, kIOHIDTransportKey) ?? "—"
            let kind = padKind(vendor: vendor, product: product)
            print("✔  Mando listo: \(name) (\(kind.label)) — conexión: \(transport)")
            if transport.lowercased().contains("bluetooth") {
                print("   Consejo: si notas cualquier retardo, enchúfalo por cable USB al Mac.")
            }
        }
    }
    print("")

    // 2. Configurar perfil exclusivo "bridge" de chiaki-ng (sin vídeo ni audio)
    let cfg = configureBridgeProfile()
    if cfg.ok {
        print("✔  Perfil \"bridge\" configurado en chiaki-ng:")
        print("   · Vídeo y audio desactivados en el Mac (solo se envían tus botones).")
        print("   · Mando activo en segundo plano (aunque minimices la ventana).")
        print("   · Tu configuración normal de chiaki-ng no se ha tocado.")
    } else {
        eprint("No pude escribir el perfil bridge en \(chiakiBridgePlist).")
        exit(1)
    }
    print("")

    // 3. Comprobar latencia a la PS5 si hay IP guardada
    if let ip = cfg.hostIP, !ip.isEmpty {
        print("Midiendo latencia local hasta tu PS5 (\(ip))…")
        if let avgStr = measurePingMs(host: ip), let avg = Double(avgStr) {
            print(String(format: "✔  Ping medio a la PS5: %.1f ms", avg))
            if avg > 20.0 {
                print("   ⚠  Ese ping es alto para red local (>20 ms).")
                print("      Motivo típico: la PS5 o el Mac en WiFi 2.4 GHz o en modo reposo.")
                print("      Para bajarlo: conecta la PS5 y el Mac por cable Ethernet")
                print("      o pásalos a WiFi 5 GHz cerca del router.")
            } else {
                print("   ✔  Ping bajo en la red local.")
                print("      Los botones igual recorren Mac → red → PS5: queda algo de latencia")
                print("      de entrada (menos con el mando por USB y la PS5 por cable).")
            }
        } else {
            print("⚠  La PS5 en \(ip) no responde al ping (puede estar apagada o en otra IP).")
        }
        print("")
    }

    // 4. Comprobar si ya está registrada en el perfil bridge
    let registered = chiakiRegisteredNicknames(profile: "bridge")
    let directConnect = !registered.isEmpty && (cfg.hostIP?.isEmpty == false)

    if registered.isEmpty {
        print("PASO ÚNICO (solo la primera vez):")
        print("  1. En la PS5: Ajustes > Sistema > Uso a distancia > Habilitar Uso a distancia.")
        print("     (Opcional: activa \"Ocultar estado de conexión\" para quitar el aviso en la tele).")
        print("  2. En la ventana de chiaki-ng que se va a abrir:")
        print("     · Haz doble clic en tu PS5.")
        print("     · Inicia sesión con tu cuenta PSN o pulsa \"PIN\" y mete el código de")
        print("       Ajustes > Sistema > Uso a distancia > Vincular dispositivo.")
        print("  3. En cuanto conecte: la ventana del Mac quedará en negro (es normal,")
        print("     hemos apagado el vídeo y el audio) y TU MANDO DE PS4 CONTROLARÁ LA PS5")
        print("     MIENTRAS MIRAS DIRECTAMENTE LA TELE.")
    } else if directConnect, let nick = registered.first, let ip = cfg.hostIP {
        print("✔  Consola registrada: \(nick) en \(ip)")
        print("   Conectando directamente en modo puente ciego…")
        print("   · La ventana del Mac quedará en negro (sin vídeo ni audio).")
        print("   · Mueve el mando de PS4 y mira la TELE: ya deberías controlar la PS5.")
        print("   · Para desconectar: cierra la ventana de chiaki-ng (Cmd+Q).")
    } else {
        print("✔  Consola(s) ya registrada(s): \(registered.joined(separator: ", "))")
        print("   Haz doble clic en tu PS5 para conectar. La ventana quedará en negro")
        print("   y podrás jugar mirando directamente la tele.")
    }
    print("")

    if dryRun {
        print("(Modo prueba: no se abre chiaki-ng.)")
        return
    }

    // Cerrar instancias antiguas de chiaki para que no se pisen el mando entre ellas.
    stopExistingChiaki()

    // Ejecutar bajo caffeinate (-i -m -s) para que macOS no frene los timers del mando ni el WiFi.
    let app = Process()
    app.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
    var env = ProcessInfo.processInfo.environment
    env["SDL_JOYSTICK_HIDAPI_PS4_RUMBLE"] = "0"
    app.environment = env
    if directConnect, let nick = registered.first, let ip = cfg.hostIP {
        print("Lanzando puente ciego a \(nick) (\(ip)): vídeo off en el Mac, mira la tele…")
        app.arguments = ["-i", "-m", "-s", chiakiBin, "--profile", "bridge", "stream", nick, ip]
    } else {
        print("Abriendo chiaki-ng en modo puente ciego…")
        app.arguments = ["-i", "-m", "-s", chiakiBin, "--profile", "bridge"]
    }
    app.standardOutput = FileHandle.nullDevice
    app.standardError = FileHandle.nullDevice
    do {
        try app.run()
    } catch {
        eprint("No se pudo abrir chiaki-ng: \(error.localizedDescription)")
        exit(1)
    }
}

func cmdPlay() {
    print("Puente por streaming: la PS5 se ve en el Mac y el mando de PS4 controla la consola.")
    print("")
    print("Preparación en la PS5 (una sola vez):")
    print("  Ajustes > Sistema > Uso a distancia > Habilitar Uso a distancia.")
    print("  Ajustes > Sistema > Ahorro de energía > Funciones disponibles en modo reposo:")
    print("  activa \"Mantener conexión a Internet\" y \"Activar PS5 desde la red\".")
    print("")
    print("Después:")
    print("  · App oficial PS Remote Play: inicia sesión con tu cuenta PSN (la misma de la")
    print("    consola) y elige PS5. Detecta la consola sola. El mando de PS4 funciona.")
    print("  · Si usas chiaki-ng: además hay que registrar la consola con un PIN.")
    print("")

    if let app = launchStreamingApp() {
        print("Abriendo \(app)…")
    } else {
        print("No tienes ninguna app de streaming instalada.")
        print("Descarga la oficial (gratis) desde:")
        print("  https://www.playstation.com/en-us/support/games/playstation-remote-play-on-pc-and-mac/")
        print("O instala chiaki-ng:  brew install --cask streetpea/streetpea/chiaki-ng")
    }
}

func cmdTV() {
    let displays = activeDisplayCount()
    print("Pantallas activas: \(displays)")
    print("")
    if displays >= 2 {
        print("✔ Hay una pantalla externa conectada: parece que el Mac está en la tele.")
        print("  En Ajustes del Sistema > Pantallas elige cómo quieres usarla:")
        print("  · \"Duplicar pantalla\" si quieres ver lo mismo que en el Mac.")
        print("  · Como pantalla extendida si prefieres el juego en la tele y el Mac libre.")
    } else {
        print("No se detecta una tele o pantalla externa.")
        print("Conecta el Mac a la tele con un cable HDMI (o un adaptador USB-C → HDMI)")
        print("y vuelve a ejecutar este comando.")
    }
    print("")
    print("Para bajar el retardo de ese streaming (no es el puente ciego):")
    print("  · Mac y PS5 por cable Ethernet (el WiFi añade latencia).")
    print("  · En la app de streaming: 1080p, 60 fps y calidad alta.")
    print("  · Cierra descargas y apps pesadas mientras juegas.")
    print("")
    if let app = launchStreamingApp() {
        print("Abriendo \(app)… Ponlo a pantalla completa en la tele.")
    } else {
        print("Instala PS Remote Play o chiaki-ng para continuar (ver ./mandops play).")
    }
}

func cmdSelfTest() {
    var failures = 0

    func check(_ name: String, _ got: String, _ want: String) {
        if got == want {
            print("  ok   \(name) = \(got)")
        } else {
            failures += 1
            print("  FAIL \(name): obtenido \(got), esperado \(want)")
        }
    }

    // --- DualShock 4 por USB (report 0x01): ✕ pulsado, stick izq a tope, L2 a 200
    var usb = [UInt8](repeating: 0, count: 64)
    usb[0] = 0x01
    usb[1] = 255; usb[2] = 128; usb[3] = 0; usb[4] = 128
    usb[5] = 0x02          // botón ✕
    usb[8] = 200           // gatillo L2 analógico
    var a = PadState()
    _ = parseReport(usb, kind: .ds4, into: &a)
    print("DualShock 4 por USB")
    check("stick izq X", "\(a.lx)", "255")
    check("stick der Y", "\(a.ry)", "128")
    check("L2", "\(a.l2)", "200")
    check("botones", a.pressed.sorted().joined(separator: " "), "✕")

    // --- DualShock 4 por Bluetooth (report 0x11, 2 bytes de cabecera extra)
    var bt = [UInt8](repeating: 0, count: 78)
    bt[0] = 0x11; bt[1] = 0xC0; bt[2] = 0x00
    bt[3] = 128; bt[4] = 128; bt[5] = 128; bt[6] = 128
    bt[7] = 0x40           // cruceta = 4 (abajo)
    bt[8] = 0x21           // bit0 L1 + bit5 OPTIONS
    var b = PadState()
    _ = parseReport(bt, kind: .ds4, into: &b)
    print("DualShock 4 por Bluetooth")
    check("cruceta", b.dpad, "↓")
    check("botones", b.pressed.sorted().joined(separator: " "), "L1 OPTIONS")

    // --- DualSense por USB (report 0x01)
    var ds5 = [UInt8](repeating: 0, count: 64)
    ds5[0] = 0x01
    ds5[1] = 0; ds5[2] = 255; ds5[3] = 128; ds5[4] = 128
    ds5[5] = 120; ds5[6] = 30
    ds5[8] = 0x80          // △
    ds5[9] = 0x02          // R1
    ds5[10] = 0x02         // touchpad
    var c = PadState()
    _ = parseReport(ds5, kind: .ds5, into: &c)
    print("DualSense por USB")
    check("stick izq", "\(c.lx),\(c.ly)", "0,255")
    check("gatillos", "\(c.l2),\(c.r2)", "120,30")
    check("botones", c.pressed.sorted().joined(separator: " "), "R1 TOUCHPAD △")

    print("")
    if failures == 0 {
        print("Todo correcto.")
    } else {
        print("\(failures) comprobación(es) fallida(s).")
        exit(1)
    }
}

func usage() {
    print("""
    mandops — mandos de PlayStation en el Mac

    Uso:
      ./mandops bridge  Puente ciego: mando de PS4 en el Mac, mirando la tele de la PS5 por HDMI
      ./mandops list    Lista los mandos conectados (PS4/PS5) y su tipo
      ./mandops test    Prueba en vivo botones, sticks y gatillos (Q para salir)
      ./mandops play    Abre PS Remote Play o chiaki-ng para jugar viendo el Mac
      ./mandops tv      Prepara el Mac conectado a la tele por HDMI

    La PS5 no acepta el DualShock 4 en juegos de PS5 si el mando va directo a la
    consola (sí en juegos de PS4). Con ./mandops bridge el mando va al Mac, chiaki-ng
    envía solo los botones (vídeo y audio apagados) y juegas mirando la tele por HDMI.
    Esos botones pasan por la red local: hay algo de latencia de entrada.
    ./mandops play abre el streaming con vídeo en la pantalla del Mac.
    """)
}

// MARK: - main

let args = Array(CommandLine.arguments.dropFirst())
let command = args.first ?? "help"

switch command {
case "bridge": cmdBridge(dryRun: args.contains("--dry-run"))
case "list": cmdList()
case "test": cmdTest()
case "play": cmdPlay()
case "tv": cmdTV()
case "selftest": cmdSelfTest()
case "help", "-h", "--help": usage()
default:
    eprint("Comando desconocido: \(command)\n")
    usage()
    exit(2)
}
