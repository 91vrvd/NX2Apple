import Foundation
import Network

/// Dual-stack LAN HTTP/WS + HTTPS/WSS server powering the NX2Apple wireless phone/tablet/desktop gamepad.
/// Runs completely locally over Wi-Fi / personal hotspot without external internet dependencies.
package final class PhonePadServer: @unchecked Sendable {
    package struct Config: Sendable {
        package var httpPort: UInt16
        package var httpsPort: UInt16
        package var enableHTTPS: Bool
        package var requirePIN: Bool
        package var roomPIN: String
        package var roomLocked: Bool
        package var defaultTemplateId: String
        package var defaultMode: PhonePadMode
        package var activeGameTitleID: String?
        package var activeGameName: String?

        package init(
            httpPort: UInt16 = PhonePadProtocol.defaultHTTPPort,
            httpsPort: UInt16 = PhonePadProtocol.defaultHTTPSPort,
            enableHTTPS: Bool = true,
            requirePIN: Bool = true,
            roomPIN: String = PhonePadSecurity.generatePIN(),
            roomLocked: Bool = false,
            defaultTemplateId: String = PhonePadTemplateID.proClassic.rawValue,
            defaultMode: PhonePadMode = .pro,
            activeGameTitleID: String? = nil,
            activeGameName: String? = nil
        ) {
            self.httpPort = httpPort
            self.httpsPort = httpsPort
            self.enableHTTPS = enableHTTPS
            self.requirePIN = requirePIN
            self.roomPIN = roomPIN
            self.roomLocked = roomLocked
            self.defaultTemplateId = defaultTemplateId
            self.defaultMode = defaultMode
            self.activeGameTitleID = activeGameTitleID
            self.activeGameName = activeGameName
        }
    }

    package struct Status: Sendable {
        package var running: Bool
        package var httpReady: Bool
        package var httpsReady: Bool
        package var gameConnected: Bool
        package var gamePID: UInt32?
        package var tlsError: String?
        package var lastError: String?
    }

    package var onSnapshotsChanged: (@Sendable ([PhonePadDeviceSnapshot]) -> Void)?
    package var onStatusChanged: (@Sendable (Status) -> Void)?
    package var onLayoutSaved: (@Sendable (PhonePadCustomLayout) -> Void)?
    package var layoutArchiveProvider: (@Sendable () -> PhonePadLayoutArchive)?

    final class ClientConn {
        let id = UUID()
        let nw: NWConnection
        let remoteIP: String
        var buffer = Data()
        var isWebSocket = false
        var sessionToken: String?
        init(nw: NWConnection, remoteIP: String) {
            self.nw = nw
            self.remoteIP = remoteIP
        }
    }

    struct SessionEntry {
        var snapshot: PhonePadDeviceSnapshot
        weak var conn: ClientConn?
        var disconnectedAt: Date?
        var lastSeq: UInt16 = 0
    }

    let queue = DispatchQueue(label: "org.nxnative.phonepad.server", qos: .userInteractive)
    let bridge: PhonePadBridge
    var config = Config()
    var httpListener: NWListener?
    var httpsListener: NWListener?
    var tlsBundle: PhonePadTLS.IdentityBundle?
    var clients: [UUID: ClientConn] = [:]
    var sessions: [String: SessionEntry] = [:]
    var status = Status(running: false, httpReady: false, httpsReady: false, gameConnected: false, gamePID: nil, tlsError: nil, lastError: nil)
    var watchdogTimer: DispatchSourceTimer?
    var lastGameHelloAt: Date?
    var lastSnapshotEmitAt: Date = .distantPast
    var snapshotDirty = false

    package init(bridge: PhonePadBridge = PhonePadBridge()) {
        self.bridge = bridge
        setupBridgeCallbacks()
    }

    deinit { stop() }

    private func setupBridgeCallbacks() {
        bridge.onGameHello = { [weak self] pid in
            self?.queue.async {
                guard let self else { return }
                self.lastGameHelloAt = Date()
                let changed = !self.status.gameConnected || self.status.gamePID != pid
                self.status.gameConnected = true
                self.status.gamePID = pid
                if changed { self.emitStatusLocked() }
                for entry in self.sessions.values where entry.snapshot.connected {
                    self.bridge.sendState(
                        deviceId: entry.snapshot.deviceId,
                        preferredSlot: entry.snapshot.preferredSlot,
                        mode: entry.snapshot.mode,
                        frame: PhonePadProtocol.WSInputFrame(),
                        label: entry.snapshot.name
                    )
                }
            }
        }
        bridge.onSlotAssigned = { [weak self] devId, slot in
            self?.queue.async {
                guard let self else { return }
                for (tok, var entry) in self.sessions where entry.snapshot.deviceId == devId {
                    let mapped: Int? = slot < 8 ? Int(slot) : nil
                    if entry.snapshot.gamePlayerSlot != mapped {
                        entry.snapshot.gamePlayerSlot = mapped
                        self.sessions[tok] = entry
                        if let c = entry.conn {
                            self.sendJSON(to: c, obj: [
                                "type": "slot",
                                "playerSlot": mapped ?? entry.snapshot.preferredSlot,
                                "mode": entry.snapshot.mode.apiName
                            ])
                        }
                        self.emitSnapshotsLocked(force: true)
                    }
                }
            }
        }
        bridge.onRumble = { [weak self] devId, slot, low, high in
            self?.queue.async {
                guard let self else { return }
                let payload = PhonePadProtocol.encodeWSRumble(playerSlot: slot, low: low, high: high, durationMs: 55)
                let frame = PhonePadWS.encodeBinary(payload)
                for entry in self.sessions.values where entry.snapshot.deviceId == devId && entry.snapshot.connected {
                    if let c = entry.conn {
                        c.nw.send(content: frame, completion: .idempotent)
                    }
                }
            }
        }
    }

    package func start(
        config: Config,
        lanIPs: [String],
        customCertPath: String? = nil,
        customKeyPath: String? = nil,
        customHost: String? = nil
    ) {
        queue.async {
            self.stopLocked()
            self.config = config
            self.status = Status(running: true, httpReady: false, httpsReady: false, gameConnected: false, gamePID: nil, tlsError: nil, lastError: nil)
            self.bridge.start()

            do {
                let tcpParams = NWParameters.tcp
                tcpParams.allowLocalEndpointReuse = true
                if let port = NWEndpoint.Port(rawValue: config.httpPort) {
                    let listener = try NWListener(using: tcpParams, on: port)
                    self.configureListener(listener, isHTTPS: false)
                    listener.start(queue: self.queue)
                    self.httpListener = listener
                }
            } catch {
                self.status.lastError = "HTTP 启动失败: \(error.localizedDescription)"
            }

            if config.enableHTTPS {
                do {
                    let identity: SecIdentity
                    if let certP = customCertPath, !certP.isEmpty, let keyP = customKeyPath, !keyP.isEmpty {
                        identity = try PhonePadTLS.loadCustomPEMIdentity(certPath: certP, keyPath: keyP)
                        self.tlsBundle = try? PhonePadTLS.loadOrCreateIdentity(lanIPs: lanIPs, customHost: customHost)
                    } else {
                        let bundle = try PhonePadTLS.loadOrCreateIdentity(lanIPs: lanIPs, customHost: customHost)
                        self.tlsBundle = bundle
                        identity = bundle.identity
                    }
                    let tlsOpts = PhonePadTLS.makeTLSOptions(identity: identity)
                    let tlsParams = NWParameters(tls: tlsOpts, tcp: NWProtocolTCP.Options())
                    tlsParams.allowLocalEndpointReuse = true
                    if let port = NWEndpoint.Port(rawValue: config.httpsPort) {
                        let listener = try NWListener(using: tlsParams, on: port)
                        self.configureListener(listener, isHTTPS: true)
                        listener.start(queue: self.queue)
                        self.httpsListener = listener
                    }
                } catch {
                    self.status.tlsError = error.localizedDescription
                }
            }

            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now() + .milliseconds(33), repeating: .milliseconds(33))
            timer.setEventHandler { [weak self] in self?.tickLocked() }
            timer.resume()
            self.watchdogTimer = timer
            self.emitStatusLocked()
        }
    }

    package func stop() {
        queue.sync { self.stopLocked() }
    }

    private func stopLocked() {
        watchdogTimer?.cancel(); watchdogTimer = nil
        httpListener?.cancel(); httpListener = nil
        httpsListener?.cancel(); httpsListener = nil
        for c in clients.values { c.nw.cancel() }
        clients.removeAll()
        for entry in sessions.values { bridge.sendDisconnect(deviceId: entry.snapshot.deviceId) }
        sessions.removeAll()
        bridge.stop()
        status = Status(running: false, httpReady: false, httpsReady: false, gameConnected: false, gamePID: nil, tlsError: nil, lastError: nil)
        emitStatusLocked()
        emitSnapshotsLocked(force: true)
    }

    package func updateConfig(_ mutate: @escaping @Sendable (inout Config) -> Void) {
        queue.async {
            mutate(&self.config)
            for entry in self.sessions.values where entry.snapshot.connected {
                if let c = entry.conn {
                    self.sendJSON(to: c, obj: [
                        "type": "room_update",
                        "gameTitleID": self.config.activeGameTitleID ?? "",
                        "gameName": self.config.activeGameName ?? "",
                        "recommendedTemplate": self.config.defaultTemplateId,
                        "recommendedMode": self.config.defaultMode.apiName
                    ])
                }
            }
        }
    }

    package func setPlayerMode(token: String, mode: PhonePadMode) {
        queue.async {
            guard var entry = self.sessions[token] else { return }
            entry.snapshot.mode = mode
            self.sessions[token] = entry
            self.bridge.sendReorder(deviceId: entry.snapshot.deviceId, preferredSlot: entry.snapshot.preferredSlot, mode: mode, label: entry.snapshot.name)
            if let c = entry.conn {
                self.sendJSON(to: c, obj: ["type": "slot", "playerSlot": entry.snapshot.gamePlayerSlot ?? entry.snapshot.preferredSlot, "mode": mode.apiName])
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    package func setPlayerSlot(token: String, newSlot: Int) {
        queue.async {
            guard (0..<8).contains(newSlot), var entry = self.sessions[token] else { return }
            let oldSlot = entry.snapshot.preferredSlot
            if oldSlot == newSlot { return }
            if let otherKey = self.sessions.first(where: { $0.key != token && $0.value.snapshot.preferredSlot == newSlot })?.key,
               var other = self.sessions[otherKey] {
                other.snapshot.preferredSlot = oldSlot
                self.sessions[otherKey] = other
                self.bridge.sendReorder(deviceId: other.snapshot.deviceId, preferredSlot: oldSlot, mode: other.snapshot.mode, label: other.snapshot.name)
                if let oc = other.conn {
                    self.sendJSON(to: oc, obj: ["type": "slot", "playerSlot": oldSlot, "mode": other.snapshot.mode.apiName])
                }
            }
            entry.snapshot.preferredSlot = newSlot
            self.sessions[token] = entry
            self.bridge.sendReorder(deviceId: entry.snapshot.deviceId, preferredSlot: newSlot, mode: entry.snapshot.mode, label: entry.snapshot.name)
            if let c = entry.conn {
                self.sendJSON(to: c, obj: ["type": "slot", "playerSlot": newSlot, "mode": entry.snapshot.mode.apiName])
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    package func kickPlayer(token: String) {
        queue.async {
            guard let entry = self.sessions.removeValue(forKey: token) else { return }
            self.bridge.sendDisconnect(deviceId: entry.snapshot.deviceId)
            if let c = entry.conn {
                self.sendJSON(to: c, obj: ["type": "kicked", "reason": "房主已移除此手柄"])
                c.nw.cancel()
                self.clients.removeValue(forKey: c.id)
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    package func sendTestRumble(token: String) {
        queue.async {
            guard let entry = self.sessions[token], let c = entry.conn else { return }
            let slot = UInt8(entry.snapshot.gamePlayerSlot ?? entry.snapshot.preferredSlot)
            let payload = PhonePadProtocol.encodeWSRumble(playerSlot: slot, low: 0.85, high: 0.65, durationMs: 180)
            c.nw.send(content: PhonePadWS.encodeBinary(payload), completion: .idempotent)
        }
    }

    package func setPlayerTemplate(token: String, templateId: String, controlsJSON: String? = nil) {
        queue.async {
            guard var entry = self.sessions[token] else { return }
            entry.snapshot.templateId = templateId
            self.sessions[token] = entry
            if let c = entry.conn {
                var msg: [String: Any] = ["type": "apply_template", "templateId": templateId]
                if let json = controlsJSON, !json.isEmpty { msg["controlsJSON"] = json }
                self.sendJSON(to: c, obj: msg)
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    package func broadcastTemplate(templateId: String, controlsJSON: String? = nil) {
        queue.async {
            for (tok, var entry) in self.sessions {
                entry.snapshot.templateId = templateId
                self.sessions[tok] = entry
                if let c = entry.conn, entry.snapshot.connected {
                    var msg: [String: Any] = ["type": "apply_template", "templateId": templateId]
                    if let json = controlsJSON, !json.isEmpty { msg["controlsJSON"] = json }
                    self.sendJSON(to: c, obj: msg)
                }
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    private func configureListener(_ listener: NWListener, isHTTPS: Bool) {
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                if isHTTPS { self.status.httpsReady = true; self.status.tlsError = nil }
                else { self.status.httpReady = true }
                self.emitStatusLocked()
            case .failed(let err):
                if isHTTPS { self.status.httpsReady = false; self.status.tlsError = err.localizedDescription }
                else { self.status.httpReady = false; self.status.lastError = err.localizedDescription }
                self.emitStatusLocked()
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] nw in self?.acceptConnection(nw) }
    }

    private func acceptConnection(_ nw: NWConnection) {
        let remoteIP: String
        if case .hostPort(let host, _) = nw.endpoint {
            remoteIP = "\(host)".components(separatedBy: "%").first ?? "\(host)"
        } else {
            remoteIP = ""
        }
        let client = ClientConn(nw: nw, remoteIP: remoteIP)
        clients[client.id] = client
        nw.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.handleDisconnect(client)
            default: break
            }
        }
        nw.start(queue: queue)
        receiveLoop(client)
    }

    private func receiveLoop(_ client: ClientConn) {
        client.nw.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                client.buffer.append(data)
                if client.isWebSocket { self.processWSBuffer(client) }
                else { self.processHTTPBuffer(client) }
            }
            if isComplete || error != nil {
                self.handleDisconnect(client)
                return
            }
            if self.clients[client.id] != nil { self.receiveLoop(client) }
        }
    }

    func handleDisconnect(_ client: ClientConn) {
        guard clients.removeValue(forKey: client.id) != nil else { return }
        if let token = client.sessionToken, var entry = sessions[token], entry.conn === client {
            entry.conn = nil
            entry.snapshot.connected = false
            entry.snapshot.buttons = 0
            entry.snapshot.lx = 0; entry.snapshot.ly = 0
            entry.snapshot.rx = 0; entry.snapshot.ry = 0
            entry.disconnectedAt = Date()
            sessions[token] = entry
            bridge.sendState(deviceId: entry.snapshot.deviceId, preferredSlot: entry.snapshot.preferredSlot, mode: entry.snapshot.mode, frame: PhonePadProtocol.WSInputFrame(), label: entry.snapshot.name)
            emitSnapshotsLocked(force: true)
        }
    }

    private func tickLocked() {
        let now = Date()
        var evicted = false
        for (tok, var entry) in sessions {
            if !entry.snapshot.connected, let since = entry.disconnectedAt, now.timeIntervalSince(since) > 30.0 {
                bridge.sendDisconnect(deviceId: entry.snapshot.deviceId)
                sessions.removeValue(forKey: tok)
                evicted = true
            } else if entry.snapshot.connected, now.timeIntervalSince(entry.snapshot.lastPacketAt) > 1.5,
                      (entry.snapshot.buttons != 0 || entry.snapshot.lx != 0 || entry.snapshot.ly != 0 || entry.snapshot.rx != 0 || entry.snapshot.ry != 0) {
                entry.snapshot.buttons = 0
                entry.snapshot.lx = 0; entry.snapshot.ly = 0
                entry.snapshot.rx = 0; entry.snapshot.ry = 0
                sessions[tok] = entry
                bridge.sendState(deviceId: entry.snapshot.deviceId, preferredSlot: entry.snapshot.preferredSlot, mode: entry.snapshot.mode, frame: PhonePadProtocol.WSInputFrame(), label: entry.snapshot.name)
                snapshotDirty = true
            }
        }
        if status.gameConnected, let helloAt = lastGameHelloAt, now.timeIntervalSince(helloAt) > 6.5 {
            status.gameConnected = false
            status.gamePID = nil
            emitStatusLocked()
        }
        if evicted || (snapshotDirty && now.timeIntervalSince(lastSnapshotEmitAt) >= 0.033) {
            emitSnapshotsLocked(force: true)
        }
    }

    func emitSnapshotsLocked(force: Bool) {
        guard force || snapshotDirty else { return }
        snapshotDirty = false
        lastSnapshotEmitAt = Date()
        let ordered = sessions.values.map(\.snapshot).sorted { $0.preferredSlot < $1.preferredSlot }
        onSnapshotsChanged?(ordered)
    }

    func emitStatusLocked() {
        onStatusChanged?(status)
    }
}
