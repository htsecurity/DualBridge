import Foundation
import IOKit
import IOKit.hid

// MARK: - Modelo compartido de mando (usado tanto por la app SwiftUI como por el CLI)

enum PadKind: String {
    case ds4 = "DualShock 4 (PS4)"
    case ds5 = "DualSense (PS5)"
    case unknown = "Mando genérico"
}

func padKind(vendor: Int, product: Int) -> PadKind {
    guard vendor == 0x054C else { return .unknown }
    switch product {
    case 0x05C4, 0x09CC, 0x0BA0: return .ds4
    case 0x0CE6, 0x0DF2: return .ds5
    default: return .unknown
    }
}

struct PadState: Equatable {
    var connected = false
    var name = "Sin mando"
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
}

func strProp(_ d: IOHIDDevice, _ key: String) -> String? {
    IOHIDDeviceGetProperty(d, key as CFString) as? String
}

func intProp(_ d: IOHIDDevice, _ key: String) -> Int? {
    (IOHIDDeviceGetProperty(d, key as CFString) as? NSNumber)?.intValue
}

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

/// Decodifica informes HID de DualShock 4 (USB 0x01 / BT 0x11) y DualSense (USB 0x01 / BT 0x31).
/// bytes[0] debe contener el report ID.
func parseReport(_ bytes: [UInt8], kind: PadKind, into st: inout PadState) -> Bool {
    guard let id = bytes.first else { return false }
    st.reportID = id
    var p = Set<String>()

    switch kind {
    case .ds4, .unknown:
        var o = -1
        if id == 0x01 { o = 1 } else if id == 0x11 { o = 3 }
        guard o >= 0, bytes.count >= o + 9 else { return false }
        st.lx = Int(bytes[o]); st.ly = Int(bytes[o + 1])
        st.rx = Int(bytes[o + 2]); st.ry = Int(bytes[o + 3])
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
        var o = -1
        if id == 0x01 { o = 1 } else if id == 0x31 { o = 2 }
        guard o >= 0, bytes.count >= o + 10 else { return false }
        st.lx = Int(bytes[o]); st.ly = Int(bytes[o + 1])
        st.rx = Int(bytes[o + 2]); st.ry = Int(bytes[o + 3])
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

    st.connected = true
    st.pressed = p
    st.reports += 1
    return true
}

// MARK: - Monitor HID compartido (no roba el mando a chiaki-ng)

final class HIDMonitor: ObservableObject {
    @Published var state = PadState()

    private var manager: IOHIDManager?
    private var buffers: [IOHIDDevice: UnsafeMutablePointer<UInt8>] = [:]
    private let bufSize = 128
    private var latest = PadState()
    private var uiTimer: Timer?
    private let lock = NSLock()

    func start() {
        guard manager == nil else { return }
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [[String: Any]] = [
            [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x05],
            [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x04],
        ]
        IOHIDManagerSetDeviceMatchingMultiple(mgr, match as CFArray)

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { ctx, _, _, device in
            guard let ctx else { return }
            let mon = Unmanaged<HIDMonitor>.fromOpaque(ctx).takeUnretainedValue()
            mon.attach(device)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { ctx, _, _, device in
            guard let ctx else { return }
            let mon = Unmanaged<HIDMonitor>.fromOpaque(ctx).takeUnretainedValue()
            mon.detach(device)
        }, ctx)

        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = mgr

        // Publica cambios a 30 fps para no sobrecargar SwiftUI.
        uiTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.lock.lock()
            let snap = self.latest
            self.lock.unlock()
            if self.state != snap {
                self.state = snap
            }
        }
    }

    func stop() {
        uiTimer?.invalidate()
        uiTimer = nil
        for (dev, buf) in buffers {
            IOHIDDeviceUnscheduleFromRunLoop(dev, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            buf.deallocate()
        }
        buffers.removeAll()
        if let mgr = manager {
            IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
            manager = nil
        }
    }

    private func attach(_ device: IOHIDDevice) {
        if buffers[device] != nil { return }
        let vendor = intProp(device, kIOHIDVendorIDKey) ?? 0
        let product = intProp(device, kIOHIDProductIDKey) ?? 0
        let name = strProp(device, kIOHIDProductKey) ?? "Mando"
        let transport = strProp(device, kIOHIDTransportKey) ?? "—"
        let kind = padKind(vendor: vendor, product: product)

        lock.lock()
        latest.connected = true
        latest.name = name
        latest.vendor = vendor
        latest.product = product
        latest.kind = kind
        latest.transport = transport
        lock.unlock()

        // Apertura NO exclusiva (kIOHIDOptionsTypeNone) para que chiaki-ng siga recibiendo todo.
        IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: bufSize)
        buf.initialize(repeating: 0, count: bufSize)
        buffers[device] = buf

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, buf, bufSize, { ctx, _, sender, _, reportID, report, len in
            guard let ctx, let sender else { return }
            let mon = Unmanaged<HIDMonitor>.fromOpaque(ctx).takeUnretainedValue()
            let dev = Unmanaged<IOHIDDevice>.fromOpaque(sender).takeUnretainedValue()
            mon.handleReport(device: dev, reportID: UInt8(reportID & 0xFF), report: report, length: len)
        }, ctx)
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    private func detach(_ device: IOHIDDevice) {
        if let buf = buffers.removeValue(forKey: device) {
            IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
            buf.deallocate()
        }
        if buffers.isEmpty {
            lock.lock()
            latest = PadState()
            lock.unlock()
        }
    }

    private func handleReport(device: IOHIDDevice, reportID: UInt8, report: UnsafeMutablePointer<UInt8>, length: CFIndex) {
        var bytes = [UInt8](repeating: 0, count: length + 1)
        bytes[0] = reportID
        for i in 0..<length { bytes[i + 1] = report[i] }

        let vendor = intProp(device, kIOHIDVendorIDKey) ?? 0
        let product = intProp(device, kIOHIDProductIDKey) ?? 0
        let kind = padKind(vendor: vendor, product: product)

        lock.lock()
        latest.name = strProp(device, kIOHIDProductKey) ?? "Mando"
        latest.vendor = vendor
        latest.product = product
        latest.kind = kind
        latest.transport = strProp(device, kIOHIDTransportKey) ?? "—"
        _ = parseReport(bytes, kind: kind, into: &latest)
        lock.unlock()
    }
}

