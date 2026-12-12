import Foundation
import Darwin

enum BridgePhase: Equatable {
    case idle
    case connecting
    case connected
    case needsRegistration
    case missingChiaki
    case error(String)
}

final class BridgeEngine: ObservableObject {
    @Published var phase: BridgePhase = .idle
    @Published var consoleName: String = "PS5"
    @Published var consoleIP: String = ""
    @Published var isRegistered: Bool = false
    @Published var pingMs: Double? = nil
    @Published var pingHistory: [Double] = []
    @Published var elapsedSeconds: Int = 0
    @Published var vpnWarning: Bool = false
    @Published var statusNote: String = "Listo para conectar"

    static let chiakiBin = "/Applications/chiaki-ng.app/Contents/MacOS/chiaki"
    static let prefsDir = NSHomeDirectory() + "/Library/Preferences"
    static let defaultPlist = prefsDir + "/com.chiaki.Chiaki.plist"
    static let bridgePlist = prefsDir + "/com.chiaki.Chiaki-bridge.plist"

    private var bridgeProcess: Process?
    private var monitorTimer: Timer?
    private var pingTimer: Timer?
    private var sessionStart: Date?
    private let bgQueue = DispatchQueue(label: "dualbridge.engine", qos: .utility)

    func bootstrap() {
        refreshStatus()
        // Si ya había un chiaki --profile bridge stream corriendo al abrir la app, sincronizamos el estado.
        if isChiakiStreamRunning() {
            sessionStart = Date()
            phase = .connected
            statusNote = "Puente activo — mira tu televisor"
            startLiveTimers()
        } else {
            startIdlePing()
        }
    }

    func refreshStatus() {
        guard FileManager.default.isExecutableFile(atPath: Self.chiakiBin) else {
            phase = .missingChiaki
            statusNote = "Instala chiaki-ng para activar el puente"
            return
        }
        bgQueue.async {
            let cfg = self.readBridgeInfo()
            let vpn = self.detectActiveVPN()
            let discovered = self.discoverPS5()
            let finalIP = discovered?.ip ?? cfg.ip ?? ""
            let finalName = cfg.registeredNickname ?? discovered?.name ?? "PS5"
            let reg = cfg.registeredNickname != nil

            DispatchQueue.main.async {
                self.consoleName = finalName
                self.consoleIP = finalIP
                self.isRegistered = reg
                self.vpnWarning = vpn
                if self.phase == .idle || self.phase == .needsRegistration {
                    if !reg {
                        self.phase = .needsRegistration
                        self.statusNote = "Primera vez: registra tu PS5 en chiaki-ng"
                    } else {
                        self.phase = .idle
                        self.statusNote = finalIP.isEmpty ? "Buscando tu PS5 en la red…" : "Listo · \(finalName) en \(finalIP)"
                    }
                }
            }
            if !finalIP.isEmpty {
                self.samplePing(ip: finalIP)
            }
        }
    }

    func connect() {
        guard FileManager.default.isExecutableFile(atPath: Self.chiakiBin) else {
            phase = .missingChiaki
            return
        }
        phase = .connecting
        statusNote = "Aplicando perfil puente (vídeo y audio off)…"

        bgQueue.async {
            let ok = self.writeLowLatencyProfile(discoveredIP: self.consoleIP)
            guard ok else {
                DispatchQueue.main.async {
                    self.phase = .error("No pude escribir el perfil bridge de chiaki-ng.")
                }
                return
            }

            let info = self.readBridgeInfo()
            let ip = !self.consoleIP.isEmpty ? self.consoleIP : (info.ip ?? "")
            self.stopExistingChiaki()

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            var env = ProcessInfo.processInfo.environment
            env["SDL_JOYSTICK_HIDAPI_PS4_RUMBLE"] = "0"
            proc.environment = env

            let direct = (info.registeredNickname != nil && !ip.isEmpty)
            if direct, let nick = info.registeredNickname {
                proc.arguments = ["-i", "-m", "-s", Self.chiakiBin, "--profile", "bridge", "stream", nick, ip]
            } else {
                proc.arguments = ["-i", "-m", "-s", Self.chiakiBin, "--profile", "bridge"]
            }
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice

            do {
                try proc.run()
            } catch {
                DispatchQueue.main.async {
                    self.phase = .error("Error al lanzar chiaki-ng: \(error.localizedDescription)")
                }
                return
            }

            DispatchQueue.main.async {
                self.bridgeProcess = proc
                self.sessionStart = Date()
                self.elapsedSeconds = 0
                if direct {
                    self.phase = .connected
                    self.statusNote = "Puente activo — juega mirando tu televisor"
                } else {
                    self.phase = .needsRegistration
                    self.statusNote = "Registra tu PS5 en la ventana de chiaki-ng y vuelve a pulsar Conectar"
                }
                self.startLiveTimers()
            }
        }
    }

