import Foundation
import CommonCrypto

/// Lightweight, dependency-free HTTP/1.1 parser & RFC 6455 WebSocket codec.
package enum PhonePadHTTP {
    package struct Request: Sendable {
        package let method: String
        package let path: String
        package let query: [String: String]
        package let headers: [String: String] // lowercased keys
        package let body: Data
        package let totalBytes: Int
    }

    /// Parses one complete HTTP/1.1 request from buffer if available; returns nil when more bytes are needed.
    package static func parseRequest(from buffer: Data) -> Request? {
        let separator = Data("\r\n\r\n".utf8)
        guard let headerEndRange = buffer.range(of: separator) else { return nil }
        let headerData = buffer.subdata(in: buffer.startIndex..<headerEndRange.lowerBound)
        guard let headerText = String(data: headerData, encoding: .utf8) else { return nil }
        let lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count >= 2 else { return nil }

        let method = parts[0].uppercased()
        let rawTarget = parts[1]
        var path = rawTarget
        var query: [String: String] = [:]
        if let qIdx = rawTarget.firstIndex(of: "?") {
            path = String(rawTarget[..<qIdx])
            let qStr = String(rawTarget[rawTarget.index(after: qIdx)...])
            for pair in qStr.split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1)
                let k = String(kv[0]).removingPercentEncoding ?? String(kv[0])
                let v = kv.count > 1 ? (String(kv[1]).removingPercentEncoding ?? String(kv[1])) : ""
                query[k] = v
            }
        }

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }

        let contentLength = Int(headers["content-length"] ?? "0") ?? 0
        let bodyStart = headerEndRange.upperBound
        guard buffer.count >= bodyStart + contentLength else { return nil }
        let body = contentLength > 0 ? buffer.subdata(in: bodyStart..<(bodyStart + contentLength)) : Data()
        return Request(method: method, path: path, query: query, headers: headers, body: body, totalBytes: bodyStart + contentLength)
    }

    package static func makeResponse(
        status: Int = 200,
        reason: String = "OK",
        contentType: String = "text/plain; charset=utf-8",
        extraHeaders: [String: String] = [:],
        body: Data
    ) -> Data {
        var lines = [
            "HTTP/1.1 \(status) \(reason)",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.count)",
            "Cache-Control: no-store",
            "Connection: close"
        ]
        for (k, v) in extraHeaders {
            lines.append("\(k): \(v)")
        }
        var out = Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        out.append(body)
        return out
    }

    package static func makeWebSocketHandshakeResponse(clientKey: String) -> Data {
        let magic = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let input = Data((clientKey.trimmingCharacters(in: .whitespacesAndNewlines) + magic).utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA1_DIGEST_LENGTH))
        input.withUnsafeBytes { raw in
            _ = CC_SHA1(raw.baseAddress, CC_LONG(input.count), &digest)
        }
        let accept = Data(digest).base64EncodedString()
        let response = [
            "HTTP/1.1 101 Switching Protocols",
            "Upgrade: websocket",
            "Connection: Upgrade",
            "Sec-WebSocket-Accept: \(accept)",
            "", ""
        ].joined(separator: "\r\n")
        return Data(response.utf8)
    }
}

package enum PhonePadWS {
    package enum Opcode: UInt8, Sendable {
        case continuation = 0x0
        case text = 0x1
        case binary = 0x2
        case close = 0x8
        case ping = 0x9
        case pong = 0xA
    }

    package struct Frame: Equatable, Sendable {
        package let opcode: Opcode
        package let payload: Data
    }

    /// Decodes as many complete WebSocket frames as possible from `buffer`, mutating `buffer` to drop consumed bytes.
    package static func decodeFrames(from buffer: inout Data) -> [Frame] {
        var frames: [Frame] = []
        while buffer.count >= 2 {
            let b0 = buffer[buffer.startIndex]
            let b1 = buffer[buffer.startIndex + 1]
            let rawOp = b0 & 0x0F
            let masked = (b1 & 0x80) != 0
            var payloadLen = UInt64(b1 & 0x7F)
            var offset = 2

            if payloadLen == 126 {
                guard buffer.count >= offset + 2 else { break }
                payloadLen = (UInt64(buffer[buffer.startIndex + offset]) << 8) | UInt64(buffer[buffer.startIndex + offset + 1])
                offset += 2
            } else if payloadLen == 127 {
                guard buffer.count >= offset + 8 else { break }
                var val: UInt64 = 0
                for i in 0..<8 {
                    val = (val << 8) | UInt64(buffer[buffer.startIndex + offset + i])
                }
                payloadLen = val
                offset += 8
            }

            // Guard against absurd frames (max 1 MB for layout JSON)
            if payloadLen > 1_048_576 {
                buffer.removeAll()
                break
            }

            let maskLen = masked ? 4 : 0
            let totalLen = offset + maskLen + Int(payloadLen)
            guard buffer.count >= totalLen else { break }

            var payload = Data(count: Int(payloadLen))
            if masked {
                let m0 = buffer[buffer.startIndex + offset]
                let m1 = buffer[buffer.startIndex + offset + 1]
                let m2 = buffer[buffer.startIndex + offset + 2]
                let m3 = buffer[buffer.startIndex + offset + 3]
                let mask = [m0, m1, m2, m3]
                let dataStart = buffer.startIndex + offset + 4
                payload.withUnsafeMutableBytes { dst in
                    buffer.withUnsafeBytes { src in
                        let d = dst.bindMemory(to: UInt8.self)
                        let s = src.bindMemory(to: UInt8.self)
                        let base = dataStart - buffer.startIndex
                        for i in 0..<Int(payloadLen) {
                            d[i] = s[base + i] ^ mask[i & 3]
                        }
                    }
                }
            } else if payloadLen > 0 {
                let start = buffer.startIndex + offset
                payload = buffer.subdata(in: start..<(start + Int(payloadLen)))
            }

            buffer.removeFirst(totalLen)
            if let op = Opcode(rawValue: rawOp) {
                frames.append(Frame(opcode: op, payload: payload))
            }
        }
        return frames
    }

    package static func encodeFrame(opcode: Opcode, payload: Data) -> Data {
        var out = Data()
        out.reserveCapacity(payload.count + 10)
        out.append(0x80 | opcode.rawValue) // FIN = 1, unmasked server frame
        let len = payload.count
        if len < 126 {
            out.append(UInt8(len))
        } else if len <= 0xFFFF {
            out.append(126)
            out.append(UInt8((len >> 8) & 0xFF))
            out.append(UInt8(len & 0xFF))
        } else {
            out.append(127)
            let u64 = UInt64(len)
            for shift in stride(from: 56, through: 0, by: -8) {
                out.append(UInt8((u64 >> shift) & 0xFF))
            }
        }
        out.append(payload)
        return out
    }

    package static func encodeText(_ text: String) -> Data {
        encodeFrame(opcode: .text, payload: Data(text.utf8))
    }

    package static func encodeBinary(_ data: Data) -> Data {
        encodeFrame(opcode: .binary, payload: data)
    }
}
