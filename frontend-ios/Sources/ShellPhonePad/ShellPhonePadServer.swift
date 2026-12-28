import Foundation
import Network
import Observation

public struct ShellPhonePadDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public var deviceId: UInt8
    public var preferredSlot: Int
    public var gamePlayerSlot: Int?
    public var name: String
    public var platform: String
    public var mode: ShellPhonePadMode
    public var connected: Bool
    public var rttMs: Int
    public var hasGyro: Bool
    public var gyroActive: Bool
    public var remoteIP: String

    public var deviceSymbol: String {
        let p = platform.lowercased()
        if p.contains("ipad") || p.contains("tablet") { return "ipad.landscape" }
        if p.contains("mac") || p.contains("win") || p.contains("pc") || p.contains("desktop") { return "desktopcomputer" }
        return "iphone.gen3"
    }
}

/// Embedded LAN HTTP/WS + optional HTTPS/WSS wireless gamepad host for iPhone & iPad.
public final class ShellPhonePadServer: @unchecked Sendable {
    public struct Status: Sendable {
        public var running = false
        public var httpReady = false
        public var httpsReady = false
        public var gameConnected = false
        public var lastError: String?
    }

    private final class ClientConn: @unchecked Sendable {
        let id = UUID()
        let nw: NWConnection
        let remoteIP: String
        var buffer = Data()
        var isWS = false
        var token: String?
        init(nw: NWConnection, remoteIP: String) { self.nw = nw; self.remoteIP = remoteIP }
    }

    private struct Session {
        var dev: ShellPhonePadDevice
        weak var conn: ClientConn?
        var disconnectedAt: Date?
        var lastPacketAt: Date = Date()
    }

    public var onDevicesChanged: (@Sendable ([ShellPhonePadDevice]) -> Void)?
    public var onStatusChanged: (@Sendable (Status) -> Void)?

    private let queue = DispatchQueue(label: "org.nxnative.shell.phonepad.server", qos: .userInteractive)
    private let bridge = ShellPhonePadBridge()
    private var httpListener: NWListener?
    private var httpsListener: NWListener?
    private var certBundle: ShellPhonePadTLS.CertificateBundle?
    private var clients: [UUID: ClientConn] = [:]
    private var sessions: [String: Session] = [:]
    private var watchdog: DispatchSourceTimer?
    private var status = Status()
    private var requirePIN = true
    private var roomPIN = ShellPhonePadProtocol.generatePIN()
    private var roomLocked = false
    private var gameName = ""
    private var lastHelloAt: Date?

    public init() {
        bridge.onGameHello = { [weak self] _ in
            self?.queue.async {
                guard let self else { return }
                self.lastHelloAt = Date()
                if !self.status.gameConnected {
                    self.status.gameConnected = true
                    self.onStatusChanged?(self.status)
                }
            }
        }
        bridge.onSlotAssigned = { [weak self] devId, slot in
            self?.queue.async {
                guard let self else { return }
                for (tok, var s) in self.sessions where s.dev.deviceId == devId {
                    let mapped: Int? = slot < 8 ? Int(slot) : nil
                    if s.dev.gamePlayerSlot != mapped {
                        s.dev.gamePlayerSlot = mapped
                        self.sessions[tok] = s
                        if let c = s.conn {
                            self.sendJSON(c, ["type": "slot", "playerSlot": mapped ?? s.dev.preferredSlot, "mode": s.dev.mode.apiName])
                        }
                        self.emitDevices()
                    }
                }
            }
        }
        bridge.onRumble = { [weak self] devId, slot, low, high in
            self?.queue.async {
                guard let self else { return }
                let pkt = ShellPhonePadWS.encodeFrame(
                    opcode: .binary,
                    payload: ShellPhonePadProtocol.encodeWSRumble(playerSlot: slot, low: low, high: high)
                )
                for s in self.sessions.values where s.dev.deviceId == devId && s.dev.connected {
                    s.conn?.nw.send(content: pkt, completion: .idempotent)
                }
            }
        }
    }

