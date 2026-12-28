import Foundation
import CryptoKit

/// Shared wireless gamepad binary protocol matching `dm/host/pad_phone_apple.{h,c}`.
public enum ShellPhonePadMode: UInt8, CaseIterable, Codable, Identifiable, Sendable {
    case pro = 0
    case joyLeft = 1
    case joyRight = 2
    case joyDual = 3

    public var id: UInt8 { rawValue }

    public var apiName: String {
        switch self {
        case .pro: "pro"
        case .joyLeft: "joy_l"
        case .joyRight: "joy_r"
        case .joyDual: "joy_dual"
        }
    }

    public var label: String {
        switch self {
        case .pro: "Pro"
        case .joyLeft: "Joy-Con (L)"
        case .joyRight: "Joy-Con (R)"
        case .joyDual: "Dual Joy-Con"
        }
    }

    public static func fromAPI(_ raw: String) -> ShellPhonePadMode {
        switch raw {
        case "joy_l": .joyLeft
        case "joy_r": .joyRight
        case "joy_dual": .joyDual
        default: .pro
        }
    }
}

public enum ShellPhonePadProtocol {
    public static let magic: UInt32 = 0x5058_4E44 // "DNXP"
    public static let version: UInt8 = 1
    public static let defaultHTTPPort: UInt16 = 26759
    public static let defaultHTTPSPort: UInt16 = 26760
    public static let defaultGameUDPPort: UInt16 = 26761
    public static let defaultReplyUDPPort: UInt16 = 26762

    public enum Op: UInt8, Sendable {
        case state = 1
        case disconnect = 2
        case reorder = 3
        case ping = 4
    }

    public enum ReplyType: UInt8, Sendable {
        case hello = 1
        case rumble = 2
        case slot = 3
    }

    public struct Flags: OptionSet, Sendable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }
        public static let hasIMU = Flags(rawValue: 1 << 0)
        public static let home = Flags(rawValue: 1 << 1)
        public static let capture = Flags(rawValue: 1 << 2)
        public static let shake = Flags(rawValue: 1 << 3)
        public static let recenter = Flags(rawValue: 1 << 4)
    }

    public struct WSInputFrame: Equatable, Sendable {
        public var flags: Flags
        public var seq: UInt16
        public var buttons: UInt32
        public var lx: Int16
        public var ly: Int16
        public var rx: Int16
        public var ry: Int16
        public var ax: Float
        public var ay: Float
        public var az: Float
        public var gx: Float
        public var gy: Float
        public var gz: Float
        public var sampleDtUs: UInt32

        public init(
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

    public struct UDPReply: Equatable, Sendable {
        public let type: ReplyType
        public let deviceId: UInt8
        public let playerSlot: UInt8
        public let ampLow: Float
        public let ampHigh: Float
        public let pid: UInt32
    }

    public static func decodeWSInput(_ data: Data) -> WSInputFrame? {
        guard data.count >= 44, data[data.startIndex] == 0x01 else { return nil }
        let b = [UInt8](data)
        return WSInputFrame(
            flags: Flags(rawValue: b[1]),
            seq: readU16(b, 2),
            buttons: readU32(b, 4),
            lx: readI16(b, 8), ly: readI16(b, 10),
            rx: readI16(b, 12), ry: readI16(b, 14),
            ax: readF32(b, 16), ay: readF32(b, 20), az: readF32(b, 24),
            gx: readF32(b, 28), gy: readF32(b, 32), gz: readF32(b, 36),
            sampleDtUs: readU32(b, 40)
        )
    }

    public static func encodeWSRumble(playerSlot: UInt8, low: Float, high: Float, durationMs: UInt16 = 60) -> Data {
        var out = Data(capacity: 8)
        out.append(0x02)
        out.append(playerSlot)
        let lo = UInt16(max(0, min(1, low)) * 65535.0)
        let hi = UInt16(max(0, min(1, high)) * 65535.0)
        appendLE(&out, lo); appendLE(&out, hi); appendLE(&out, durationMs)
        return out
    }

    public static func encodeUDPPacket(
        op: Op,
        deviceId: UInt8,
        preferredSlot: UInt8,
        mode: ShellPhonePadMode,
        frame: WSInputFrame = WSInputFrame(),
        replyPort: UInt16 = defaultReplyUDPPort,
        label: String = ""
    ) -> Data {
        var out = Data(capacity: 64)
        appendLE(&out, magic)
        out.append(version)
        out.append(op.rawValue)
        out.append(deviceId)
        out.append(preferredSlot)
        out.append(mode.rawValue)
        out.append(frame.flags.rawValue)
        appendLE(&out, frame.seq)
        appendLE(&out, frame.buttons)
        appendLE(&out, frame.lx); appendLE(&out, frame.ly)
        appendLE(&out, frame.rx); appendLE(&out, frame.ry)
        appendLE(&out, frame.ax); appendLE(&out, frame.ay); appendLE(&out, frame.az)
        appendLE(&out, frame.gx); appendLE(&out, frame.gy); appendLE(&out, frame.gz)
        appendLE(&out, frame.sampleDtUs)
        appendLE(&out, replyPort)
        appendLE(&out, UInt16(0))
        var labelBytes = [UInt8](label.utf8.prefix(8))
        while labelBytes.count < 8 { labelBytes.append(0) }
        out.append(contentsOf: labelBytes)
        return out
    }

    public static func decodeUDPReply(_ data: Data) -> UDPReply? {
        guard data.count == 24 else { return nil }
        let b = [UInt8](data)
        guard readU32(b, 0) == magic, b[4] == version, let type = ReplyType(rawValue: b[5]) else { return nil }
        return UDPReply(
            type: type,
            deviceId: b[6],
            playerSlot: b[7],
            ampLow: readF32(b, 8),
            ampHigh: readF32(b, 12),
            pid: readU32(b, 16)
        )
    }

    public static func generatePIN() -> String {
        String(format: "%04d", Int.random(in: 1000...9999))
    }

    public static func generateToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 12)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func appendLE<T: FixedWidthInteger>(_ d: inout Data, _ v: T) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { d.append(contentsOf: $0) }
    }

    private static func appendLE(_ d: inout Data, _ v: Float) {
        var bits = v.bitPattern.littleEndian
        withUnsafeBytes(of: &bits) { d.append(contentsOf: $0) }
    }

    private static func readU16(_ b: [UInt8], _ o: Int) -> UInt16 {
        UInt16(b[o]) | (UInt16(b[o + 1]) << 8)
    }
    private static func readI16(_ b: [UInt8], _ o: Int) -> Int16 {
        Int16(bitPattern: readU16(b, o))
    }
    private static func readU32(_ b: [UInt8], _ o: Int) -> UInt32 {
        UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
    }
    private static func readF32(_ b: [UInt8], _ o: Int) -> Float {
        Float(bitPattern: readU32(b, o))
    }
}

