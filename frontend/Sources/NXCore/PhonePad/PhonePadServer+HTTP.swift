import Foundation
import Network

extension PhonePadServer {
    // MARK: - HTTP Routing

    func processHTTPBuffer(_ client: ClientConn) {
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
        case ("GET", "/desktop.js"):
            response = PhonePadHTTP.makeResponse(
                contentType: "application/javascript; charset=utf-8",
                body: Data(PhonePadWebJSDesktop.script.utf8)
            )
        case ("GET", "/manifest.webmanifest"):
            let manifest = ##"{"name":"NX2Apple 无线手柄","short_name":"NX2手柄","start_url":"/","display":"standalone","orientation":"any","background_color":"#0b0c10","theme_color":"#0b0c10"}"##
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
}