    deinit { stop() }

    public func start(lanIPs: [String], requirePIN: Bool, pin: String, locked: Bool, gameName: String) {
        queue.async {
            self.stopLocked()
            self.requirePIN = requirePIN
            self.roomPIN = pin
            self.roomLocked = locked
            self.gameName = gameName
            self.status = Status(running: true)
            self.bridge.start()

            do {
                let tcp = NWParameters.tcp
                tcp.allowLocalEndpointReuse = true
                if let port = NWEndpoint.Port(rawValue: ShellPhonePadProtocol.defaultHTTPPort) {
                    let l = try NWListener(using: tcp, on: port)
                    self.configure(l, https: false)
                    l.start(queue: self.queue)
                    self.httpListener = l
                }
            } catch {
                self.status.lastError = error.localizedDescription
            }

            if let bundle = try? ShellPhonePadTLS.generateLocalBundle(lanIPs: lanIPs) {
                self.certBundle = bundle
                if let identity = ShellPhonePadTLS.makeIdentity(from: bundle),
                   let port = NWEndpoint.Port(rawValue: ShellPhonePadProtocol.defaultHTTPSPort) {
                    do {
                        let tlsParams = NWParameters(tls: ShellPhonePadTLS.makeTLSOptions(identity: identity), tcp: NWProtocolTCP.Options())
                        tlsParams.allowLocalEndpointReuse = true
                        let l = try NWListener(using: tlsParams, on: port)
                        self.configure(l, https: true)
                        l.start(queue: self.queue)
                        self.httpsListener = l
                    } catch {
                        // Graceful HTTP-only fallback on devices restricting TLS listeners
                    }
                }
            }

            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now() + .milliseconds(250), repeating: .milliseconds(250))
            timer.setEventHandler { [weak self] in self?.tickLocked() }
            timer.resume()
            self.watchdog = timer
            self.onStatusChanged?(self.status)
        }
    }

    public func stop() {
        queue.sync { self.stopLocked() }
    }

    private func stopLocked() {
        watchdog?.cancel(); watchdog = nil
        httpListener?.cancel(); httpListener = nil
        httpsListener?.cancel(); httpsListener = nil
        for c in clients.values { c.nw.cancel() }
        clients.removeAll()
        for s in sessions.values { bridge.sendDisconnect(deviceId: s.dev.deviceId) }
        sessions.removeAll()
        bridge.stop()
        status = Status()
        onStatusChanged?(status)
        emitDevices()
    }

    public func updateRoom(requirePIN: Bool, pin: String, locked: Bool, gameName: String) {
        queue.async {
            self.requirePIN = requirePIN
            self.roomPIN = pin
            self.roomLocked = locked
            self.gameName = gameName
        }
    }

    public func setMode(token: String, mode: ShellPhonePadMode) {
        queue.async {
            guard var s = self.sessions[token] else { return }
            s.dev.mode = mode
            self.sessions[token] = s
            self.bridge.sendReorder(deviceId: s.dev.deviceId, preferredSlot: s.dev.preferredSlot, mode: mode, label: s.dev.name)
            if let c = s.conn {
                self.sendJSON(c, ["type": "slot", "playerSlot": s.dev.gamePlayerSlot ?? s.dev.preferredSlot, "mode": mode.apiName])
            }
            self.emitDevices()
        }
    }

    public func kick(token: String) {
        queue.async {
            guard let s = self.sessions.removeValue(forKey: token) else { return }
            self.bridge.sendDisconnect(deviceId: s.dev.deviceId)
            if let c = s.conn {
                self.sendJSON(c, ["type": "kicked", "message": "Host disconnected this controller"])
                c.nw.cancel()
                self.clients.removeValue(forKey: c.id)
            }
            self.emitDevices()
        }
    }

    public func testRumble(token: String) {
        queue.async {
            guard let s = self.sessions[token], let c = s.conn else { return }
            let slot = UInt8(s.dev.gamePlayerSlot ?? s.dev.preferredSlot)
            let frame = ShellPhonePadWS.encodeFrame(
                opcode: .binary,
                payload: ShellPhonePadProtocol.encodeWSRumble(playerSlot: slot, low: 0.85, high: 0.65, durationMs: 180)
            )
            c.nw.send(content: frame, completion: .idempotent)
        }
    }

    private func configure(_ listener: NWListener, https: Bool) {
        listener.stateUpdateHandler = { [weak self] st in
            guard let self else { return }
            switch st {
            case .ready:
                if https { self.status.httpsReady = true } else { self.status.httpReady = true }
                self.onStatusChanged?(self.status)
            case .failed(let err):
                if https { self.status.httpsReady = false } else { self.status.httpReady = false; self.status.lastError = err.localizedDescription }
                self.onStatusChanged?(self.status)
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] nw in self?.accept(nw) }
    }

    private func accept(_ nw: NWConnection) {
        let remoteIP: String
        if case .hostPort(let host, _) = nw.endpoint {
            remoteIP = "\(host)".components(separatedBy: "%").first ?? "\(host)"
        } else { remoteIP = "" }
        let client = ClientConn(nw: nw, remoteIP: remoteIP)
        clients[client.id] = client
        nw.stateUpdateHandler = { [weak self] st in
            if case .failed = st { self?.disconnect(client) }
            else if case .cancelled = st { self?.disconnect(client) }
        }
        nw.start(queue: queue)
        receive(client)
    }

    private func receive(_ client: ClientConn) {
        client.nw.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, err in
            guard let self else { return }
            if let data, !data.isEmpty {
                client.buffer.append(data)
                if client.isWS { self.handleWS(client) } else { self.handleHTTP(client) }
            }
            if done || err != nil { self.disconnect(client); return }
            if self.clients[client.id] != nil { self.receive(client) }
        }
    }

    private func disconnect(_ client: ClientConn) {
        guard clients.removeValue(forKey: client.id) != nil else { return }
        if let tok = client.token, var s = sessions[tok], s.conn === client {
            s.conn = nil
            s.dev.connected = false
            s.disconnectedAt = Date()
            sessions[tok] = s
            bridge.sendState(deviceId: s.dev.deviceId, preferredSlot: s.dev.preferredSlot, mode: s.dev.mode, frame: .init(), label: s.dev.name)
            emitDevices()
        }
    }

    private func handleHTTP(_ client: ClientConn) {
        guard let req = ShellPhonePadWS.parseHTTP(from: client.buffer) else { return }
        client.buffer.removeFirst(req.totalBytes)

        if req.path == "/ws", let key = req.headers["sec-websocket-key"] {
            client.isWS = true
            client.nw.send(content: ShellPhonePadWS.wsHandshake(clientKey: key), completion: .contentProcessed { _ in })
            if !client.buffer.isEmpty { handleWS(client) }
            return
        }

        let resp: Data
        switch (req.method, req.path) {
        case ("GET", "/"), ("GET", "/index.html"):
            resp = ShellPhonePadWS.httpResponse(contentType: "text/html; charset=utf-8", body: Data(ShellPhonePadWebAssets.html.utf8))
        case ("GET", "/app.css"):
            resp = ShellPhonePadWS.httpResponse(contentType: "text/css; charset=utf-8", body: Data(ShellPhonePadWebAssets.css.utf8))
        case ("GET", "/desktop.js"):
            resp = ShellPhonePadWS.httpResponse(contentType: "application/javascript; charset=utf-8", body: Data(ShellPhonePadWebAssets.desktopJS.utf8))
        case ("GET", "/editor.js"):
            resp = ShellPhonePadWS.httpResponse(contentType: "application/javascript; charset=utf-8", body: Data(ShellPhonePadWebAssets.editorJS.utf8))
        case ("GET", "/app.js"):
            resp = ShellPhonePadWS.httpResponse(contentType: "application/javascript; charset=utf-8", body: Data(ShellPhonePadWebAssets.appJS.utf8))
        case ("GET", "/manifest.webmanifest"):
            resp = ShellPhonePadWS.httpResponse(contentType: "application/manifest+json; charset=utf-8", body: Data(ShellPhonePadWebAssets.manifest.utf8))
        case ("GET", "/ca.mobileconfig"):
            if let der = certBundle?.caDER {
                resp = ShellPhonePadWS.httpResponse(
                    contentType: "application/x-apple-aspen-config",
                    extraHeaders: ["Content-Disposition": "attachment; filename=\"NX2Apple-Local-CA.mobileconfig\""],
                    body: ShellPhonePadTLS.buildMobileConfig(caDER: der)
                )
            } else {
                resp = ShellPhonePadWS.httpResponse(status: 404, reason: "Not Found", body: Data("No CA".utf8))
            }
        case ("GET", "/api/info"):
            let info: [String: Any] = [
                "requirePIN": requirePIN,
                "roomLocked": roomLocked,
                "gameConnected": status.gameConnected,
                "gameName": gameName,
                "defaultTemplateId": "pro_classic",
                "defaultMode": "pro",
                "httpsAvailable": status.httpsReady,
                "httpsPort": ShellPhonePadProtocol.defaultHTTPSPort,
                "httpPort": ShellPhonePadProtocol.defaultHTTPPort,
                "customLayoutsRaw": "[]"
            ]
            let body = (try? JSONSerialization.data(withJSONObject: info)) ?? Data("{}".utf8)
            resp = ShellPhonePadWS.httpResponse(contentType: "application/json; charset=utf-8", body: body)
        default:
            resp = ShellPhonePadWS.httpResponse(status: 404, reason: "Not Found", body: Data("Not Found".utf8))
        }
        client.nw.send(content: resp, completion: .contentProcessed { [weak self] _ in
            client.nw.cancel()
            self?.clients.removeValue(forKey: client.id)
        })
    }

    private func handleWS(_ client: ClientConn) {
        for frame in ShellPhonePadWS.decodeFrames(from: &client.buffer) {
            switch frame.opcode {
            case .binary:
                guard let tok = client.token, var s = sessions[tok], s.conn === client,
                      let input = ShellPhonePadProtocol.decodeWSInput(frame.payload) else { continue }
                s.lastPacketAt = Date()
                if input.flags.contains(.hasIMU) { s.dev.gyroActive = true }
                sessions[tok] = s
                bridge.sendState(deviceId: s.dev.deviceId, preferredSlot: s.dev.preferredSlot, mode: s.dev.mode, frame: input, label: s.dev.name)
            case .text:
                handleText(client, payload: frame.payload)
            case .ping:
                client.nw.send(content: ShellPhonePadWS.encodeFrame(opcode: .pong, payload: frame.payload), completion: .idempotent)
            case .close:
                client.nw.send(content: ShellPhonePadWS.encodeFrame(opcode: .close, payload: Data()), completion: .contentProcessed { _ in client.nw.cancel() })
                disconnect(client); return
            default: break
            }
        }
    }

    private func handleText(_ client: ClientConn, payload: Data) {
        guard let obj = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any],
              let type = obj["type"] as? String else { return }
        switch type {
        case "join":
            let pin = (obj["pin"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if requirePIN && pin != roomPIN {
                sendJSON(client, ["type": "error", "message": "PIN incorrect"])
                return
            }
            let reqTok = (obj["token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = String(((obj["name"] as? String) ?? "Controller").prefix(20))
            let platform = (obj["platform"] as? String) ?? "Web"
            let mode = ShellPhonePadMode.fromAPI((obj["mode"] as? String) ?? "pro")
            let hasGyro = (obj["hasGyro"] as? Bool) ?? false

            if let tok = reqTok, !tok.isEmpty, var existing = sessions[tok] {
                existing.conn?.token = nil
                existing.conn?.nw.cancel()
                existing.conn = client
                existing.disconnectedAt = nil
                existing.dev.connected = true
                existing.dev.platform = platform
                existing.dev.hasGyro = hasGyro
                sessions[tok] = existing
                client.token = tok
                sendJSON(client, ["type": "welcome", "token": tok, "deviceId": existing.dev.deviceId, "playerSlot": existing.dev.gamePlayerSlot ?? existing.dev.preferredSlot, "mode": existing.dev.mode.apiName])
                emitDevices()
                return
            }
            if roomLocked {
                sendJSON(client, ["type": "error", "message": "Room is locked"])
                return
            }
            let usedDev = Set(sessions.values.map(\.dev.deviceId))
            let usedSlot = Set(sessions.values.map(\.dev.preferredSlot))
            guard let devId = (UInt8(0)..<UInt8(8)).first(where: { !usedDev.contains($0) }),
                  let slot = (0..<8).first(where: { !usedSlot.contains($0) }) else {
                sendJSON(client, ["type": "error", "message": "Room is full (8 max)"])
                return
            }
            let tok = (reqTok?.isEmpty == false) ? reqTok! : ShellPhonePadProtocol.generateToken()
            let dev = ShellPhonePadDevice(id: tok, deviceId: devId, preferredSlot: slot, gamePlayerSlot: nil, name: name.isEmpty ? "P\(slot + 1)" : name, platform: platform, mode: mode, connected: true, rttMs: 0, hasGyro: hasGyro, gyroActive: false, remoteIP: client.remoteIP)
            sessions[tok] = Session(dev: dev, conn: client, disconnectedAt: nil)
            client.token = tok
            sendJSON(client, ["type": "welcome", "token": tok, "deviceId": devId, "playerSlot": slot, "mode": mode.apiName])
            bridge.sendState(deviceId: devId, preferredSlot: slot, mode: mode, frame: .init(), label: dev.name)
            emitDevices()
        case "ping":
            if let rtt = obj["rtt"] as? Int, let tok = client.token, var s = sessions[tok] {
                s.dev.rttMs = max(0, min(999, rtt))
                sessions[tok] = s
                emitDevices()
            }
            sendJSON(client, ["type": "pong", "t": obj["t"] ?? 0])
        case "meta":
            guard let tok = client.token, var s = sessions[tok] else { return }
            if let m = obj["mode"] as? String {
                let next = ShellPhonePadMode.fromAPI(m)
                if next != s.dev.mode {
                    s.dev.mode = next
                    bridge.sendReorder(deviceId: s.dev.deviceId, preferredSlot: s.dev.preferredSlot, mode: next, label: s.dev.name)
                }
            }
            if let plat = obj["platform"] as? String, !plat.isEmpty { s.dev.platform = plat }
            if let nm = obj["name"] as? String, !nm.isEmpty { s.dev.name = String(nm.prefix(20)) }
            if let g = obj["hasGyro"] as? Bool { s.dev.hasGyro = g }
            if let ga = obj["gyroActive"] as? Bool { s.dev.gyroActive = ga }
            sessions[tok] = s
            emitDevices()
        default: break
        }
    }

    private func sendJSON(_ client: ClientConn, _ obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj) else { return }
        client.nw.send(content: ShellPhonePadWS.encodeFrame(opcode: .text, payload: data), completion: .idempotent)
    }

    private func tickLocked() {
        let now = Date()
        var dirty = false
        for (tok, s) in sessions {
            if !s.dev.connected, let since = s.disconnectedAt, now.timeIntervalSince(since) > 30.0 {
                bridge.sendDisconnect(deviceId: s.dev.deviceId)
                sessions.removeValue(forKey: tok)
                dirty = true
            }
        }
        if status.gameConnected, let hello = lastHelloAt, now.timeIntervalSince(hello) > 6.5 {
            status.gameConnected = false
            onStatusChanged?(status)
        }
        if dirty { emitDevices() }
    }

    private func emitDevices() {
        let list = sessions.values.map(\.dev).sorted { $0.preferredSlot < $1.preferredSlot }
        onDevicesChanged?(list)
    }
}

@MainActor @Observable
public final class ShellPhonePadService {
    public private(set) var running = false
    public private(set) var httpReady = false
    public private(set) var httpsReady = false
    public private(set) var gameConnected = false
    public private(set) var lastError: String?
    public private(set) var devices: [ShellPhonePadDevice] = []
    public private(set) var interfaces: [ShellPhonePadTLS.LANInterface] = []

    public var selectedIP = ""
    public var requirePIN = true
    public var roomPIN = ShellPhonePadProtocol.generatePIN()
    public var roomLocked = false
    public var activeGameName = ""

    private let server = ShellPhonePadServer()

    public init() {
        refreshInterfaces()
        server.onStatusChanged = { [weak self] st in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.running = st.running
                self.httpReady = st.httpReady
                self.httpsReady = st.httpsReady
                self.gameConnected = st.gameConnected
                self.lastError = st.lastError
            }
        }
        server.onDevicesChanged = { [weak self] list in
            Task { @MainActor [weak self] in self?.devices = list }
        }
    }

    public func refreshInterfaces() {
        interfaces = ShellPhonePadTLS.activeLANInterfaces()
        if selectedIP.isEmpty || !interfaces.contains(where: { $0.ip == selectedIP }) {
            selectedIP = interfaces.first?.ip ?? "127.0.0.1"
        }
    }

    public var connectURL: String {
        let host = selectedIP.isEmpty ? "127.0.0.1" : selectedIP
        let scheme = httpsReady ? "https" : "http"
        let port = httpsReady ? ShellPhonePadProtocol.defaultHTTPSPort : ShellPhonePadProtocol.defaultHTTPPort
        let q = requirePIN ? "?pin=\(roomPIN)" : ""
        return "\(scheme)://\(host):\(port)/\(q)"
    }

    public var fallbackHTTPURL: String {
        let host = selectedIP.isEmpty ? "127.0.0.1" : selectedIP
        let q = requirePIN ? "?pin=\(roomPIN)" : ""
        return "http://\(host):\(ShellPhonePadProtocol.defaultHTTPPort)/\(q)"
    }

    public var certURL: String {
        let host = selectedIP.isEmpty ? "127.0.0.1" : selectedIP
        return "http://\(host):\(ShellPhonePadProtocol.defaultHTTPPort)/ca.mobileconfig"
    }

    public func toggle() {
        if running { server.stop() } else { start() }
    }

    public func start() {
        refreshInterfaces()
        server.start(
            lanIPs: interfaces.map(\.ip),
            requirePIN: requirePIN,
            pin: roomPIN,
            locked: roomLocked,
            gameName: activeGameName
        )
    }

    public func stop() { server.stop() }

    public func regeneratePIN() {
        roomPIN = ShellPhonePadProtocol.generatePIN()
        server.updateRoom(requirePIN: requirePIN, pin: roomPIN, locked: roomLocked, gameName: activeGameName)
    }

    public func syncRoom() {
        server.updateRoom(requirePIN: requirePIN, pin: roomPIN, locked: roomLocked, gameName: activeGameName)
    }

    public func setMode(token: String, mode: ShellPhonePadMode) { server.setMode(token: token, mode: mode) }
    public func kick(token: String) { server.kick(token: token) }
    public func testRumble(token: String) { server.testRumble(token: token) }
}
