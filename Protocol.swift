import Foundation

// MARK: - Nothing earbuds wire protocol (community reverse-engineered, unofficial)
//
// Frame layout (little-endian):
//   55 | flags(60) | 01 | command(2) | payloadLength(2) | sequence(1) | payload... | crc16(2)
//
// Example (Ear (2), ANC High):
//   55 60 01 0f f0 03 00 cf 01 01 00 e6 6f
//   command = 0xF00F, length = 3, seq = 0xCF, payload = 01 <mode> 00
//
// ⚠️ The CRC algorithm below could NOT be verified against the published sample
// frames. If commands are ignored by your buds, the checksum is the first suspect.
// Use the "Raw Console" in the app to experiment (see README).

enum NoiseMode: UInt8, CaseIterable, Identifiable {
    case high = 0x01, mid = 0x02, low = 0x03, adaptive = 0x04
    case off = 0x05, transparency = 0x07

    var id: UInt8 { rawValue }

    var title: String {
        switch self {
        case .high: return "Max"
        case .mid: return "Mid"
        case .low: return "Light"
        case .adaptive: return "Adaptive"
        case .off: return "Off"
        case .transparency: return "Transparency"
        }
    }

    var symbol: String {
        switch self {
        case .high, .mid, .low, .adaptive: return "waveform.path.ecg"
        case .off: return "ear"
        case .transparency: return "ear.and.waveform"
        }
    }

    var isANC: Bool { [.high, .mid, .low, .adaptive].contains(self) }
}

enum Command {
    static let setANC: UInt16 = 0xF00F
    static let readBattery: UInt16 = 0xC007   // community-reported, unverified
}

struct Frame {
    let command: UInt16
    let sequence: UInt8
    let payload: [UInt8]

    func encoded() -> Data {
        var b: [UInt8] = [0x55, 0x60, 0x01]
        b += [UInt8(command & 0xFF), UInt8(command >> 8)]
        b += [UInt8(payload.count & 0xFF), UInt8(payload.count >> 8)]
        b.append(sequence)
        b += payload
        let crc = CRC.crc16(b)
        b += [UInt8(crc & 0xFF), UInt8(crc >> 8)]
        return Data(b)
    }

    /// Parses as many whole frames as the buffer contains; returns frames + leftover bytes.
    static func parse(_ buffer: [UInt8]) -> (frames: [Frame], rest: [UInt8]) {
        var frames: [Frame] = []
        var i = 0
        while i + 10 <= buffer.count {
            guard buffer[i] == 0x55 else { i += 1; continue }
            let len = Int(buffer[i + 5]) | Int(buffer[i + 6]) << 8
            let total = 8 + len + 2
            guard i + total <= buffer.count else { break }
            let cmd = UInt16(buffer[i + 3]) | UInt16(buffer[i + 4]) << 8
            let payload = Array(buffer[(i + 8)..<(i + 8 + len)])
            frames.append(Frame(command: cmd, sequence: buffer[i + 7], payload: payload))
            i += total
        }
        return (frames, Array(buffer[i...]))
    }
}

enum CRC {
    /// CRC-16/MODBUS. UNVERIFIED for this protocol — isolated so it is easy to swap.
    static func crc16(_ bytes: [UInt8]) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for byte in bytes {
            crc ^= UInt16(byte)
            for _ in 0..<8 { crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xA001 : crc >> 1 }
        }
        return crc
    }
}

struct Battery: Equatable {
    var left: Int?
    var right: Int?
    var caseLevel: Int?
}

extension Frame {
    /// Best-effort battery decode: payload = [count, (id, value)...] where value's low 7 bits
    /// are the percentage and bit 7 is "charging". IDs: 2 = left, 3 = right, 4 = case.
    /// Community-reported; treated defensively.
    func decodeBattery() -> Battery? {
        guard let count = payload.first, payload.count >= 1 + Int(count) * 2 else { return nil }
        var b = Battery()
        for n in 0..<Int(count) {
            let id = payload[1 + n * 2]
            let pct = Int(payload[2 + n * 2] & 0x7F)
            guard pct <= 100 else { continue }
            switch id {
            case 2: b.left = pct
            case 3: b.right = pct
            case 4: b.caseLevel = pct
            default: break
            }
        }
        return (b.left != nil || b.right != nil || b.caseLevel != nil) ? b : nil
    }
}
