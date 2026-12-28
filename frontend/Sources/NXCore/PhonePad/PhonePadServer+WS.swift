import Foundation
import Network

extension PhonePadServer {
    // MARK: - WebSocket Frame Dispatch

    func processWSBuffer(_ client: ClientConn) {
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
            if let plat = obj["platform"] as? String, !plat.isEmpty { entry.snapshot.platform = plat }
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

        if let tok = requestedToken, !tok.isEmpty, var existing = sessions[tok] {
            if let prevConn = existing.conn, prevConn !== client {
                prevConn.sessionToken = nil
                prevConn.nw.cancel()
            }
            existing.conn = client
            existing.disconnectedAt = nil
            existing.snapshot.connected = true
            existing.snapshot.platform = platform
            existing.snapshot.hasGyro = hasGyro
            existing.snapshot.remoteIP = client.remoteIP
            existing.snapshot.lastPacketAt = Date()
            if !name.isEmpty { existing.snapshot.name = name }
            sessions[tok] = existing
            client.sessionToken = tok
            sendWelcome(client, entry: existing)
            bridge.sendState(deviceId: existing.snapshot.deviceId, preferredSlot: existing.snapshot.preferredSlot, mode: existing.snapshot.mode, frame: PhonePadProtocol.WSInputFrame(), label: existing.snapshot.name)
            emitSnapshotsLocked(force: true)
            return
        }

        if config.roomLocked {
            sendJSON(to: client, obj: ["type": "error", "code": "room_locked", "message": "房主已锁定房间，暂不允许新设备加入"])
            return
        }

        let usedDevIds = Set(sessions.values.map(\.snapshot.deviceId))
        let usedSlots = Set(sessions.values.map(\.snapshot.preferredSlot))
        guard let devId = (UInt8(0)..<UInt8(8)).first(where: { !usedDevIds.contains($0) }),
              let slot = (0..<8).first(where: { !usedSlots.contains($0) }) else {
            sendJSON(to: client, obj: ["type": "error", "code": "room_full", "message": "房间已满（最多 8 部设备）"])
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

    func sendJSON(to client: ClientConn, obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let text = String(data: data, encoding: .utf8) else { return }
        client.nw.send(content: PhonePadWS.encodeText(text), completion: .idempotent)
    }
}
