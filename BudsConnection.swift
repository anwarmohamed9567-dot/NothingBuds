import Foundation
import IOBluetooth
import SwiftUI

/// Talks to paired Nothing earbuds over classic Bluetooth RFCOMM using IOBluetooth.
@MainActor
final class BudsConnection: NSObject, ObservableObject {
    enum State: Equatable { case disconnected, connecting, connected, failed(String) }

    @Published var state: State = .disconnected
    @Published var deviceName: String = "No device"
    @Published var battery = Battery()
    @Published var mode: NoiseMode?
    @Published var pairedNothingDevices: [IOBluetoothDevice] = []
    @Published var log: [String] = []

    /// Ear (2) is reported on RFCOMM channel 15; other models may differ. Editable in Settings.
    @AppStorage("rfcommChannel") var channel: Int = 15

    private var device: IOBluetoothDevice?
    private var rfcomm: IOBluetoothRFCOMMChannel?
    private var buffer: [UInt8] = []
    private var seq: UInt8 = 0x40

    override init() {
        super.init()
        refreshDevices()
    }

    func refreshDevices() {
        let all = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
        pairedNothingDevices = all.filter {
            let n = ($0.name ?? "").lowercased()
            return n.contains("nothing") || n.contains("ear") || n.contains("cmf")
        }
        if device == nil, let first = pairedNothingDevices.first(where: { $0.isConnected() }) ?? pairedNothingDevices.first {
            deviceName = first.name ?? "Earbuds"
        }
    }

    func connect(to target: IOBluetoothDevice? = nil) {
        guard let d = target ?? pairedNothingDevices.first(where: { $0.isConnected() }) ?? pairedNothingDevices.first else {
            state = .failed("No paired Nothing earbuds found. Pair them in System Settings › Bluetooth first.")
            return
        }
        device = d
        deviceName = d.name ?? "Earbuds"
        state = .connecting
        var ch: IOBluetoothRFCOMMChannel?
        let r = d.openRFCOMMChannelAsync(&ch, withChannelID: BluetoothRFCOMMChannelID(channel), delegate: self)
        if r != kIOReturnSuccess {
            state = .failed("Could not open RFCOMM channel \(channel) (code \(r)). Is the Nothing X app or another client connected?")
        } else {
            rfcomm = ch
        }
    }

    func disconnect() {
        rfcomm?.close()
        device?.closeConnection()
        rfcomm = nil
        state = .disconnected
    }

    func setMode(_ m: NoiseMode) {
        send(Frame(command: Command.setANC, sequence: nextSeq(), payload: [0x01, m.rawValue, 0x00]))
        mode = m
    }

    func requestBattery() {
        send(Frame(command: Command.readBattery, sequence: nextSeq(), payload: []))
    }

    func sendRaw(hex: String) {
        let clean = hex.replacingOccurrences(of: "[^0-9A-Fa-f]", with: "", options: .regularExpression)
        guard clean.count % 2 == 0, !clean.isEmpty else { append("Invalid hex"); return }
        var bytes: [UInt8] = []
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let next = clean.index(idx, offsetBy: 2)
            if let b = UInt8(clean[idx..<next], radix: 16) { bytes.append(b) }
            idx = next
        }
        write(Data(bytes))
    }

    private func nextSeq() -> UInt8 { seq = seq &+ 1; return seq }

    private func send(_ frame: Frame) { write(frame.encoded()) }

    private func write(_ data: Data) {
        guard let rfcomm, state == .connected else { append("Not connected"); return }
        append("→ " + data.hex)
        var bytes = [UInt8](data)
        let r = rfcomm.writeSync(&bytes, length: UInt16(bytes.count))
        if r != kIOReturnSuccess { append("write error \(r)") }
    }

    fileprivate func append(_ s: String) {
        log.append(s)
        if log.count > 200 { log.removeFirst(log.count - 200) }
    }
}

extension BudsConnection: IOBluetoothRFCOMMChannelDelegate {
    nonisolated func rfcommChannelOpenComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!, status error: IOReturn) {
        Task { @MainActor in
            if error == kIOReturnSuccess {
                self.state = .connected
                self.append("Connected on channel \(self.channel)")
                self.requestBattery()
            } else {
                self.state = .failed("Connection failed (code \(error)). Try a different RFCOMM channel in Settings.")
            }
        }
    }

    nonisolated func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!, data dataPointer: UnsafeMutableRawPointer!, length dataLength: Int) {
        let bytes = [UInt8](UnsafeBufferPointer(start: dataPointer.assumingMemoryBound(to: UInt8.self), count: dataLength))
        Task { @MainActor in
            self.append("← " + Data(bytes).hex)
            self.buffer += bytes
            let parsed = Frame.parse(self.buffer)
            self.buffer = parsed.rest
            for f in parsed.frames {
                if let b = f.decodeBattery() { self.battery = b }
            }
        }
    }

    nonisolated func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        Task { @MainActor in self.state = .disconnected; self.rfcomm = nil }
    }
}

extension Data {
    var hex: String { map { String(format: "%02x", $0) }.joined(separator: " ") }
}
