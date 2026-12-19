import XCTest
@testable import NXCore

final class PhonePadTests: XCTestCase {
    func testWebSocketRFC6455HandshakeVector() {
        // Official RFC 6455 Section 1.3 test vector
        let response = PhonePadHTTP.makeWebSocketHandshakeResponse(clientKey: "dGhlIHNhbXBsZSBub25jZQ==")
        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.contains("HTTP/1.1 101 Switching Protocols"))
        XCTAssertTrue(text.contains("Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo="))
    }

    func testWebSocketMaskedBinaryFrameDecode() {
        // Build a client-masked binary frame carrying a 44-byte input payload
        var payload = Data(count: 44)
        payload[0] = 0x01 // type = state
        payload[1] = 0x05 // flags: hasIMU | capture
        payload[2] = 0x2A; payload[3] = 0x00 // seq = 42
        payload[4] = 0x05; payload[5] = 0x00; payload[6] = 0x00; payload[7] = 0x00 // buttons = A | X
        // lx = 16384 (0x4000)
        payload[8] = 0x00; payload[9] = 0x40
        // az = -1.0f (0xBF800000 LE)
        payload[24] = 0x00; payload[25] = 0x00; payload[26] = 0x80; payload[27] = 0xBF

        let mask: [UInt8] = [0x37, 0xFA, 0x21, 0x3D]
        var wire = Data([0x82, 0x80 | 44])
        wire.append(contentsOf: mask)
        for (i, b) in payload.enumerated() { wire.append(b ^ mask[i & 3]) }

        let frames = PhonePadWS.decodeFrames(from: &wire)
        XCTAssertTrue(wire.isEmpty)
        XCTAssertEqual(frames.count, 1)
        XCTAssertEqual(frames[0].opcode, .binary)

        let decoded = PhonePadProtocol.decodeWSInput(frames[0].payload)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.seq, 42)
        XCTAssertEqual(decoded?.buttons, 5)
        XCTAssertEqual(decoded?.lx, 16384)
        XCTAssertEqual(decoded?.az ?? 0, -1.0, accuracy: 1e-4)
        XCTAssertTrue(decoded?.flags.contains(.hasIMU) == true)
        XCTAssertTrue(decoded?.flags.contains(.capture) == true)
    }

    func testUDP64BytePacketAnd24ByteReplyCodec() {
        let frame = PhonePadProtocol.WSInputFrame(
            flags: [.hasIMU, .home],
            seq: 99,
            buttons: 0x0100_0003,
            lx: -20000, ly: 32767, rx: 500, ry: -500,
            ax: 0.1, ay: -0.2, az: -0.98,
            gx: 1.5, gy: -0.5, gz: 0.25,
            sampleDtUs: 8333
        )
        let pkt = PhonePadProtocol.encodeUDPPacket(
            op: .state,
            deviceId: 2,
            preferredSlot: 1,
            mode: .joyLeft,
            frame: frame,
            replyPort: 26762,
            label: "iPhone16"
        )
        XCTAssertEqual(pkt.count, 64)
        XCTAssertEqual(pkt[4], PhonePadProtocol.version)
        XCTAssertEqual(pkt[5], PhonePadProtocol.UDPOp.state.rawValue)
        XCTAssertEqual(pkt[6], 2)
        XCTAssertEqual(pkt[7], 1)
        XCTAssertEqual(pkt[8], PhonePadMode.joyLeft.rawValue)

        // Decode a synthetic 24-byte rumble reply from dmhost
        var reply = Data(count: 24)
        let m = PhonePadProtocol.magic.littleEndian
        withUnsafeBytes(of: m) { reply.replaceSubrange(0..<4, with: $0) }
        reply[4] = 1
        reply[5] = PhonePadProtocol.UDPReplyType.rumble.rawValue
        reply[6] = 2
        reply[7] = 1
        let lo = Float(0.8).bitPattern.littleEndian
        let hi = Float(0.4).bitPattern.littleEndian
        withUnsafeBytes(of: lo) { reply.replaceSubrange(8..<12, with: $0) }
        withUnsafeBytes(of: hi) { reply.replaceSubrange(12..<16, with: $0) }

        let parsed = PhonePadProtocol.decodeUDPReply(reply)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.type, .rumble)
        XCTAssertEqual(parsed?.deviceId, 2)
        XCTAssertEqual(parsed?.playerSlot, 1)
        XCTAssertEqual(parsed?.ampLow ?? 0, 0.8, accuracy: 1e-4)
        XCTAssertEqual(parsed?.ampHigh ?? 0, 0.4, accuracy: 1e-4)
    }

    func testLocalRootCAAndIOSMobileConfigGeneration() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("nx2apple-tls-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let bundle = try PhonePadTLS.loadOrCreateIdentity(lanIPs: ["192.168.1.88"], directory: tmp)
        XCTAssertFalse(bundle.caCertDER.isEmpty)
        XCTAssertTrue(bundle.caCertPEM.contains("BEGIN CERTIFICATE"))
        let profile = PhonePadTLS.buildIOSMobileConfig(caCertDER: bundle.caCertDER)
        let xml = String(decoding: profile, as: UTF8.self)
        XCTAssertTrue(xml.contains("com.apple.security.root"))
        XCTAssertTrue(xml.contains("NX2Apple"))
    }

    func testLayoutArchiveRoundTrip() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("nx2apple-layout-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        var archive = PhonePadLayoutArchive()
        archive.customLayouts.append(PhonePadCustomLayout(name: "我的大乱斗布局", baseTemplate: "fighting_smash", theme: "neon_switch"))
        archive.gameBindings["01006A800016E000"] = PhonePadGameBinding(
            titleID: "01006A800016E000",
            gameName: "任天堂明星大乱斗 特别版",
            templateId: "fighting_smash",
            mode: .pro
        )
        try archive.save(to: tmp)
        let reloaded = PhonePadLayoutArchive.load(from: tmp)
        XCTAssertEqual(reloaded.customLayouts.count, 1)
        XCTAssertEqual(reloaded.customLayouts[0].name, "我的大乱斗布局")
        XCTAssertEqual(reloaded.gameBindings["01006A800016E000"]?.templateId, "fighting_smash")
    }
}