// MARK: - Autoprueba verificable desde CLI

func runSelfTest() -> Bool {
    var ok = true
    func check(_ name: String, _ got: String, _ want: String) {
        if got == want {
            print("  ok   \(name) = \(got)")
        } else {
            ok = false
            print("  FAIL \(name): obtenido \(got), esperado \(want)")
        }
    }

    var usb = [UInt8](repeating: 0, count: 64)
    usb[0] = 0x01; usb[1] = 255; usb[2] = 128; usb[3] = 0; usb[4] = 128
    usb[5] = 0x02; usb[8] = 200
    var a = PadState()
    _ = parseReport(usb, kind: .ds4, into: &a)
    print("DualShock 4 por USB")
    check("stick izq X", "\(a.lx)", "255")
    check("L2", "\(a.l2)", "200")
    check("botones", a.pressed.sorted().joined(separator: " "), "✕")

    var bt = [UInt8](repeating: 0, count: 78)
    bt[0] = 0x11; bt[1] = 0xC0; bt[2] = 0x00
    bt[3] = 128; bt[4] = 128; bt[5] = 128; bt[6] = 128
    bt[7] = 0x40; bt[8] = 0x21
    var b = PadState()
    _ = parseReport(bt, kind: .ds4, into: &b)
    print("DualShock 4 por Bluetooth")
    check("cruceta", b.dpad, "↓")
    check("botones", b.pressed.sorted().joined(separator: " "), "L1 OPTIONS")

    var ds5 = [UInt8](repeating: 0, count: 64)
    ds5[0] = 0x01; ds5[1] = 0; ds5[2] = 255; ds5[3] = 128; ds5[4] = 128
    ds5[5] = 120; ds5[6] = 30; ds5[8] = 0x80; ds5[9] = 0x02; ds5[10] = 0x02
    var c = PadState()
    _ = parseReport(ds5, kind: .ds5, into: &c)
    print("DualSense por USB")
    check("stick izq", "\(c.lx),\(c.ly)", "0,255")
    check("gatillos", "\(c.l2),\(c.r2)", "120,30")
    check("botones", c.pressed.sorted().joined(separator: " "), "R1 TOUCHPAD △")

    return ok
}
