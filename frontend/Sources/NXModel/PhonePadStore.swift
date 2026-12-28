import Foundation
import Combine
import NXCore

/// Main-actor observable store managing the wireless phone gamepad server, active devices,
/// room security settings, and per-game / custom layout persistence.
@MainActor
package final class PhonePadStore: ObservableObject {
    @Published package private(set) var running = false
    @Published package private(set) var httpReady = false
    @Published package private(set) var httpsReady = false
    @Published package private(set) var gameConnected = false
    @Published package private(set) var gamePID: UInt32?
    @Published package private(set) var tlsError: String?
    @Published package private(set) var lastError: String?
    @Published package private(set) var devices: [PhonePadDeviceSnapshot] = []
    @Published package private(set) var interfaces: [PhonePadNetworkInterface] = []

    @Published package var selectedInterfaceIP: String = "" { didSet { saveDefaults() } }
    @Published package var transportMode: PhonePadTransportMode = .httpsLocalCA { didSet { saveDefaults() } }
    @Published package var httpPort: UInt16 = PhonePadProtocol.defaultHTTPPort { didSet { saveDefaults() } }
    @Published package var httpsPort: UInt16 = PhonePadProtocol.defaultHTTPSPort { didSet { saveDefaults() } }
    @Published package var requirePIN: Bool = true {
        didSet { saveDefaults(); pushConfigUpdate() }
    }
    @Published package var roomPIN: String = PhonePadSecurity.generatePIN() {
        didSet { pushConfigUpdate() }
    }
    @Published package var roomLocked: Bool = false {
        didSet { pushConfigUpdate() }
    }
    @Published package var defaultTemplateId: String = PhonePadTemplateID.proClassic.rawValue {
        didSet { saveDefaults(); pushConfigUpdate() }
    }
    @Published package var defaultMode: PhonePadMode = .pro {
        didSet { saveDefaults(); pushConfigUpdate() }
    }
    @Published package var customDomainHost: String = "" { didSet { saveDefaults() } }
    @Published package var customCertPath: String = "" { didSet { saveDefaults() } }
    @Published package var customKeyPath: String = "" { didSet { saveDefaults() } }
    @Published package var autoStartOnLaunch: Bool = false { didSet { saveDefaults() } }
    @Published package var activeGameTitleID: String?
    @Published package var activeGameName: String?
    @Published package private(set) var layoutArchive: PhonePadLayoutArchive = PhonePadLayoutArchive()

    private let server: PhonePadServer
    private let defaults: UserDefaults
    private let archiveURL: URL
    private let keyPrefix = "phonePad."

    package init(
        server: PhonePadServer = PhonePadServer(),
        defaults: UserDefaults = .standard,
        archiveURL: URL = PhonePadLayoutArchive.defaultFileURL()
    ) {
        self.server = server
        self.defaults = defaults
        self.archiveURL = archiveURL
        loadDefaults()
        self.layoutArchive = PhonePadLayoutArchive.load(from: archiveURL)
        refreshInterfaces()
        wireServer()
    }

    private func wireServer() {
        server.layoutArchiveProvider = { [archiveURL] in
            PhonePadLayoutArchive.load(from: archiveURL)
        }
        server.onStatusChanged = { [weak self] st in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.running = st.running
                self.httpReady = st.httpReady
                self.httpsReady = st.httpsReady
                self.gameConnected = st.gameConnected
                self.gamePID = st.gamePID
                self.tlsError = st.tlsError
                self.lastError = st.lastError
            }
        }
        server.onSnapshotsChanged = { [weak self] snaps in
            Task { @MainActor [weak self] in
                self?.devices = snaps
            }
        }
        server.onLayoutSaved = { [weak self] layout in
            Task { @MainActor [weak self] in
                self?.upsertCustomLayout(layout)
            }
        }
    }

    package func refreshInterfaces() {
        let found = PhonePadTLS.activeLANInterfaces()
        interfaces = found
        if selectedInterfaceIP.isEmpty || !found.contains(where: { $0.ip == selectedInterfaceIP }) {
            selectedInterfaceIP = found.first?.ip ?? "127.0.0.1"
        }
    }

    /// Primary QR code URL based on selected transport mode & PIN.
    package var connectURL: String {
        let host: String
        let scheme: String
        let port: UInt16
        switch transportMode {
        case .httpsLocalCA:
            scheme = "https"
            host = selectedInterfaceIP.isEmpty ? "127.0.0.1" : selectedInterfaceIP
            port = httpsPort
        case .httpLAN:
            scheme = "http"
            host = selectedInterfaceIP.isEmpty ? "127.0.0.1" : selectedInterfaceIP
            port = httpPort
        case .customDomain:
            scheme = "https"
            let trimmed = customDomainHost.trimmingCharacters(in: .whitespacesAndNewlines)
            host = trimmed.isEmpty ? (selectedInterfaceIP.isEmpty ? "127.0.0.1" : selectedInterfaceIP) : trimmed
            port = httpsPort
        }
        let pinQuery = requirePIN ? "?pin=\(roomPIN)" : ""
        return "\(scheme)://\(host):\(port)/\(pinQuery)"
    }

    /// Secondary instant HTTP fallback URL (zero certificate prompt for basic buttons/sticks).
    package var fallbackHTTPURL: String {
        let host = selectedInterfaceIP.isEmpty ? "127.0.0.1" : selectedInterfaceIP
        let pinQuery = requirePIN ? "?pin=\(roomPIN)" : ""
        return "http://\(host):\(httpPort)/\(pinQuery)"
    }

    /// One-tap iOS `.mobileconfig` CA download URL over plain HTTP so iPhones can install trust first.
    package var iosCertProfileURL: String {
        let host = selectedInterfaceIP.isEmpty ? "127.0.0.1" : selectedInterfaceIP
        return "http://\(host):\(httpPort)/ca.mobileconfig"
    }

    package var connectedCount: Int {
        devices.filter(\.connected).count
    }

    package func startService() {
        refreshInterfaces()
        let lanIPs = interfaces.map(\.ip)
        let cfg = currentServerConfig()
        let useCustomCert = transportMode == .customDomain && !customCertPath.isEmpty && !customKeyPath.isEmpty
        server.start(
            config: cfg,
            lanIPs: lanIPs,
            customCertPath: useCustomCert ? customCertPath : nil,
            customKeyPath: useCustomCert ? customKeyPath : nil,
            customHost: transportMode == .customDomain ? customDomainHost : nil
        )
    }

    package func stopService() {
        server.stop()
    }

    package func toggleService() {
        if running { stopService() } else { startService() }
    }

    package func regeneratePIN() {
        roomPIN = PhonePadSecurity.generatePIN()
    }

    package func setMode(for token: String, mode: PhonePadMode) {
        server.setPlayerMode(token: token, mode: mode)
    }

    package func setPlayerSlot(for token: String, slot: Int) {
        server.setPlayerSlot(token: token, newSlot: slot)
    }

    package func kickDevice(token: String) {
        server.kickPlayer(token: token)
    }

    package func sendTestRumble(token: String) {
        server.sendTestRumble(token: token)
    }

    package func setPlayerTemplate(for token: String, templateId: String) {
        server.setPlayerTemplate(token: token, templateId: templateId)
    }

    package func pushTemplateToAll(templateId: String, controlsJSON: String? = nil) {
        server.broadcastTemplate(templateId: templateId, controlsJSON: controlsJSON)
    }

    /// Called when the user selects or launches a game in NX2Apple so joining phones automatically get the best layout.
    package func setActiveGame(titleID: String?, name: String?) {
        activeGameTitleID = titleID
        activeGameName = name
        if let tid = titleID?.uppercased(), let binding = layoutArchive.gameBindings[tid] {
            defaultTemplateId = binding.templateId
            defaultMode = binding.mode
        }
        pushConfigUpdate()
    }

    // MARK: - Layout & Per-Game Binding Management

    package func saveGameBinding(titleID: String, gameName: String, templateId: String, mode: PhonePadMode) {
        let key = titleID.uppercased()
        layoutArchive.gameBindings[key] = PhonePadGameBinding(titleID: key, gameName: gameName, templateId: templateId, mode: mode)
        persistArchive()
        if activeGameTitleID?.uppercased() == key {
            defaultTemplateId = templateId
            defaultMode = mode
        }
    }

    package func removeGameBinding(titleID: String) {
        layoutArchive.gameBindings.removeValue(forKey: titleID.uppercased())
        persistArchive()
    }

    package func upsertCustomLayout(_ layout: PhonePadCustomLayout) {
        if let idx = layoutArchive.customLayouts.firstIndex(where: { $0.id == layout.id }) {
            layoutArchive.customLayouts[idx] = layout
        } else {
            layoutArchive.customLayouts.insert(layout, at: 0)
        }
        persistArchive()
    }

    package func duplicateCustomLayout(id: String) {
        guard var copy = layoutArchive.customLayouts.first(where: { $0.id == id }) else { return }
        copy.id = UUID().uuidString
        copy.name += " 副本"
        copy.updatedAt = Date()
        layoutArchive.customLayouts.insert(copy, at: 0)
        persistArchive()
    }

    package func deleteCustomLayout(id: String) {
        layoutArchive.customLayouts.removeAll { $0.id == id }
        persistArchive()
    }

    package func exportLayoutsJSON() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(layoutArchive),
              let str = String(data: data, encoding: .utf8) else { return "{}" }
        return str
    }

    package func importLayoutsJSON(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(PhonePadLayoutArchive.self, from: data) else {
            return false
        }
        for l in decoded.customLayouts { upsertCustomLayout(l) }
        for (k, v) in decoded.gameBindings { layoutArchive.gameBindings[k] = v }
        persistArchive()
        return true
    }

    package func resetLayoutsToDefault() {
        layoutArchive = PhonePadLayoutArchive()
        persistArchive()
    }

    package func appWillTerminate() {
        if running { server.stop() }
    }

    private func currentServerConfig() -> PhonePadServer.Config {
        PhonePadServer.Config(
            httpPort: httpPort,
            httpsPort: httpsPort,
            enableHTTPS: true,
            requirePIN: requirePIN,
            roomPIN: roomPIN,
            roomLocked: roomLocked,
            defaultTemplateId: defaultTemplateId,
            defaultMode: defaultMode,
            activeGameTitleID: activeGameTitleID,
            activeGameName: activeGameName
        )
    }

    private func pushConfigUpdate() {
        guard running else { return }
        let cfg = currentServerConfig()
        server.updateConfig { $0 = cfg }
    }

    private func persistArchive() {
        try? layoutArchive.save(to: archiveURL)
    }

    private func loadDefaults() {
        if let ip = defaults.string(forKey: keyPrefix + "ip") { selectedInterfaceIP = ip }
        if let rawMode = defaults.string(forKey: keyPrefix + "transport"),
           let tm = PhonePadTransportMode(rawValue: rawMode) { transportMode = tm }
        if let tpl = defaults.string(forKey: keyPrefix + "template") { defaultTemplateId = tpl }
        let rawPad = defaults.integer(forKey: keyPrefix + "padMode")
        if let pm = PhonePadMode(rawValue: UInt8(clamping: rawPad)) { defaultMode = pm }
        if defaults.object(forKey: keyPrefix + "requirePIN") != nil {
            requirePIN = defaults.bool(forKey: keyPrefix + "requirePIN")
        }
        customDomainHost = defaults.string(forKey: keyPrefix + "customHost") ?? ""
        customCertPath = defaults.string(forKey: keyPrefix + "customCert") ?? ""
        customKeyPath = defaults.string(forKey: keyPrefix + "customKey") ?? ""
        autoStartOnLaunch = defaults.bool(forKey: keyPrefix + "autoStart")
    }

    private func saveDefaults() {
        defaults.set(selectedInterfaceIP, forKey: keyPrefix + "ip")
        defaults.set(transportMode.rawValue, forKey: keyPrefix + "transport")
        defaults.set(defaultTemplateId, forKey: keyPrefix + "template")
        defaults.set(Int(defaultMode.rawValue), forKey: keyPrefix + "padMode")
        defaults.set(requirePIN, forKey: keyPrefix + "requirePIN")
        defaults.set(customDomainHost, forKey: keyPrefix + "customHost")
        defaults.set(customCertPath, forKey: keyPrefix + "customCert")
        defaults.set(customKeyPath, forKey: keyPrefix + "customKey")
        defaults.set(autoStartOnLaunch, forKey: keyPrefix + "autoStart")
    }
}
