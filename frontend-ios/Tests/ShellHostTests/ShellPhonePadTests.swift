import Foundation
import Security
import Testing
@testable import ShellPhonePad

@Suite struct ShellPhonePadTests {
    @Test func udpPacketSizesAndRoundTrip() {
        let frame = ShellPhonePadProtocol.WSInputFrame(
            flags: [.hasIMU, .home],
            seq: 42,
            buttons: 0x0000_0005,
            lx: 12345, ly: -5432, rx: 100, ry: -200,
            ax: 0, ay: 0, az: -1,
            gx: 0.5, gy: -0.25, gz: 0.1,
            sampleDtUs: 8000
        )
        let pkt = ShellPhonePadProtocol.encodeUDPPacket(
            op: .state, deviceId: 1, preferredSlot: 2, mode: .joyLeft, frame: frame, replyPort: 26762, label: "iPad"
        )
        #expect(pkt.count == 64)

        var wsInput = Data([0x01, 0x01, 0x2A, 0x00, 0x05, 0x00, 0x00, 0x00])
        wsInput.append(contentsOf: [UInt8](repeating: 0, count: 36))
        let decoded = ShellPhonePadProtocol.decodeWSInput(wsInput)
        #expect(decoded != nil)
        #expect(decoded?.seq == 42)
        #expect(decoded?.buttons == 5)
        #expect(decoded?.flags.contains(.hasIMU) == true)

        let rumble = ShellPhonePadProtocol.encodeWSRumble(playerSlot: 1, low: 0.8, high: 0.5, durationMs: 120)
        #expect(rumble.count == 8)
        #expect(rumble[0] == 0x02)
        #expect(rumble[1] == 1)
    }

    @Test func webSocketHandshakeAndFrameDecode() {
        let hs = ShellPhonePadWS.wsHandshake(clientKey: "dGhlIHNhbXBsZSBub25jZQ==")
        let hsText = String(data: hs, encoding: .utf8) ?? ""
        #expect(hsText.contains("101 Switching Protocols"))
        #expect(hsText.contains("s3pPLMBiTxaQ9kYGzzhZRbK+xOo="))

        let encoded = ShellPhonePadWS.encodeFrame(opcode: .text, payload: Data("{\"ok\":true}".utf8))
        var buf = encoded
        let decoded = ShellPhonePadWS.decodeFrames(from: &buf)
        #expect(decoded.count == 1)
        #expect(decoded[0].opcode == .text)
        #expect(String(data: decoded[0].payload, encoding: .utf8) == "{\"ok\":true}")
    }

    @Test func generatesValidX509CertificatesAndMobileConfig() throws {
        let bundle = try ShellPhonePadTLS.generateLocalBundle(lanIPs: ["192.168.1.50"])
        let caCert = SecCertificateCreateWithData(nil, bundle.caDER as CFData)
        let srvCert = SecCertificateCreateWithData(nil, bundle.serverDER as CFData)
        #expect(caCert != nil)
        #expect(srvCert != nil)

        let profile = ShellPhonePadTLS.buildMobileConfig(caDER: bundle.caDER)
        let xml = String(data: profile, encoding: .utf8) ?? ""
        #expect(xml.contains("com.apple.security.root"))
        #expect(xml.contains("NX2Apple"))
    }
}
