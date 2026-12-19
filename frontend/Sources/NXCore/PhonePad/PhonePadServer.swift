import Foundation
import Network

/// Dual-stack LAN HTTP/WS + HTTPS/WSS server powering the NX2Apple wireless phone gamepad.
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

    private final class ClientConn {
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

    private struct SessionEntry {
        var snapshot: PhonePadDeviceSnapshot
        weak var conn: ClientConn?
        var disconnectedAt: Date?
        var lastSeq: UInt16 = 0
    }

    private let queue = DispatchQueue(label: "org.nxnative.phonepad.server", qos: .userInteractive)
    private let bridge: PhonePadBridge
    private var config = Config()
    private var httpListener: NWListener?
    private var httpsListener: NWListener?
    private var tlsBundle: PhonePadTLS.IdentityBundle?
    private var clients: [UUID: ClientConn] = [:]
    private var sessions: [String: SessionEntry] = [:] // keyed by device token
    private var status = Status(running: false, httpReady: false, httpsReady: false, gameConnected: false, gamePID: nil, tlsError: nil, lastError: nil)
    private var watchdogTimer: DispatchSourceTimer?
    private var lastGameHelloAt: Date?
    private var lastSnapshotEmitAt: Date = .distantPast
    private var snapshotDirty = false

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
                // Push every currently connected phone's neutral state so a newly launched game registers them immediately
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

            // 1. Start HTTP / WS listener (always available for instant zero-cert LAN join)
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

            // 2. Start HTTPS / WSS listener (enables iOS Safari 6-axis gyro + WakeLock)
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

            // 3. Watchdog timer (idle release, 30s grace eviction, 30Hz UI flush, game heartbeat check)
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now() + .milliseconds(33), repeating: .milliseconds(33))
            timer.setEventHandler { [weak self] in self?.tickLocked() }
            timer.resume()
            self.watchdogTimer = timer
            self.emitStatusLocked()
        }
    }

    package func stop() {
        queue.sync {
            self.stopLocked()
        }
    }

    private func stopLocked() {
        watchdogTimer?.cancel(); watchdogTimer = nil
        httpListener?.cancel(); httpListener = nil
        httpsListener?.cancel(); httpsListener = nil
        for c in clients.values { c.nw.cancel() }
        clients.removeAll()
        for entry in sessions.values {
            bridge.sendDisconnect(deviceId: entry.snapshot.deviceId)
        }
        sessions.removeAll()
        bridge.stop()
        status = Status(running: false, httpReady: false, httpsReady: false, gameConnected: false, gamePID: nil, tlsError: nil, lastError: nil)
        emitStatusLocked()
        emitSnapshotsLocked(force: true)
    }

    package func updateConfig(_ mutate: @escaping @Sendable (inout Config) -> Void) {
        queue.async {
            mutate(&self.config)
            // Broadcast active game recommendation if changed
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
            self.bridge.sendReorder(
                deviceId: entry.snapshot.deviceId,
                preferredSlot: entry.snapshot.preferredSlot,
                mode: mode,
                label: entry.snapshot.name
            )
            if let c = entry.conn {
                self.sendJSON(to: c, obj: [
                    "type": "slot",
                    "playerSlot": entry.snapshot.gamePlayerSlot ?? entry.snapshot.preferredSlot,
                    "mode": mode.apiName
                ])
            }
            self.emitSnapshotsLocked(force: true)
        }
    }

    package func setPlayerSlot(token: String, newSlot: Int) {
        queue.async {
            guard (0..<8).contains(newSlot), var entry = self.sessions[token] else { return }
            let oldSlot = entry.snapshot.preferredSlot
            if oldSlot == newSlot { return }
            // Swap with another phone session occupying newSlot if any
            if let otherKey = self.sessions.first(where: { $0.key != token && $0.value.snapshot.preferredSlot == newSlot })?.key,
               var other = self.sessions[otherKey] {
                other.snapshot.preferredSlot = oldSlot
                self.sessions[otherKey] = other
                self.bridge.sendReorder(
                    deviceId: other.snapshot.deviceId,
                    preferredSlot: oldSlot,
                    mode: other.snapshot.mode,
                    label: other.snapshot.name
                )
                if let oc = other.conn {
                    self.sendJSON(to: oc, obj: ["type": "slot", "playerSlot": oldSlot, "mode": other.snapshot.mode.apiName])
                }
            }
            entry.snapshot.preferredSlot = newSlot
            self.sessions[token] = entry
            self.bridge.sendReorder(
                deviceId: entry.snapshot.deviceId,
                preferredSlot: newSlot,
                mode: entry.snapshot.mode,
                label: entry.snapshot.name
            )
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

    // MARK: - NWListener & Connection lifecycle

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
        listener.newConnectionHandler = { [weak self] nw in
            self?.acceptConnection(nw)
        }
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
            case .failed, .cancelled:
                self?.handleDisconnect(client)
            default:
                break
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
                if client.isWebSocket {
                    self.processWSBuffer(client)
                } else {
                    self.processHTTPBuffer(client)
                }
            }
            if isComplete || error != nil {
                self.handleDisconnect(client)
                return
            }
            if self.clients[client.id] != nil {
                self.receiveLoop(client)
            }
        }
    }

    private func handleDisconnect(_ client: ClientConn) {
        guard clients.removeValue(forKey: client.id) != nil else { return }
        if let token = client.sessionToken, var entry = sessions[token], entry.conn === client {
            entry.conn = nil
            entry.snapshot.connected = false
            entry.snapshot.buttons = 0
            entry.snapshot.lx = 0; entry.snapshot.ly = 0
            entry.snapshot.rx = 0; entry.snapshot.ry = 0
            entry.disconnectedAt = Date()
            sessions[token] = entry
            // Immediately zero out inputs to prevent stuck movement while preserving slot for 30s reconnect
            bridge.sendState(
                deviceId: entry.snapshot.deviceId,
                preferredSlot: entry.snapshot.preferredSlot,
                mode: entry.snapshot.mode,
                frame: PhonePadProtocol.WSInputFrame(),
                label: entry.snapshot.name
            )
            emitSnapshotsLocked(force: true)
        }
    }

    // MARK: - HTTP Routing

    private func processHTTPBuffer(_ client: ClientConn) {
        guard let req = PhonePadHTTP.parseRequest(from: client.buffer) else { return }
        client.buffer.removeFirst(req.totalBytes)

        // WebSocket upgrade on /ws
        if req.path == "/ws", let wsKey = req.headers["sec-websocket-key"] {
            client.isWebSocket = true
            let handshake = PhonePadHTTP.makeWebSocketHandshakeResponse(clientKey: wsKey)
            client.nw.send(content: handshake, completion: .contentProcessed { _ in })
            if !client.buffer.isEmpty { processWSBuffer(client) }
            return
        }

        let response: Data
        switch (req.method, req.path) {
        case ("GET", "/"), ("GET", "/index.html"):
            response = PhonePadHTTP.makeResponse(
                contentType: "text/html; charset=utf-8",
                body: Data(PhonePadWebHTML.document.utf8)
            )
        case ("GET", "/app.css"):
            response = PhonePadHTTP.makeResponse(
                contentType: "text/css; charset=utf-8",
                body: Data(PhonePadWebCSS.stylesheet.utf8)
            )
        case ("GET", "/app.js"):
            response = PhonePadHTTP.makeResponse(
                contentType: "application/javascript; charset=utf-8",
                body: Data(PhonePadWebJS.script.utf8)
            )
        case ("GET", "/editor.js"):
            response = PhonePadHTTP.makeResponse(
                contentType: "application/javascript; charset=utf-8",
                body: Data(PhonePadWebEditorJS.script.utf8)
            )
        case ("GET", "/manifest.webmanifest"):
            let manifest = ##"{"name":"NX2Apple 无线手柄","short_name":"NX2手柄","start_url":"/","display":"standalone","orientation":"landscape","background_color":"#0b0c10","theme_color":"#0b0c10"}"##
            response = PhonePadHTTP.makeResponse(
                contentType: "application/manifest+json; charset=utf-8",
                body: Data(manifest.utf8)
            )
        case ("GET", "/ca.mobileconfig"):
            if let der = tlsBundle?.caCertDER {
                response = PhonePadHTTP.makeResponse(
                    contentType: "application/x-apple-aspen-config",
                    extraHeaders: ["Content-Disposition": "attachment; filename=\"NX2Apple-Local-CA.mobileconfig\""],
                    body: PhonePadTLS.buildIOSMobileConfig(caCertDER: der)
                )
            } else {
                response = PhonePadHTTP.makeResponse(status: 404, reason: "Not Found", body: Data("Local CA not initialized".utf8))
            }
        case ("GET", "/ca.crt"):
            if let pem = tlsBundle?.caCertPEM {
                response = PhonePadHTTP.makeResponse(
                    contentType: "application/x-x509-ca-cert",
                    extraHeaders: ["Content-Disposition": "attachment; filename=\"NX2Apple-Local-CA.crt\""],
                    body: Data(pem.utf8)
                )
            } else {
                response = PhonePadHTTP.makeResponse(status: 404, reason: "Not Found", body: Data("Local CA not initialized".utf8))
            }
        case ("GET", "/api/info"):
            let archive = layoutArchiveProvider?() ?? PhonePadLayoutArchive()
            let layoutsData = (try? JSONEncoder().encode(archive.customLayouts)) ?? Data("[]".utf8)
            let layoutsJSON = String(data: layoutsData, encoding: .utf8) ?? "[]"
            let info: [String: Any] = [
                "requirePIN": config.requirePIN,
                "roomLocked": config.roomLocked,
                "gameConnected": status.gameConnected,
                "gameTitleID": config.activeGameTitleID ?? "",
                "gameName": config.activeGameName ?? "",
                "defaultTemplateId": config.defaultTemplateId,
                "defaultMode": config.defaultMode.apiName,
                "httpsAvailable": status.httpsReady,
                "httpsPort": config.httpsPort,
                "httpPort": config.httpPort,
                "customLayoutsRaw": layoutsJSON
            ]
            let body = (try? JSONSerialization.data(withJSONObject: info)) ?? Data("{}".utf8)
            response = PhonePadHTTP.makeResponse(contentType: "application/json; charset=utf-8", body: body)
        case ("POST", "/api/layouts"):
            if let layout = try? JSONDecoder().decode(PhonePadCustomLayout.self, from: req.body) {
                onLayoutSaved?(layout)
                response = PhonePadHTTP.makeResponse(contentType: "application/json", body: Data("{\"ok\":true}".utf8))
            } else {
                response = PhonePadHTTP.makeResponse(status: 400, reason: "Bad Request", body: Data("{\"ok\":false}".utf8))
            }
        default:
            response = PhonePadHTTP.makeResponse(status: 404, reason: "Not Found", body: Data("Not Found".utf8))
        }

        client.nw.send(content: response, completion: .contentProcessed { [weak self] _ in
            client.nw.cancel()
            self?.clients.removeValue(forKey: client.id)
        })
    }

    // MARK: - WebSocket Frame Dispatch

    private func processWSBuffer(_ client: ClientConn) {
        let frames = PhonePadWS.decodeFrames(from: &client.buffer)
        for frame in frames {
            switch frame.opcode {
            case .binary:
                handleBinaryInput(client, payload: frame.payload)
            case .text:
                handleTextControl(client, payload: frame.payload)
            case .ping:
                client.nw.send(content: PhonePadWS.encodeFrame(opcode: .pong, payload: frame.payload), completion: .idempotent)
            case .close:
                client.nw.send(content: PhonePadWS.encodeFrame(opcode: .close, payload: Data()), completion: .contentProcessed { _ in
                    client.nw.cancel()
                })
                handleDisconnect(client)
                return
            default:
                break
            }
        }
    }

    private func handleBinaryInput(_ client: ClientConn, payload: Data) {
        guard let token = client.sessionToken, var entry = sessions[token], entry.conn === client else { return }
        guard let frame = PhonePadProtocol.decodeWSInput(payload) else { return }

        let now = Date()
        entry.lastSeq = frame.seq
        entry.snapshot.buttons = frame.buttons
        entry.snapshot.lx = frame.lx; entry.snapshot.ly = frame.ly
        entry.snapshot.rx = frame.rx; entry.snapshot.ry = frame.ry
        if frame.flags.contains(.hasIMU) {
            entry.snapshot.gyroActive = true
            entry.snapshot.acc = (frame.ax, frame.ay, frame.az)
            entry.snapshot.gyro = (frame.gx, frame.gy, frame.gz)
        }
        entry.snapshot.lastPacketAt = now
        sessions[token] = entry
        snapshotDirty = true

        // Forward immediately to dmhost over loopback UDP (sub-millisecond)
        bridge.sendState(
            deviceId: entry.snapshot.deviceId,
            preferredSlot: entry.snapshot.preferredSlot,
            mode: entry.snapshot.mode,
            frame: frame,
            label: entry.snapshot.name
        )
    }

    private func handleTextControl(_ client: ClientConn, payload: Data) {
        guard let obj = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any],
              let type = obj["type"] as? String else { return }

        switch type {
        case "join":
            handleJoin(client, obj: obj)
        case "ping":
            let clientTs = obj["t"] ?? 0
            if let rtt = obj["rtt"] as? Int, let token = client.sessionToken, var entry = sessions[token] {
                entry.snapshot.rttMs = max(0, min(999, rtt))
                sessions[token] = entry
                snapshotDirty = true
            }
            sendJSON(to: client, obj: ["type": "pong", "t": clientTs])
        case "meta":
            guard let token = client.sessionToken, var entry = sessions[token] else { return }
            if let modeStr = obj["mode"] as? String {
                let nextMode = PhonePadMode.fromAPI(modeStr)
                if nextMode != entry.snapshot.mode {
                    entry.snapshot.mode = nextMode
                    bridge.sendReorder(deviceId: entry.snapshot.deviceId, preferredSlot: entry.snapshot.preferredSlot, mode: nextMode, label: entry.snapshot.name)
                }
            }
            if let tpl = obj["templateId"] as? String { entry.snapshot.templateId = tpl }
            if let bat = obj["battery"] as? Int { entry.snapshot.batteryPercent = max(0, min(100, bat)) }
            if let hasG = obj["hasGyro"] as? Bool { entry.snapshot.hasGyro = hasG }
            if let actG = obj["gyroActive"] as? Bool { entry.snapshot.gyroActive = actG }
            if let nm = obj["name"] as? String, !nm.trimmingCharacters(in: .whitespaces).isEmpty {
                entry.snapshot.name = String(nm.trimmingCharacters(in: .whitespaces).prefix(20))
            }
            sessions[token] = entry
            emitSnapshotsLocked(force: true)
        case "save_layout":
            if let dict = obj["layout"],
               let raw = try? JSONSerialization.data(withJSONObject: dict),
               let layout = try? JSONDecoder().decode(PhonePadCustomLayout.self, from: raw) {
                onLayoutSaved?(layout)
                sendJSON(to: client, obj: ["type": "layout_saved", "id": layout.id])
            }
        default:
            break
        }
    }

    private func handleJoin(_ client: ClientConn, obj: [String: Any]) {
        let pin = (obj["pin"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if config.requirePIN && pin != config.roomPIN {
            sendJSON(to: client, obj: ["type": "error", "code": "bad_pin", "message": "房间 PIN 码不正确"])
            return
        }
        let requestedToken = (obj["token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = String(((obj["name"] as? String) ?? "Phone").trimmingCharacters(in: .whitespacesAndNewlines).prefix(20))
        let platform = (obj["platform"] as? String) ?? "Web"
        let hasGyro = (obj["hasGyro"] as? Bool) ?? false
        let mode = PhonePadMode.fromAPI((obj["mode"] as? String) ?? config.defaultMode.apiName)
        let templateId = (obj["templateId"] as? String) ?? config.defaultTemplateId

        // 1. Reclaim existing slot within 30s grace window (seamless reconnect without unplugging virtual pad)
        if let tok = requestedToken, !tok.isEmpty, var existing = sessions[tok] {
            if let prevConn = existing.conn, prevConn !== client {
                prevConn.sessionToken = nil
                prevConn.nw.cancel()
            }
            existing.conn = client
            existing.disconnectedAt = nil
            existing.snapshot.connected = true
            existing.snapshot.hasGyro = hasGyro
            existing.snapshot.remoteIP = client.remoteIP
            existing.snapshot.lastPacketAt = Date()
            if !name.isEmpty { existing.snapshot.name = name }
            sessions[tok] = existing
            client.sessionToken = tok
            sendWelcome(client, entry: existing)
            // Resync neutral state on reconnect to guarantee no stuck buttons
            bridge.sendState(deviceId: existing.snapshot.deviceId, preferredSlot: existing.snapshot.preferredSlot, mode: existing.snapshot.mode, frame: PhonePadProtocol.WSInputFrame(), label: existing.snapshot.name)
            emitSnapshotsLocked(force: true)
            return
        }

        // 2. Reject brand-new unknown device if room is locked
        if config.roomLocked {
            sendJSON(to: client, obj: ["type": "error", "code": "room_locked", "message": "房主已锁定房间，暂不允许新设备加入"])
            return
        }

        // 3. Allocate lowest free deviceId & preferredSlot (0..7)
        let usedDevIds = Set(sessions.values.map(\.snapshot.deviceId))
        let usedSlots = Set(sessions.values.map(\.snapshot.preferredSlot))
        guard let devId = (UInt8(0)..<UInt8(8)).first(where: { !usedDevIds.contains($0) }),
              let slot = (0..<8).first(where: { !usedSlots.contains($0) }) else {
            sendJSON(to: client, obj: ["type": "error", "code": "room_full", "message": "房间已满（最多 8 部手机）"])
            return
        }

        let token = (requestedToken?.isEmpty == false) ? requestedToken! : PhonePadSecurity.generateSessionSecret()
        let snap = PhonePadDeviceSnapshot(
            id: token,
            deviceId: devId,
            preferredSlot: slot,
            gamePlayerSlot: nil,
            name: name.isEmpty ? "玩家 \(slot + 1)" : name,
            platform: platform,
            mode: mode,
            templateId: templateId,
            connected: true,
            hasGyro: hasGyro,
            remoteIP: client.remoteIP
        )
        let entry = SessionEntry(snapshot: snap, conn: client, disconnectedAt: nil)
        sessions[token] = entry
        client.sessionToken = token
        sendWelcome(client, entry: entry)
        bridge.sendState(deviceId: devId, preferredSlot: slot, mode: mode, frame: PhonePadProtocol.WSInputFrame(), label: snap.name)
        emitSnapshotsLocked(force: true)
    }

    private func sendWelcome(_ client: ClientConn, entry: SessionEntry) {
        let archive = layoutArchiveProvider?() ?? PhonePadLayoutArchive()
        let layoutsArr: [[String: Any]] = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(archive.customLayouts)) as? [[String: Any]]) ?? []
        sendJSON(to: client, obj: [
            "type": "welcome",
            "token": entry.snapshot.id,
            "deviceId": entry.snapshot.deviceId,
            "playerSlot": entry.snapshot.gamePlayerSlot ?? entry.snapshot.preferredSlot,
            "mode": entry.snapshot.mode.apiName,
            "templateId": entry.snapshot.templateId,
            "gameConnected": status.gameConnected,
            "gameName": config.activeGameName ?? "",
            "gameTitleID": config.activeGameTitleID ?? "",
            "customLayouts": layoutsArr
        ])
    }

    private func sendJSON(to client: ClientConn, obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let text = String(data: data, encoding: .utf8) else { return }
        client.nw.send(content: PhonePadWS.encodeText(text), completion: .idempotent)
    }

    // MARK: - Periodic Watchdog & UI Flush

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

    private func emitSnapshotsLocked(force: Bool) {
        guard force || snapshotDirty else { return }
        snapshotDirty = false
        lastSnapshotEmitAt = Date()
        let ordered = sessions.values.map(\.snapshot).sorted { $0.preferredSlot < $1.preferredSlot }
        onSnapshotsChanged?(ordered)
    }

    private func emitStatusLocked() {
        onStatusChanged?(status)
    }
}