/// Minimal RFC 6455 WebSocket + HTTP/1.1 helper for the embedded LAN controller server.
public enum ShellPhonePadWS {
    public enum Opcode: UInt8, Sendable {
        case text = 0x1
        case binary = 0x2
        case close = 0x8
        case ping = 0x9
        case pong = 0xA
    }

    public struct Frame: Sendable {
        public let opcode: Opcode
        public let payload: Data
    }

    public struct HTTPRequest: Sendable {
        public let method: String
        public let path: String
        public let headers: [String: String]
        public let body: Data
        public let totalBytes: Int
    }

    public static func parseHTTP(from buffer: Data) -> HTTPRequest? {
        let sep = Data("\r\n\r\n".utf8)
        guard let range = buffer.range(of: sep) else { return nil }
        let headData = buffer[buffer.startIndex..<range.lowerBound]
        guard let headText = String(data: headData, encoding: .utf8) else { return nil }
        let lines = headText.components(separatedBy: "\r\n")
        guard let first = lines.first else { return nil }
        let parts = first.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        let method = String(parts[0])
        let rawPath = String(parts[1])
        let path = rawPath.split(separator: "?").first.map(String.init) ?? rawPath
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[k] = v
        }
        let contentLen = Int(headers["content-length"] ?? "0") ?? 0
        let bodyStart = range.upperBound
        let available = buffer.distance(from: bodyStart, to: buffer.endIndex)
        guard available >= contentLen else { return nil }
        let bodyEnd = buffer.index(bodyStart, offsetBy: contentLen)
        let body = Data(buffer[bodyStart..<bodyEnd])
        let total = buffer.distance(from: buffer.startIndex, to: bodyEnd)
        return HTTPRequest(method: method, path: path, headers: headers, body: body, totalBytes: total)
    }

    public static func httpResponse(
        status: Int = 200,
        reason: String = "OK",
        contentType: String = "text/plain; charset=utf-8",
        extraHeaders: [String: String] = [:],
        body: Data
    ) -> Data {
        var hdr = "HTTP/1.1 \(status) \(reason)\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nConnection: close\r\nCache-Control: no-store\r\n"
        for (k, v) in extraHeaders { hdr += "\(k): \(v)\r\n" }
        hdr += "\r\n"
        var out = Data(hdr.utf8)
        out.append(body)
        return out
    }

    public static func wsHandshake(clientKey: String) -> Data {
        let magic = clientKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let digest = Insecure.SHA1.hash(data: Data(magic.utf8))
        let accept = Data(digest).base64EncodedString()
        let resp = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: \(accept)\r\n\r\n"
        return Data(resp.utf8)
    }

    public static func encodeFrame(opcode: Opcode, payload: Data) -> Data {
        var out = Data()
        out.append(0x80 | opcode.rawValue)
        let len = payload.count
        if len < 126 {
            out.append(UInt8(len))
        } else if len <= 0xFFFF {
            out.append(126)
            out.append(UInt8((len >> 8) & 0xFF))
            out.append(UInt8(len & 0xFF))
        } else {
            out.append(127)
            let v = UInt64(len)
            for shift in stride(from: 56, through: 0, by: -8) {
                out.append(UInt8((v >> shift) & 0xFF))
            }
        }
        out.append(payload)
        return out
    }

    public static func decodeFrames(from buffer: inout Data) -> [Frame] {
        var frames: [Frame] = []
        while buffer.count >= 2 {
            let b = [UInt8](buffer)
            let opRaw = b[0] & 0x0F
            let masked = (b[1] & 0x80) != 0
            var len = Int(b[1] & 0x7F)
            var idx = 2
            if len == 126 {
                guard b.count >= 4 else { break }
                len = (Int(b[2]) << 8) | Int(b[3])
                idx = 4
            } else if len == 127 {
                guard b.count >= 10 else { break }
                var v: UInt64 = 0
                for i in 0..<8 { v = (v << 8) | UInt64(b[2 + i]) }
                guard v <= 1_048_576 else { buffer.removeAll(); break }
                len = Int(v)
                idx = 10
            }
            let maskLen = masked ? 4 : 0
            guard b.count >= idx + maskLen + len else { break }
            var payload = Data(b[(idx + maskLen)..<(idx + maskLen + len)])
            if masked {
                let m = Array(b[idx..<(idx + 4)])
                payload = Data(payload.enumerated().map { $0.element ^ m[$0.offset & 3] })
            }
            buffer.removeFirst(idx + maskLen + len)
            if let op = Opcode(rawValue: opRaw) {
                frames.append(Frame(opcode: op, payload: payload))
            }
        }
        return frames
    }
}
