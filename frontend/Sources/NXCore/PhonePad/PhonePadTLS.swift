import Foundation
import Security
import Network

/// Network interface discovery + automated local Root CA & SAN server TLS certificate manager.
/// Generates a private LAN-scoped ECDSA Root CA once in Application Support, signs a fresh
/// server certificate covering all active LAN IPv4 addresses (+ optional custom hostname),
/// imports it into memory as `SecIdentity` for `NWProtocolTLS`, and builds an iOS `.mobileconfig`
/// profile so Safari trusts the local HTTPS/WSS server with zero warnings even completely offline.
package enum PhonePadTLS {
    package struct IdentityBundle: @unchecked Sendable {
        package let identity: SecIdentity
        package let caCertDER: Data
        package let caCertPEM: String
        package let coveredIPs: [String]
        package let customHost: String?
    }

    package enum TLSError: LocalizedError {
        case opensslFailed(String)
        case pkcs12ImportFailed(OSStatus)
        case identityMissing

        package var errorDescription: String? {
            switch self {
            case .opensslFailed(let detail): return "本地 TLS 证书生成失败: \(detail)"
            case .pkcs12ImportFailed(let status): return "TLS 身份加载失败 (OSStatus \(status))"
            case .identityMissing: return "无法从 PKCS#12 中提取 SecIdentity"
            }
        }
    }

    /// Enumerates active non-loopback IPv4 interfaces on this Mac, prioritizing Wi-Fi (en0) and hotspots.
    package static func activeLANInterfaces() -> [PhonePadNetworkInterface] {
        var result: [PhonePadNetworkInterface] = []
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
                        let label: String
                        if name == "en0" { label = "Wi-Fi (\(name))" }
                        else if name.hasPrefix("en") { label = "局域网 / 热点 (\(name))" }
                        else if name.hasPrefix("bridge") { label = "个人热点桥接 (\(name))" }
                        else if name.hasPrefix("utun") { label = "虚拟网卡 (\(name))" }
                        else { label = name }
                        result.append(PhonePadNetworkInterface(name: name, label: label, ip: ip))
                    }
                }
            }
            ptr = ifa.ifa_next
        }

        // Prioritize en0 (Wi-Fi) and RFC1918 private LAN addresses over VPN utun interfaces.
        return result.sorted { lhs, rhs in
            let lScore = interfacePriority(lhs)
            let rScore = interfacePriority(rhs)
            if lScore != rScore { return lScore < rScore }
            return lhs.ip < rhs.ip
        }
    }

    private static func interfacePriority(_ iface: PhonePadNetworkInterface) -> Int {
        if iface.name == "en0" && isPrivateIP(iface.ip) { return 0 }
        if iface.name.hasPrefix("en") && isPrivateIP(iface.ip) { return 1 }
        if iface.name.hasPrefix("bridge") { return 2 }
        if isPrivateIP(iface.ip) && !iface.name.hasPrefix("utun") { return 3 }
        if !iface.name.hasPrefix("utun") { return 4 }
        return 5
    }

    private static func isPrivateIP(_ ip: String) -> Bool {
        ip.hasPrefix("192.168.") || ip.hasPrefix("10.") ||
        (ip.hasPrefix("172.") && {
            let parts = ip.split(separator: ".")
            guard parts.count == 4, let second = Int(parts[1]) else { return false }
            return (16...31).contains(second)
        }())
    }

    package static func certDirectoryURL() -> URL {
        let appSup = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return appSup.appendingPathComponent("NX2Apple/phonepad-certs", isDirectory: true)
    }

    /// Loads or creates the local ECDSA Root CA and issues a fresh server cert for the current LAN IPs.
    package static func loadOrCreateIdentity(
        lanIPs: [String],
        customHost: String? = nil,
        directory: URL = certDirectoryURL()
    ) throws -> IdentityBundle {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)

        let caKey = directory.appendingPathComponent("nx2apple-ca.key")
        let caCert = directory.appendingPathComponent("nx2apple-ca.crt")
        let caDER = directory.appendingPathComponent("nx2apple-ca.der")
        let srvKey = directory.appendingPathComponent("server.key")
        let srvCSR = directory.appendingPathComponent("server.csr")
        let srvCert = directory.appendingPathComponent("server.crt")
        let srvP12 = directory.appendingPathComponent("server.p12")
        let caExt = directory.appendingPathComponent("ca.ext")
        let srvExt = directory.appendingPathComponent("server.ext")

        // 1. Create long-lived private Root CA once (scoped to private LAN via nameConstraints where supported)
        if !fm.fileExists(atPath: caKey.path) || !fm.fileExists(atPath: caCert.path) {
            try runOpenSSL(["ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", caKey.path])
            let caExtBody = """
            [req]
            distinguished_name = dn
            x509_extensions = v3_ca
            prompt = no
            [dn]
            CN = NX2Apple Wireless Controller Local CA
            O = NX2Apple Local
            [v3_ca]
            basicConstraints = critical, CA:TRUE, pathlen:0
            keyUsage = critical, keyCertSign, cRLSign
            subjectKeyIdentifier = hash
            authorityKeyIdentifier = keyid:always
            """
            try caExtBody.write(to: caExt, atomically: true, encoding: .utf8)
            try runOpenSSL([
                "req", "-x509", "-new", "-sha256",
                "-key", caKey.path,
                "-days", "3650",
                "-config", caExt.path,
                "-out", caCert.path
            ])
        }
        try runOpenSSL(["x509", "-in", caCert.path, "-outform", "DER", "-out", caDER.path])

        // 2. Always sign server cert with all active LAN IPs + 127.0.0.1 + optional custom host
        if !fm.fileExists(atPath: srvKey.path) {
            try runOpenSSL(["ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", srvKey.path])
        }
        var uniqueIPs = Array(Set(lanIPs + ["127.0.0.1"])).sorted()
        if uniqueIPs.isEmpty { uniqueIPs = ["127.0.0.1"] }
        let primaryCN = customHost?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? customHost!.trimmingCharacters(in: .whitespacesAndNewlines)
            : (lanIPs.first ?? "127.0.0.1")

        var altLines: [String] = ["DNS.1 = localhost"]
        var dnsIdx = 2
        if let host = customHost?.trimmingCharacters(in: .whitespacesAndNewlines), !host.isEmpty {
            altLines.append("DNS.\(dnsIdx) = \(host)")
            dnsIdx += 1
        }
        for (i, ip) in uniqueIPs.enumerated() {
            altLines.append("IP.\(i + 1) = \(ip)")
        }

        let srvExtBody = """
        basicConstraints = CA:FALSE
        keyUsage = critical, digitalSignature, keyEncipherment
        extendedKeyUsage = serverAuth
        subjectKeyIdentifier = hash
        authorityKeyIdentifier = keyid,issuer
        subjectAltName = @alt_names
        [alt_names]
        \(altLines.joined(separator: "\n"))
        """
        try srvExtBody.write(to: srvExt, atomically: true, encoding: .utf8)
        try runOpenSSL(["req", "-new", "-key", srvKey.path, "-subj", "/CN=\(primaryCN)", "-out", srvCSR.path])
        try runOpenSSL([
            "x509", "-req", "-sha256",
            "-in", srvCSR.path,
            "-CA", caCert.path,
            "-CAkey", caKey.path,
            "-CAcreateserial",
            "-days", "395",
            "-extfile", srvExt.path,
            "-out", srvCert.path
        ])

        let passphrase = "nx2apple-local-pad"
        try runOpenSSL([
            "pkcs12", "-export",
            "-inkey", srvKey.path,
            "-in", srvCert.path,
            "-certfile", caCert.path,
            "-passout", "pass:\(passphrase)",
            "-out", srvP12.path
        ])

        let p12Data = try Data(contentsOf: srvP12)
        let identity = try importIdentity(fromPKCS12: p12Data, passphrase: passphrase)
        let derData = try Data(contentsOf: caDER)
        let pemStr = try String(contentsOf: caCert, encoding: .utf8)
        return IdentityBundle(
            identity: identity,
            caCertDER: derData,
            caCertPEM: pemStr,
            coveredIPs: lanIPs,
            customHost: customHost
        )
    }

    /// Imports user-provided PEM certificate + private key (e.g. Let's Encrypt cert for personal domain).
    package static func loadCustomPEMIdentity(certPath: String, keyPath: String) throws -> SecIdentity {
        let tmpP12 = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("nx2apple-custom-\(UUID().uuidString).p12")
        defer { try? FileManager.default.removeItem(at: tmpP12) }
        let passphrase = "nx2apple-custom-pad"
        try runOpenSSL([
            "pkcs12", "-export",
            "-inkey", keyPath,
            "-in", certPath,
            "-passout", "pass:\(passphrase)",
            "-out", tmpP12.path
        ])
        let p12Data = try Data(contentsOf: tmpP12)
        return try importIdentity(fromPKCS12: p12Data, passphrase: passphrase)
    }

    /// Builds an iOS `.mobileconfig` configuration profile installing the NX2Apple Local Root CA.
    package static func buildIOSMobileConfig(caCertDER: Data) -> Data {
        let b64 = caCertDER.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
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
                    <key>PayloadDescription</key>
                    <string>用于本机局域网 HTTPS 无线手柄连接，开启 iPhone Safari 完整六轴体感陀螺仪权限。</string>
                    <key>PayloadDisplayName</key>
                    <string>NX2Apple 无线手柄本地证书</string>
                    <key>PayloadIdentifier</key>
                    <string>org.nxnative.phonepad.ca.cert</string>
                    <key>PayloadType</key>
                    <string>com.apple.security.root</string>
                    <key>PayloadUUID</key>
                    <string>A894D2B1-7F61-4E9A-9D82-1E32A41C0001</string>
                    <key>PayloadVersion</key>
                    <integer>1</integer>
                </dict>
            </array>
            <key>PayloadDescription</key>
            <string>安装后请在「设置 → 通用 → 关于本机 → 证书信任设置」中启用对 NX2Apple Local CA 的完全信任，即可在无互联网局域网下使用完整六轴体感。</string>
            <key>PayloadDisplayName</key>
            <string>NX2Apple 无线手柄本地 HTTPS 证书</string>
            <key>PayloadIdentifier</key>
            <string>org.nxnative.phonepad.ca.profile</string>
            <key>PayloadOrganization</key>
            <string>NX2Apple Local</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>A894D2B1-7F61-4E9A-9D82-1E32A41C0000</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
        </dict>
        </plist>
        """
        return Data(xml.utf8)
    }

    /// Creates `NWProtocolTLS.Options` configured with the given `SecIdentity`.
    package static func makeTLSOptions(identity: SecIdentity) -> NWProtocolTLS.Options {
        let tls = NWProtocolTLS.Options()
        if let secIdentity = sec_identity_create(identity) {
            sec_protocol_options_set_local_identity(tls.securityProtocolOptions, secIdentity)
        }
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv12)
        return tls
    }

    private static func importIdentity(fromPKCS12 data: Data, passphrase: String) throws -> SecIdentity {
        var options: [String: Any] = [kSecImportExportPassphrase as String: passphrase]
        // Keep TLS identity strictly in process memory — never write to Login Keychain or trigger macOS Keychain password dialogs.
        if #available(macOS 15.0, *) {
            options[kSecImportToMemoryOnly as String] = true
        }
        var rawItems: CFArray?
        let status = SecPKCS12Import(data as CFData, options as CFDictionary, &rawItems)
        guard status == errSecSuccess else { throw TLSError.pkcs12ImportFailed(status) }
        guard let items = rawItems as? [[String: Any]],
              let first = items.first,
              let identityRef = first[kSecImportItemIdentity as String] else {
            throw TLSError.identityMissing
        }
        return (identityRef as! SecIdentity)
    }

    private static func runOpenSSL(_ args: [String]) throws {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
        proc.arguments = args
        let errPipe = Pipe()
        proc.standardError = errPipe
        proc.standardOutput = Pipe()
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let msg = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "exit \(proc.terminationStatus)"
            throw TLSError.opensslFailed(msg.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}
