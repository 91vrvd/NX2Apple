import SwiftUI
import AppKit
import NXCore
import NXModel

/// Main Dark Glass management page for the NX2Apple Wireless Phone Controller module.
package struct PhonePadView: View {
    @ObservedObject var store: PhonePadStore
    let games: [(titleID: String, name: String)]
    @State private var showCertQR = false
    @State private var showFallbackQR = false
    @State private var partyMode = false
    @State private var copiedHint = false
    @State private var selectedTesterToken: String?

    package init(store: PhonePadStore, games: [(titleID: String, name: String)] = []) {
        self.store = store
        self.games = games
    }

    package var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                connectionCard
                playersCard
                PhonePadTesterCard(store: store, selectedToken: $selectedTesterToken)
                PhonePadLayoutsCard(store: store, games: games)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(maxWidth: 980, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LauncherPalette.background)
        .onAppear { store.refreshInterfaces() }
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("局域网无线手柄中心")
                    .font(DS.Font.largeTitle)
                    .foregroundStyle(DS.Color.textPrimary)
                Text("手机、平板或电脑浏览器扫码/打开即变原生 Switch Pro / Joy-Con（支持六轴体感、键鼠/实体手柄转发与 8 人混接）。")
                    .font(DS.Font.body)
                    .foregroundStyle(DS.Color.textSecondary)
            }
            Spacer()
            if store.running {
                Button {
                    partyMode.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: partyMode ? "rectangle.grid.1x2" : "tv.fill")
                        Text(partyMode ? "退出大屏" : "客厅大屏扫码")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.08))
                    .foregroundStyle(DS.Color.textPrimary)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Button {
                store.toggleService()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.running ? "stop.fill" : "antenna.radiowaves.left.and.right")
                    Text(store.running ? "停止手柄服务" : "开启无线手柄服务")
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(store.running ? LauncherPalette.danger.opacity(0.22) : LauncherPalette.cream)
                .foregroundStyle(store.running ? LauncherPalette.danger : LauncherPalette.onCream)
                .clipShape(Capsule())
                .overlay(DSPill().strokeBorder(store.running ? LauncherPalette.danger.opacity(0.5) : .clear, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var connectionCard: some View {
        CardGroup("扫码连接与网络配置", trailing: statusSummaryText) {
            if partyMode && store.running {
                VStack(spacing: 16) {
                    let qrTarget = showCertQR ? store.iosCertProfileURL : (showFallbackQR ? store.fallbackHTTPURL : store.connectURL)
                    PhonePadQRView(payload: qrTarget, size: 280)
                    if store.requirePIN {
                        Text("房间 PIN：\(store.roomPIN)")
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .foregroundStyle(DS.Color.textPrimary)
                    }
                    Text(store.connectURL)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(DS.Color.textSecondary)
                    HStack(spacing: 8) {
                        qrSwitchChip("主二维码 (HTTPS)", active: !showCertQR && !showFallbackQR) { showCertQR = false; showFallbackQR = false }
                        qrSwitchChip("HTTP 免证书", active: showFallbackQR) { showCertQR = false; showFallbackQR = true }
                        qrSwitchChip("iOS 证书", active: showCertQR) { showFallbackQR = false; showCertQR = true }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
            HStack(alignment: .top, spacing: 24) {
                // Left: QR code column
                VStack(spacing: 10) {
                    if store.running {
                        let qrTarget = showCertQR ? store.iosCertProfileURL : (showFallbackQR ? store.fallbackHTTPURL : store.connectURL)
                        PhonePadQRView(payload: qrTarget, size: 176)
                        Text(showCertQR ? "iPhone 扫码安装本地证书（开启完整体感）" : (showFallbackQR ? "免证书 HTTP 快速连接（普通按键/摇杆）" : (store.transportMode == .httpsLocalCA ? "扫码进入手柄（HTTPS 完整六轴体感）" : "扫码直接进入手机手柄")))
                            .font(.caption)
                            .foregroundStyle(DS.Color.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(width: 200)

                        HStack(spacing: 6) {
                            qrSwitchChip("主二维码", active: !showCertQR && !showFallbackQR) {
                                showCertQR = false; showFallbackQR = false
                            }
                            qrSwitchChip("HTTP 兜底", active: showFallbackQR) {
                                showCertQR = false; showFallbackQR = true
                            }
                            qrSwitchChip("iOS 证书", active: showCertQR) {
                                showFallbackQR = false; showCertQR = true
                            }
                        }
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 46))
                                .foregroundStyle(DS.Color.textTertiary)
                            Text("点击右上角开启服务后\n立即生成局域网连接二维码")
                                .font(.caption)
                                .foregroundStyle(DS.Color.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(width: 200, height: 200)
                        .background(Color.white.opacity(0.03))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(LauncherPalette.cardBorder, lineWidth: 1))
                    }
                }

                // Right: Network & security settings
                VStack(alignment: .leading, spacing: 12) {
                    // Live status pills
                    HStack(spacing: 10) {
                        statusPill("HTTP/WS", ok: store.httpReady)
                        statusPill("HTTPS/WSS 体感", ok: store.httpsReady)
                        statusPill(store.gameConnected ? "游戏已接入 (PID \(store.gamePID ?? 0))" : "等待游戏启动", ok: store.gameConnected)
                    }

                    if let err = store.lastError ?? store.tlsError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(LauncherPalette.building)
                    }

                    // LAN interface picker
                    HStack {
                        Text("局域网网卡 / 热点 IP").foregroundStyle(DS.Color.textSecondary)
                        Spacer()
                        Picker("", selection: $store.selectedInterfaceIP) {
                            ForEach(store.interfaces) { iface in
                                Text("\(iface.label) · \(iface.ip)").tag(iface.ip)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 260)
                        Button {
                            store.refreshInterfaces()
                            if store.running { store.startService() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.borderless)
                        .help("刷新本机局域网 IP")
                    }

                    // Transport mode picker
                    HStack {
                        Text("二维码连接方式").foregroundStyle(DS.Color.textSecondary)
                        Spacer()
                        Picker("", selection: $store.transportMode) {
                            Text("HTTPS 本地安全直连（支持 iOS 六轴体感）").tag(PhonePadTransportMode.httpsLocalCA)
                            Text("HTTP 免证书秒连（按键/摇杆零弹窗）").tag(PhonePadTransportMode.httpLAN)
                            Text("自定义个人域名证书（仍走局域网直连）").tag(PhonePadTransportMode.customDomain)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 290)
                    }

                    if store.transportMode == .customDomain {
                        HStack(spacing: 8) {
                            TextField("局域网域名（如 pad.yourdomain.com）", text: $store.customDomainHost)
                                .textFieldStyle(.roundedBorder)
                            TextField("证书 .pem 路径（可选）", text: $store.customCertPath)
                                .textFieldStyle(.roundedBorder)
                            TextField("私钥 .key 路径（可选）", text: $store.customKeyPath)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    Divider().opacity(0.25)

                    // Security controls: PIN + Room Lock
                    HStack(spacing: 14) {
                        Toggle("开启 4 位房间 PIN 校验", isOn: $store.requirePIN)
                            .toggleStyle(.switch)
                        if store.requirePIN {
                            Text("PIN: \(store.roomPIN)")
                                .font(.system(.body, design: .monospaced).bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(LauncherPalette.cream.opacity(0.14))
                                .foregroundStyle(DS.Color.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Button("换一个") { store.regeneratePIN() }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                        Spacer()
                        Toggle("锁定房间（禁止陌生设备）", isOn: $store.roomLocked)
                            .toggleStyle(.switch)
                    }

                    if store.running {
                        HStack(spacing: 8) {
                            Text(store.connectURL)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(DS.Color.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button("本机浏览器打开") {
                                if let url = URL(string: store.fallbackHTTPURL) {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            Button(copiedHint ? "已复制 ✓" : "复制链接") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(store.connectURL, forType: .string)
                                copiedHint = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copiedHint = false }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    Toggle("启动 NX2Apple 时自动开启无线手柄服务", isOn: $store.autoStartOnLaunch)
                        .toggleStyle(.switch)
                        .font(.caption)

                    Text("全端适配说明：手机扫码即用（iPhone 开启六轴体感需安装一次「iOS 证书」并启用完全信任）；iPad 平板自动启用贴边防拉伸布局；电脑浏览器支持 WASD/JKUI 键盘与 USB/蓝牙手柄转发。")
                        .font(.caption)
                        .foregroundStyle(DS.Color.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            }
        }
    }

    private var playersCard: some View {
        CardGroup("已连接的手机手柄 (\(store.connectedCount) / 8)", trailing: "支持与实体蓝牙手柄同时混用") {
            if store.devices.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(DS.Color.textTertiary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("暂无已连接的手机")
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Color.textPrimary)
                        Text("开启服务后让朋友用微信/相机扫上方二维码，自动分配玩家编号（P1–P8）并接入游戏。")
                            .font(.caption)
                            .foregroundStyle(DS.Color.textSecondary)
                    }
                    Spacer()
                }
                .padding(16)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.devices.enumerated()), id: \.element.id) { idx, dev in
                        if idx > 0 { CardDivider() }
                        playerRow(dev)
                    }
                }
            }
        }
    }

    private func playerRow(_ dev: PhonePadDeviceSnapshot) -> some View {
        HStack(spacing: 12) {
            // Player badge P1..P8
            let displaySlot = dev.gamePlayerSlot ?? dev.preferredSlot
            Text("P\(displaySlot + 1)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 34, height: 28)
                .background(playerColor(displaySlot))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: dev.deviceSymbol)
                        .font(.caption)
                        .foregroundStyle(DS.Color.symbolDefault)
                    Text(dev.name).fontWeight(.semibold)
                    Text("\(dev.deviceCategoryLabel) · \(dev.platform)")
                        .font(.caption2)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                    if !dev.connected {
                        Text("断线保护中（30s 内原位重连）")
                            .font(.caption2)
                            .foregroundStyle(LauncherPalette.building)
                    }
                }
                HStack(spacing: 10) {
                    Text("延迟 \(dev.rttMs) ms")
                        .monospacedDigit()
                        .foregroundStyle(dev.rttMs < 25 ? LauncherPalette.ready : (dev.rttMs < 60 ? LauncherPalette.building : LauncherPalette.danger))
                    if let bat = dev.batteryPercent {
                        Text("电量 \(bat)%")
                    }
                    Text(dev.gyroActive ? "六轴体感 ✓" : (dev.hasGyro ? "体感待开启" : "无体感"))
                        .foregroundStyle(dev.gyroActive ? LauncherPalette.ready : DS.Color.textTertiary)
                    if !dev.remoteIP.isEmpty {
                        Text(dev.remoteIP)
                    }
                }
                .font(.caption)
                .foregroundStyle(DS.Color.textSecondary)
            }

            Spacer()

            // Reorder player slot P1..P8
            Picker("顺位", selection: Binding(
                get: { dev.preferredSlot },
                set: { store.setPlayerSlot(for: dev.id, slot: $0) }
            )) {
                ForEach(0..<8, id: \.self) { s in
                    Text("P\(s + 1)").tag(s)
                }
            }
            .labelsHidden()
            .frame(width: 68)

            // Switch built-in button template live on this connected phone
            Picker("按键模板", selection: Binding(
                get: { dev.templateId },
                set: { store.setPlayerTemplate(for: dev.id, templateId: $0) }
            )) {
                ForEach(PhonePadTemplateID.allCases) { tpl in
                    Text(tpl.nameZH).tag(tpl.rawValue)
                }
            }
            .labelsHidden()
            .frame(width: 148)
            .disabled(!dev.connected)

            // Switch controller type Pro / Left JC / Right JC / Dual JC
            Picker("手柄类型", selection: Binding(
                get: { dev.mode },
                set: { store.setMode(for: dev.id, mode: $0) }
            )) {
                ForEach(PhonePadMode.allCases) { m in
                    Text(m.displayNameZH).tag(m)
                }
            }
            .labelsHidden()
            .frame(width: 108)

            Button("测震动") {
                store.sendTestRumble(token: dev.id)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!dev.connected)

            Button("移除") {
                store.kickDevice(token: dev.id)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(LauncherPalette.danger)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture { selectedTesterToken = dev.id }
    }

    private var statusSummaryText: String {
        if !store.running { return "未启动" }
        return store.gameConnected ? "服务运行中 · 游戏已连接" : "服务运行中 · 等待游戏打开"
    }

    private func statusPill(_ title: String, ok: Bool) -> some View {
        HStack(spacing: 6) {
            Circle().fill(ok ? LauncherPalette.ready : DS.Color.textTertiary).frame(width: 7, height: 7)
            Text(title).font(.caption).foregroundStyle(ok ? DS.Color.textPrimary : DS.Color.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.06))
        .clipShape(Capsule())
    }

    private func qrSwitchChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(active ? LauncherPalette.cream : Color.white.opacity(0.08))
            .foregroundStyle(active ? LauncherPalette.onCream : DS.Color.textSecondary)
            .clipShape(Capsule())
    }

    private func playerColor(_ slot: Int) -> Color {
        switch slot {
        case 0: return LauncherPalette.danger
        case 1: return DS.Color.statusInfo
        case 2: return LauncherPalette.building
        case 3: return LauncherPalette.ready
        default: return DS.Color.statusInfo
        }
    }
}