    func disconnect() {
        stopTimers()
        bgQueue.async {
            self.stopExistingChiaki()
            DispatchQueue.main.async {
                self.bridgeProcess = nil
                self.sessionStart = nil
                self.elapsedSeconds = 0
                self.phase = self.isRegistered ? .idle : .needsRegistration
                self.statusNote = "Puente desconectado"
                self.startIdlePing()
            }
        }
    }

    func openChiakiSetup() {
        bgQueue.async {
            _ = self.writeLowLatencyProfile(discoveredIP: self.consoleIP)
            self.stopExistingChiaki()
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: Self.chiakiBin)
            proc.arguments = ["--profile", "bridge"]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try? proc.run()
        }
    }

    // MARK: - Timers en vivo

    private func startIdlePing() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            guard let self, !self.consoleIP.isEmpty else { return }
            let ip = self.consoleIP
            self.bgQueue.async { self.samplePing(ip: ip) }
        }
    }

    private func startLiveTimers() {
        stopTimers()
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if let start = self.sessionStart {
                self.elapsedSeconds = Int(Date().timeIntervalSince(start))
            }
            self.bgQueue.async {
                let alive = self.isChiakiRunning()
                if !alive {
                    DispatchQueue.main.async {
                        if self.phase == .connected {
                            self.disconnect()
                        }
                    }
                }
            }
        }
        pingTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self, !self.consoleIP.isEmpty else { return }
            let ip = self.consoleIP
            self.bgQueue.async { self.samplePing(ip: ip) }
        }
    }

    private func stopTimers() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        pingTimer?.invalidate()
        pingTimer = nil
    }

    // MARK: - Plist del perfil bridge (vídeo y audio desactivados en el Mac)

    private func readPlist(_ path: String) -> [String: Any] {
        guard let data = FileManager.default.contents(atPath: path),
              let obj = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dict = obj as? [String: Any] else { return [:] }
        return dict
    }

    private func readBridgeInfo() -> (registeredNickname: String?, ip: String?) {
        let bridge = readPlist(Self.bridgePlist)
        let base = readPlist(Self.defaultPlist)
        let nick = (bridge["registered_hosts.1.server_nickname"] as? String)
            ?? (base["registered_hosts.1.server_nickname"] as? String)
        let ip = (bridge["manual_hosts.1.host"] as? String)
            ?? (base["manual_hosts.1.host"] as? String)
        return (nick, ip)
    }

    private func writeLowLatencyProfile(discoveredIP: String) -> Bool {
        let base = readPlist(Self.defaultPlist)
        var bridge = readPlist(Self.bridgePlist)

        let bridgeHasHosts = ((bridge["registered_hosts.size"] as? Int) ?? 0) > 0
            || ((bridge["manual_hosts.size"] as? Int) ?? 0) > 0
        if !bridgeHasHosts {
            for (k, v) in base {
                if k.hasPrefix("registered_hosts.") || k.hasPrefix("manual_hosts.") || k.hasPrefix("controller_mappings.") {
                    bridge[k] = v
                }
            }
        }
        if !discoveredIP.isEmpty {
            bridge["manual_hosts.size"] = max((bridge["manual_hosts.size"] as? Int) ?? 0, 1)
            bridge["manual_hosts.1.host"] = discoveredIP
            if bridge["manual_hosts.1.id"] == nil { bridge["manual_hosts.1.id"] = 0 }
            if bridge["manual_hosts.1.registered"] == nil { bridge["manual_hosts.1.registered"] = false }
        }

        bridge["version"] = 2
        bridge["settings.audio_video_disabled"] = 3       // Sin audio ni vídeo en el Mac
        bridge["settings.resolution_local_ps5"] = "360p"
        bridge["settings.fps_local_ps5"] = 60             // 60 Hz de ciclo
        bridge["settings.bitrate_local_ps5"] = 500        // Bitrate mínimo
        bridge["settings.codec_local_ps5"] = "h264"
        bridge["settings.vsync"] = false
        bridge["settings.allow_joystick_background_events"] = true
        bridge["settings.start_mic_unmuted"] = false
        bridge["settings.automatic_connect"] = true
        bridge["settings.log_verbose"] = false
        bridge["settings.rumble_haptics_intensity"] = 0
        bridge["settings.idr_on_fec_failure"] = false

        guard let data = try? PropertyListSerialization.data(fromPropertyList: bridge, format: .binary, options: 0) else {
            return false
        }
        do {
            try data.write(to: URL(fileURLWithPath: Self.bridgePlist), options: .atomic)
            runQuiet("/usr/bin/defaults", ["read", Self.bridgePlist])
            runQuiet("/usr/bin/defaults", ["write", "org.streetpea.chiaking", "NSAppSleepDisabled", "-bool", "YES"])
            return true
        } catch {
            return false
        }
    }

    // MARK: - Red, procesos y descubrimiento de PS5

    private func runQuiet(_ exe: String, _ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
    }

    private func stopExistingChiaki() {
        runQuiet("/usr/bin/pkill", ["-f", "chiaki-ng.app/Contents/MacOS/chiaki"])
        usleep(250_000)
        runQuiet("/usr/bin/pkill", ["-9", "-f", "chiaki-ng.app/Contents/MacOS/chiaki"])
        usleep(150_000)
    }

    private func isChiakiRunning() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-f", "chiaki-ng.app/Contents/MacOS/chiaki"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private func isChiakiStreamRunning() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-f", "chiaki --profile bridge stream"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private func detectActiveVPN() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-fi", "Surfshark|NordVPN|ExpressVPN|Mullvad|WireGuard"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private func samplePing(ip: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/sbin/ping")
        p.arguments = ["-c", "1", "-W", "600", ip]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
        } catch { return }
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        var value: Double? = nil
        if let range = out.range(of: "time=") {
            let tail = out[range.upperBound...]
            if let sp = tail.firstIndex(of: " ") {
                value = Double(tail[..<sp])
            }
        }
        DispatchQueue.main.async {
            if let v = value {
                self.pingMs = v
                self.pingHistory.append(v)
                if self.pingHistory.count > 24 { self.pingHistory.removeFirst() }
            }
        }
    }

    /// Descubre PS5 en la LAN mediante protocolo oficial UDP puerto 9302.
    private func discoverPS5() -> (name: String, ip: String)? {
        guard let (localIP, bcastIP) = primaryLANAddress() else { return nil }
        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
        var tv = timeval(tv_sec: 1, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var bindAddr = sockaddr_in()
        bindAddr.sin_family = sa_family_t(AF_INET)
        bindAddr.sin_port = 0
        inet_pton(AF_INET, localIP, &bindAddr.sin_addr)
        let bound = withUnsafePointer(to: &bindAddr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { return nil }

        var dst = sockaddr_in()
        dst.sin_family = sa_family_t(AF_INET)
        dst.sin_port = UInt16(9302).bigEndian
        inet_pton(AF_INET, bcastIP, &dst.sin_addr)

        let payload = Array("SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n".utf8)
        _ = withUnsafePointer(to: &dst) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { ptr in
                sendto(fd, payload, payload.count, 0, ptr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        var buf = [UInt8](repeating: 0, count: 2048)
        var src = sockaddr_in()
        var srcLen = socklen_t(MemoryLayout<sockaddr_in>.size)
        let n = withUnsafeMutablePointer(to: &src) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { ptr in
                recvfrom(fd, &buf, buf.count, 0, ptr, &srcLen)
            }
        }
        guard n > 0 else { return nil }

        var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        inet_ntop(AF_INET, &src.sin_addr, &ipBuf, socklen_t(INET_ADDRSTRLEN))
        let ip = String(cString: ipBuf)
        let text = String(decoding: buf[0..<n], as: UTF8.self)
        var hostName = "PS5"
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.lowercased().hasPrefix("host-name:") {
                hostName = String(trimmed.dropFirst("host-name:".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        return (hostName, ip)
    }

    private func primaryLANAddress() -> (ip: String, broadcast: String)? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            let name = String(cString: cur.pointee.ifa_name)
            if (flags & IFF_UP) != 0, (flags & IFF_BROADCAST) != 0, name.hasPrefix("en"),
               let addr = cur.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
               let dst = cur.pointee.ifa_dstaddr {
                var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                var bcBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                var a = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                var b = dst.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                inet_ntop(AF_INET, &a, &ipBuf, socklen_t(INET_ADDRSTRLEN))
                inet_ntop(AF_INET, &b, &bcBuf, socklen_t(INET_ADDRSTRLEN))
                let ip = String(cString: ipBuf)
                if !ip.hasPrefix("169.254.") {
                    return (ip, String(cString: bcBuf))
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return nil
    }
}
