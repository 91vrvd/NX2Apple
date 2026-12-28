import Foundation
import Darwin

/// Loopback UDP bridge inside the iPhone/iPad shared shell connecting to `pad_phone_apple.c`.
public final class ShellPhonePadBridge: @unchecked Sendable {
    public var onGameHello: (@Sendable (UInt32) -> Void)?
    public var onSlotAssigned: (@Sendable (UInt8, UInt8) -> Void)?
    public var onRumble: (@Sendable (UInt8, UInt8, Float, Float) -> Void)?

    private let gamePort: UInt16
    private let replyPort: UInt16
    private let queue = DispatchQueue(label: "org.nxnative.shell.phonepad.bridge", qos: .userInteractive)
    private var sock: Int32 = -1
    private var readSource: DispatchSourceRead?
    private var pingTimer: DispatchSourceTimer?
    private var running = false

    public init(
        gamePort: UInt16 = ShellPhonePadProtocol.defaultGameUDPPort,
        replyPort: UInt16 = ShellPhonePadProtocol.defaultReplyUDPPort
    ) {
        self.gamePort = gamePort
        self.replyPort = replyPort
    }

    deinit { stop() }

    public func start() {
        queue.sync {
            guard !running else { return }
            let fd = Darwin.socket(AF_INET, SOCK_DGRAM, 0)
            guard fd >= 0 else { return }
            var one: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, socklen_t(MemoryLayout<Int32>.size))
            _ = fcntl(fd, F_SETFL, O_NONBLOCK)

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = replyPort.bigEndian
            addr.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)

            let bound = withUnsafePointer(to: &addr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    Darwin.bind(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            guard bound == 0 else {
                Darwin.close(fd)
                return
            }

            sock = fd
            running = true

            let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
            src.setEventHandler { [weak self] in self?.drainReplies() }
            src.resume()
            readSource = src

            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now(), repeating: .seconds(2), leeway: .milliseconds(250))
            timer.setEventHandler { [weak self] in self?.sendPingLocked() }
            timer.resume()
            pingTimer = timer
        }
    }

    public func stop() {
        queue.sync {
            guard running else { return }
            running = false
            pingTimer?.cancel(); pingTimer = nil
            readSource?.cancel(); readSource = nil
            if sock >= 0 { Darwin.close(sock); sock = -1 }
        }
    }

    public func sendState(
        deviceId: UInt8,
        preferredSlot: Int,
        mode: ShellPhonePadMode,
        frame: ShellPhonePadProtocol.WSInputFrame,
        label: String
    ) {
        let pref: UInt8 = (0..<8).contains(preferredSlot) ? UInt8(preferredSlot) : 0xFF
        let pkt = ShellPhonePadProtocol.encodeUDPPacket(
            op: .state, deviceId: deviceId, preferredSlot: pref, mode: mode,
            frame: frame, replyPort: replyPort, label: label
        )
        sendRaw(pkt)
    }

    public func sendReorder(deviceId: UInt8, preferredSlot: Int, mode: ShellPhonePadMode, label: String) {
        let pref: UInt8 = (0..<8).contains(preferredSlot) ? UInt8(preferredSlot) : 0xFF
        let pkt = ShellPhonePadProtocol.encodeUDPPacket(
            op: .reorder, deviceId: deviceId, preferredSlot: pref, mode: mode,
            replyPort: replyPort, label: label
        )
        sendRaw(pkt)
    }

    public func sendDisconnect(deviceId: UInt8) {
        let pkt = ShellPhonePadProtocol.encodeUDPPacket(
            op: .disconnect, deviceId: deviceId, preferredSlot: 0xFF, mode: .pro, replyPort: replyPort
        )
        sendRaw(pkt)
    }

    private func sendPingLocked() {
        guard running, sock >= 0 else { return }
        let pkt = ShellPhonePadProtocol.encodeUDPPacket(
            op: .ping, deviceId: 0xFF, preferredSlot: 0xFF, mode: .pro, replyPort: replyPort
        )
        sendRawLocked(pkt)
    }

    private func sendRaw(_ data: Data) {
        queue.async { [weak self] in self?.sendRawLocked(data) }
    }

    private func sendRawLocked(_ data: Data) {
        guard running, sock >= 0 else { return }
        var dst = sockaddr_in()
        dst.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        dst.sin_family = sa_family_t(AF_INET)
        dst.sin_port = gamePort.bigEndian
        dst.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)
        data.withUnsafeBytes { buf in
            guard let base = buf.baseAddress else { return }
            withUnsafePointer(to: &dst) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    _ = Darwin.sendto(sock, base, data.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }

    private func drainReplies() {
        guard sock >= 0 else { return }
        var buf = [UInt8](repeating: 0, count: 64)
        while true {
            let n = Darwin.recv(sock, &buf, buf.count, 0)
            if n <= 0 { break }
            guard let reply = ShellPhonePadProtocol.decodeUDPReply(Data(buf[0..<n])) else { continue }
            switch reply.type {
            case .hello: onGameHello?(reply.pid)
            case .slot: onSlotAssigned?(reply.deviceId, reply.playerSlot)
            case .rumble: onRumble?(reply.deviceId, reply.playerSlot, reply.ampLow, reply.ampHigh)
            }
        }
    }
}
