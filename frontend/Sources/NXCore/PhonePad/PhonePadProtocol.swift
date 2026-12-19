import Foundation

/// Binary wire codecs shared between:
/// 1) Phone Browser <-> Mac NX2Apple Server (WebSocket binary frames: 44B input, 8B rumble)
/// 2) Mac NX2Apple Server <-> nxnative dmhost (Loopback UDP: 64B dm_phone_pkt, 24B dm_phone_tx_pkt)
package enum PhonePadProtocol {
    package static let magic: UInt32 = 0x5058_4E44 // "DNXP"
    package static let version: UInt8 = 1
    package static let defaultGameUDPPort: UInt16 = 26761
    package static let defaultReplyUDPPort: UInt16 = 26762
    package static let defaultHTTPPort: UInt16 = 26759
    package static let defaultHTTPSPort: UInt16 = 26760

    // Phone WS -> Mac binary frame type (44 bytes LE)
    // [0]     u8  type (0x01 = state)
    // [1]     u8  flags (bit0: hasIMU, bit1: home, bit2: capture, bit3: shake, bit4: recenter)
    // [2..3]  u16 seq
    // [4..7]  u32 buttons (NpadButton bitmask)
    // [8..9]  i16 lx
    // [10..11] i16 ly
    // [12..13] i16 rx
    // [14..15] i16 ry
    // [16..27] f32[3] acc (Switch frame G)
    // [28..39] f32[3] gyro (Switch frame rad/s)
    // [40..43] u32 sampleDtUs
    package static let wsInputFrameSize = 44
    package static let wsRumbleFrameSize = 8
    package static let udpInputPacketSize = 64
    package static let udpReplyPacketSize = 24

    package enum UDPOp: UInt8, Sendable {
        case state = 1
        case disconnect = 2
        case reorder = 3
        case ping = 4
    }

    package enum UDPReplyType: UInt8, Sendable {
        case hello = 1
        case rumble = 2
        case slot = 3
    }

    package struct Flags: OptionSet, Sendable {
        package let rawValue: UInt8
        package init(rawValue: UInt8) { self.rawValue = rawValue }
        package static let hasIMU   = Flags(rawValue: 1 << 0)
        package static let home     = Flags(rawValue: 1 << 1)
        package static let capture  = Flags(rawValue: 1 << 2)
        package static let shake    = Flags(rawValue: 1 << 3)
        package static let recenter = Flags(rawValue: 1 << 4)
    }

    package struct WSInputFrame: Equatable, Sendable {
        package var flags: Flags
        package var seq: UInt16
        package var buttons: UInt32
        package var lx: Int16
        package var ly: Int16
        package var rx: Int16
        package var ry: Int16
        package var ax: Float
        package var ay: Float
        package var az: Float
        package var gx: Float
        package var gy: Float
        package var gz: Float
        package var sampleDtUs: UInt32

        package init(
            flags: Flags = [], seq: UInt16 = 0, buttons: UInt32 = 0,
            lx: Int16 = 0, ly: Int16 = 0, rx: Int16 = 0, ry: Int16 = 0,
            ax: Float = 0, ay: Float = 0, az: Float = -1,
            gx: Float = 0, gy: Float = 0, gz: Float = 0,
            sampleDtUs: UInt32 = 0
        ) {
            self.flags = flags; self.seq = seq; self.buttons = buttons
            self.lx = lx; self.ly = ly; self.rx = rx; self.ry = ry
            self.ax = ax; self.ay = ay; self.az = az
            self.gx = gx; self.gy = gy; self.gz = gz
            self.sampleDtUs = sampleDtUs
        }
    }

    package struct UDPReply: Equatable, Sendable {
        package let type: UDPReplyType
        package let deviceId: UInt8
        package let playerSlot: UInt8
        package let ampLow: Float
        package let ampHigh: Float
        package let pid: UInt32
    }

    package static func decodeWSInput(_ data: Data) -> WSInputFrame? {
        guard data.count >= wsInputFrameSize else { return nil }
        return data.withUnsafeBytes { raw -> WSInputFrame? in
            guard raw.load(fromByteOffset: 0, as: UInt8.self) == 0x01 else { return nil }
            let flags = Flags(rawValue: raw.load(fromByteOffset: 1, as: UInt8.self))
            let seq = UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: 2, as: UInt16.self))
            let buttons = UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 4, as: UInt32.self))
            let lx = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: 8, as: Int16.self))
            let ly = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: 10, as: Int16.self))
            let rx = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: 12, as: Int16.self))
            let ry = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: 14, as: Int16.self))
            let ax = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 16, as: UInt32.self)))
            let ay = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 20, as: UInt32.self)))
            let az = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 24, as: UInt32.self)))
            let gx = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 28, as: UInt32.self)))
            let gy = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 32, as: UInt32.self)))
            let gz = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 36, as: UInt32.self)))
            let dt = UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 40, as: UInt32.self))
            return WSInputFrame(
                flags: flags, seq: seq, buttons: buttons,
                lx: lx, ly: ly, rx: rx, ry: ry,
                ax: ax, ay: ay, az: az, gx: gx, gy: gy, gz: gz, sampleDtUs: dt
            )
        }
    }

    /// Encodes 8-byte binary rumble packet sent over WebSocket to phone:
    /// [0]=0x02, [1]=playerSlot, [2..3]=low(0..65535), [4..5]=high(0..65535), [6..7]=durationMs
    package static func encodeWSRumble(playerSlot: UInt8, low: Float, high: Float, durationMs: UInt16 = 60) -> Data {
        var data = Data(count: wsRumbleFrameSize)
        let lo = UInt16(max(0, min(1, low)) * 65535.0)
        let hi = UInt16(max(0, min(1, high)) * 65535.0)
        data[0] = 0x02
        data[1] = playerSlot
        appendLE(lo, into: &data, at: 2)
        appendLE(hi, into: &data, at: 4)
        appendLE(durationMs, into: &data, at: 6)
        return data
    }

    /// Encodes 64-byte dm_phone_pkt sent over loopback UDP to nxnative dmhost.
    package static func encodeUDPPacket(
        op: UDPOp,
        deviceId: UInt8,
        preferredSlot: UInt8,
        mode: PhonePadMode,
        frame: WSInputFrame = WSInputFrame(),
        replyPort: UInt16 = defaultReplyUDPPort,
        label: String = ""
    ) -> Data {
        var data = Data(count: udpInputPacketSize)
        appendLE(magic, into: &data, at: 0)
        data[4] = version
        data[5] = op.rawValue
        data[6] = deviceId
        data[7] = preferredSlot
        data[8] = mode.rawValue
        data[9] = frame.flags.rawValue
        appendLE(frame.seq, into: &data, at: 10)
        appendLE(frame.buttons, into: &data, at: 12)
        appendLE(UInt16(bitPattern: frame.lx), into: &data, at: 16)
        appendLE(UInt16(bitPattern: frame.ly), into: &data, at: 18)
        appendLE(UInt16(bitPattern: frame.rx), into: &data, at: 20)
        appendLE(UInt16(bitPattern: frame.ry), into: &data, at: 22)
        appendLE(frame.ax.bitPattern, into: &data, at: 24)
        appendLE(frame.ay.bitPattern, into: &data, at: 28)
        appendLE(frame.az.bitPattern, into: &data, at: 32)
        appendLE(frame.gx.bitPattern, into: &data, at: 36)
        appendLE(frame.gy.bitPattern, into: &data, at: 40)
        appendLE(frame.gz.bitPattern, into: &data, at: 44)
        appendLE(frame.sampleDtUs, into: &data, at: 48)
        appendLE(replyPort, into: &data, at: 52)
        // bytes 56..63: UTF-8 label (up to 8 bytes)
        let ascii = Array(label.utf8.prefix(8))
        for (idx, b) in ascii.enumerated() { data[56 + idx] = b }
        return data
    }

    /// Decodes 24-byte dm_phone_tx_pkt received from dmhost over loopback UDP.
    package static func decodeUDPReply(_ data: Data) -> UDPReply? {
        guard data.count >= udpReplyPacketSize else { return nil }
        return data.withUnsafeBytes { raw -> UDPReply? in
            let m = UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 0, as: UInt32.self))
            let ver = raw.load(fromByteOffset: 4, as: UInt8.self)
            guard m == magic, ver == version,
                  let type = UDPReplyType(rawValue: raw.load(fromByteOffset: 5, as: UInt8.self)) else {
                return nil
            }
            let devId = raw.load(fromByteOffset: 6, as: UInt8.self)
            let slot = raw.load(fromByteOffset: 7, as: UInt8.self)
            let ampLow = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 8, as: UInt32.self)))
            let ampHigh = Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 12, as: UInt32.self)))
            let pid = UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 16, as: UInt32.self))
            return UDPReply(type: type, deviceId: devId, playerSlot: slot, ampLow: ampLow, ampHigh: ampHigh, pid: pid)
        }
    }

    private static func appendLE(_ value: UInt16, into data: inout Data, at offset: Int) {
        let le = value.littleEndian
        data[offset] = UInt8(truncatingIfNeeded: le)
        data[offset + 1] = UInt8(truncatingIfNeeded: le >> 8)
    }

    private static func appendLE(_ value: UInt32, into data: inout Data, at offset: Int) {
        let le = value.littleEndian
        data[offset] = UInt8(truncatingIfNeeded: le)
        data[offset + 1] = UInt8(truncatingIfNeeded: le >> 8)
        data[offset + 2] = UInt8(truncatingIfNeeded: le >> 16)
        data[offset + 3] = UInt8(truncatingIfNeeded: le >> 24)
    }
}
