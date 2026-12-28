import Foundation
import CryptoKit
import Security
import Network

/// Pure Swift + CryptoKit ASN.1 DER X.509 v3 local Root CA & SAN server certificate generator.
/// Works natively on iOS/iPadOS (no openssl binary required) and gracefully degrades to plain HTTP if Keychain refuses identity creation.
public enum ShellPhonePadTLS {
    public struct LANInterface: Identifiable, Equatable, Sendable {
        public var id: String { "\(name):\(ip)" }
        public let name: String
        public let ip: String
    }

    public struct CertificateBundle: Sendable {
        public let caDER: Data
        public let serverDER: Data
        public let serverKeyDER: Data
        public let serverKeyX963: Data
        public let coveredIPs: [String]
    }

    public static func activeLANInterfaces() -> [LANInterface] {
        var result: [LANInterface] = []
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else { return [] }
        defer { freeifaddrs(ifaddrPtr) }

        var seen = Set<String>()
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let ifa = current.pointee
            let flags = Int32(ifa.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: ifa.ifa_name)
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: host)
                    if !ip.hasPrefix("169.254.") && !ip.hasPrefix("127.") && seen.insert(ip).inserted {
                        result.append(LANInterface(name: name, ip: ip))
                    }
                }
            }
            ptr = ifa.ifa_next
        }
        return result.sorted { a, b in
            let sa = a.name == "en0" ? 0 : (a.name.hasPrefix("bridge") ? 1 : 2)
            let sb = b.name == "en0" ? 0 : (b.name.hasPrefix("bridge") ? 1 : 2)
            return sa != sb ? sa < sb : a.ip < b.ip
        }
    }

    public static func generateLocalBundle(lanIPs: [String]) throws -> CertificateBundle {
        let ips = Array(Set(lanIPs + ["127.0.0.1"])).sorted()
        let caKey = P256.Signing.PrivateKey()
        let caDER = try buildCertificate(
            subjectCN: "NX2Apple Wireless Gamepad Local CA",
            issuerCN: "NX2Apple Wireless Gamepad Local CA",
            subjectPublicKeyX963: caKey.publicKey.x963Representation,
            signingKey: caKey,
            isCA: true,
            sanIPs: [],
            validityDays: 3650
        )

        let srvKey = P256.Signing.PrivateKey()
        let srvDER = try buildCertificate(
            subjectCN: ips.first ?? "127.0.0.1",
            issuerCN: "NX2Apple Wireless Gamepad Local CA",
            subjectPublicKeyX963: srvKey.publicKey.x963Representation,
            signingKey: caKey,
            isCA: false,
            sanIPs: ips,
            validityDays: 395
        )
        return CertificateBundle(
            caDER: caDER,
            serverDER: srvDER,
            serverKeyDER: srvKey.derRepresentation,
            serverKeyX963: srvKey.x963Representation,
            coveredIPs: ips
        )
    }

    public static func makeIdentity(from bundle: CertificateBundle) -> SecIdentity? {
        guard let cert = SecCertificateCreateWithData(nil, bundle.serverDER as CFData) else { return nil }
        let keyAttrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits as String: 256
        ]
        var err: Unmanaged<CFError>?
        guard let privKey = SecKeyCreateWithData(bundle.serverKeyX963 as CFData, keyAttrs as CFDictionary, &err) else {
            return nil
        }

        // Clean previous ephemeral items under the same tag
        let tag = Data("org.nxnative.shell.phonepad.server".utf8)
        let delKey: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tag
        ]
        SecItemDelete(delKey as CFDictionary)
        let delCert: [String: Any] = [
            kSecClass as String: kSecClassCertificate,
            kSecAttrLabel as String: "NX2Apple PhonePad Server"
        ]
        SecItemDelete(delCert as CFDictionary)

        let addKey: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecValueRef as String: privKey,
            kSecAttrApplicationTag as String: tag,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        guard SecItemAdd(addKey as CFDictionary, nil) == errSecSuccess else { return nil }

        let addCert: [String: Any] = [
            kSecClass as String: kSecClassCertificate,
            kSecValueRef as String: cert,
            kSecAttrLabel as String: "NX2Apple PhonePad Server",
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        guard SecItemAdd(addCert as CFDictionary, nil) == errSecSuccess else { return nil }

        let query: [String: Any] = [
            kSecClass as String: kSecClassIdentity,
            kSecAttrApplicationTag as String: tag,
            kSecReturnRef as String: true
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let item else { return nil }
        return (item as! SecIdentity)
    }

    public static func makeTLSOptions(identity: SecIdentity) -> NWProtocolTLS.Options {
        let tls = NWProtocolTLS.Options()
        if let secID = sec_identity_create(identity) {
            sec_protocol_options_set_local_identity(tls.securityProtocolOptions, secID)
        }
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv12)
        return tls
    }

    public static func buildMobileConfig(caDER: Data) -> Data {
        let b64 = caDER.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>PayloadContent</key>
            <array>
                <dict>
                    <key>PayloadCertificateFileName</key>
                    <string>NX2Apple-Local-CA.cer</string>
                    <key>PayloadContent</key>
                    <data>
        \(b64)
                    </data>
                    <key>PayloadDisplayName</key>
                    <string>NX2Apple 无线手柄本地证书</string>
                    <key>PayloadIdentifier</key>
                    <string>org.nxnative.shell.phonepad.ca.cert</string>
                    <key>PayloadType</key>
                    <string>com.apple.security.root</string>
                    <key>PayloadUUID</key>
                    <string>A894D2B1-7F61-4E9A-9D82-1E32A41C0011</string>
                    <key>PayloadVersion</key>
                    <integer>1</integer>
                </dict>
            </array>
            <key>PayloadDisplayName</key>
            <string>NX2Apple 无线手柄本地 HTTPS 证书</string>
            <key>PayloadIdentifier</key>
            <string>org.nxnative.shell.phonepad.ca.profile</string>
            <key>PayloadOrganization</key>
            <string>NX2Apple Local</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>A894D2B1-7F61-4E9A-9D82-1E32A41C0010</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
        </dict>
        </plist>
        """
        return Data(xml.utf8)
    }

    // MARK: - Minimal ASN.1 DER X.509 v3 Builder

    private static func buildCertificate(
        subjectCN: String,
        issuerCN: String,
        subjectPublicKeyX963: Data,
        signingKey: P256.Signing.PrivateKey,
        isCA: Bool,
        sanIPs: [String],
        validityDays: Int
    ) throws -> Data {
        let now = Date().addingTimeInterval(-300)
        let expiry = Date().addingTimeInterval(Double(validityDays) * 86400)
        var serialBytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, serialBytes.count, &serialBytes)
        serialBytes[0] &= 0x7F
        if serialBytes[0] == 0 { serialBytes[0] = 1 }

        let version = derTag(0xA0, derInteger([0x02]))
        let serial = derInteger(serialBytes)
        let sigAlg = derSeq([derOID([1, 2, 840, 10045, 4, 3, 2])]) // ecdsa-with-SHA256
        let issuer = derName(cn: issuerCN)
        let validity = derSeq([derUTCTime(now), derUTCTime(expiry)])
        let subject = derName(cn: subjectCN)
        let spki = derSeq([
            derSeq([
                derOID([1, 2, 840, 10045, 2, 1]), // id-ecPublicKey
                derOID([1, 2, 840, 10045, 3, 1, 7]) // prime256v1
            ]),
            derBitString(subjectPublicKeyX963)
        ])

        var exts: [Data] = []
        if isCA {
            // Basic Constraints: critical, CA:TRUE
            exts.append(derSeq([
                derOID([2, 5, 29, 19]),
                derBool(true),
                derOctetString(derSeq([derBool(true)]))
            ]))
            // Key Usage: critical, keyCertSign + cRLSign (bits 5,6 -> 0x06, unused=1)
            exts.append(derSeq([
                derOID([2, 5, 29, 15]),
                derBool(true),
                derOctetString(derBitString(Data([0x06]), unusedBits: 1))
            ]))
        } else {
            exts.append(derSeq([
                derOID([2, 5, 29, 19]),
                derOctetString(derSeq([]))
            ]))
            // Subject Alternative Name (localhost + IPv4 entries)
            var sanEntries: [Data] = [derTag(0x82, Data("localhost".utf8))]
            for ip in sanIPs {
                let octets = ip.split(separator: ".").compactMap { UInt8($0) }
                if octets.count == 4 {
                    sanEntries.append(derTag(0x87, Data(octets)))
                }
            }
            exts.append(derSeq([
                derOID([2, 5, 29, 17]),
                derOctetString(derSeq(sanEntries))
            ]))
        }
        let extField = derTag(0xA3, derSeq(exts))
        let tbs = derSeq([version, serial, sigAlg, issuer, validity, subject, spki, extField])
        let sig = try signingKey.signature(for: tbs).derRepresentation
        return derSeq([tbs, sigAlg, derBitString(sig)])
    }

    private static func derName(cn: String) -> Data {
        let rdn = derSet([derSeq([derOID([2, 5, 4, 3]), derUTF8String(cn)])])
        return derSeq([rdn])
    }

    private static func derLen(_ n: Int) -> Data {
        if n < 0x80 { return Data([UInt8(n)]) }
        var tmp = n
        var bytes: [UInt8] = []
        while tmp > 0 { bytes.insert(UInt8(tmp & 0xFF), at: 0); tmp >>= 8 }
        return Data([0x80 | UInt8(bytes.count)] + bytes)
    }

    private static func derTag(_ tag: UInt8, _ content: Data) -> Data {
        var out = Data([tag])
        out.append(derLen(content.count))
        out.append(content)
        return out
    }

    private static func derSeq(_ items: [Data]) -> Data {
        derTag(0x30, items.reduce(into: Data()) { $0.append($1) })
    }
    private static func derSet(_ items: [Data]) -> Data {
        derTag(0x31, items.reduce(into: Data()) { $0.append($1) })
    }
    private static func derOctetString(_ d: Data) -> Data { derTag(0x04, d) }
    private static func derUTF8String(_ s: String) -> Data { derTag(0x0C, Data(s.utf8)) }
    private static func derBool(_ v: Bool) -> Data { derTag(0x01, Data([v ? 0xFF : 0x00])) }

    private static func derInteger(_ bytes: [UInt8]) -> Data {
        var b = bytes
        if let first = b.first, (first & 0x80) != 0 { b.insert(0, at: 0) }
        return derTag(0x02, Data(b))
    }

    private static func derBitString(_ d: Data, unusedBits: UInt8 = 0) -> Data {
        var body = Data([unusedBits])
        body.append(d)
        return derTag(0x03, body)
    }

    private static func derOID(_ arcs: [UInt64]) -> Data {
        guard arcs.count >= 2 else { return derTag(0x06, Data()) }
        var out: [UInt8] = [UInt8(arcs[0] * 40 + arcs[1])]
        for arc in arcs.dropFirst(2) {
            var v = arc
            var chunk: [UInt8] = [UInt8(v & 0x7F)]
            v >>= 7
            while v > 0 {
                chunk.insert(UInt8((v & 0x7F) | 0x80), at: 0)
                v >>= 7
            }
            out.append(contentsOf: chunk)
        }
        return derTag(0x06, Data(out))
    }

    private static func derUTCTime(_ date: Date) -> Data {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyMMddHHmmss'Z'"
        return derTag(0x17, Data(fmt.string(from: date).utf8))
    }
}
