import SwiftUI
import CoreImage.CIFilterBuiltins
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Native Dark Glass iPhone/iPad wireless gamepad host sheet with TV Party big-QR mode.
public struct ShellPhonePadSheet: View {
    @Bindable var service: ShellPhonePadService
    let onDismiss: () -> Void
    @State private var showCertQR = false
    @State private var showFallbackQR = false
    @State private var tvPartyMode = false

    public init(service: ShellPhonePadService, onDismiss: @escaping () -> Void) {
        self.service = service
        self.onDismiss = onDismiss
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if tvPartyMode && service.running {
                        tvPartySection
                    } else {
                        controlSection
                        qrSection
                        devicesSection
                    }
                }
                .padding()
            }
            .background(Color(red: 0.05, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("无线手柄主机")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if service.running {
                        Button(tvPartyMode ? "普通视图" : "电视大屏扫码") {
                            tvPartyMode.toggle()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onDismiss)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { service.refreshInterfaces() }
    }

    private var controlSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(service.running ? "服务运行中" : "无线手柄主机未开启")
                        .font(.headline)
                    Text("手机、iPad 平板或电脑浏览器扫码即可加入当前主机，支持外接电视大屏多人派对。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(service.running ? "停止" : "开启") {
                    service.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(service.running ? .red : Color(red: 0.95, green: 0.89, blue: 0.76))
                .foregroundStyle(service.running ? .white : .black)
            }

            if !service.interfaces.isEmpty {
                Picker("局域网 IP", selection: $service.selectedIP) {
                    ForEach(service.interfaces) { iface in
                        Text("\(iface.name) · \(iface.ip)").tag(iface.ip)
                    }
                }
                .pickerStyle(.menu)
            }

            Toggle("开启 4 位 PIN 校验", isOn: $service.requirePIN)
                .onChange(of: service.requirePIN) { _, _ in service.syncRoom() }
            if service.requirePIN {
                HStack {
                    Text("PIN: \(service.roomPIN)")
                        .font(.system(.title3, design: .monospaced).bold())
                    Spacer()
                    Button("换一个") { service.regeneratePIN() }
                        .buttonStyle(.bordered)
                }
            }
            Toggle("锁定房间（禁止新设备）", isOn: $service.roomLocked)
                .onChange(of: service.roomLocked) { _, _ in service.syncRoom() }
            if let err = service.lastError {
                Text(err).font(.caption).foregroundStyle(.orange)
            }
        }
        .padding()
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    }

    private var qrSection: some View {
        VStack(spacing: 12) {
            if service.running {
                let target = showCertQR ? service.certURL : (showFallbackQR ? service.fallbackHTTPURL : service.connectURL)
                ShellPhonePadQRImage(payload: target, size: 200)
                Text(target)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    chip("主二维码", active: !showCertQR && !showFallbackQR) { showCertQR = false; showFallbackQR = false }
                    chip("HTTP 免证书", active: showFallbackQR) { showCertQR = false; showFallbackQR = true }
                    chip("iOS 证书", active: showCertQR) { showFallbackQR = false; showCertQR = true }
                }
            } else {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 56))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 20)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    }

    private var tvPartySection: some View {
        VStack(spacing: 20) {
            Text("客厅电视 / 大屏派对扫码")
                .font(.title2.bold())
            let target = showCertQR ? service.certURL : (showFallbackQR ? service.fallbackHTTPURL : service.connectURL)
            ShellPhonePadQRImage(payload: target, size: 300)
            if service.requirePIN {
                Text("PIN  \(service.roomPIN)")
                    .font(.system(size: 36, weight: .heavy, design: .monospaced))
                    .foregroundStyle(Color(red: 0.95, green: 0.89, blue: 0.76))
            }
            Text("已连接 \(service.devices.filter(\.connected).count) / 8")
                .font(.headline)
            HStack(spacing: 10) {
                chip("主二维码", active: !showCertQR && !showFallbackQR) { showCertQR = false; showFallbackQR = false }
                chip("HTTP 免证书", active: showFallbackQR) { showCertQR = false; showFallbackQR = true }
                chip("iOS 证书", active: showCertQR) { showFallbackQR = false; showCertQR = true }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("已连接手柄 (\(service.devices.filter(\.connected).count) / 8)")
                .font(.headline)
            if service.devices.isEmpty {
                Text("等待手机、平板或电脑浏览器扫码接入…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(service.devices) { dev in
                    HStack(spacing: 10) {
                        Text("P\((dev.gamePlayerSlot ?? dev.preferredSlot) + 1)")
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.blue, in: RoundedRectangle(cornerRadius: 6))
                        Image(systemName: dev.deviceSymbol)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dev.name).font(.subheadline.bold())
                            Text("\(dev.platform) · \(dev.rttMs) ms").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Menu(dev.mode.label) {
                            ForEach(ShellPhonePadMode.allCases) { m in
                                Button(m.label) { service.setMode(token: dev.id, mode: m) }
                            }
                        }
                        Button { service.testRumble(token: dev.id) } label: {
                            Image(systemName: "waveform")
                        }
                        Button(role: .destructive) { service.kick(token: dev.id) } label: {
                            Image(systemName: "xmark.circle")
                        }
                    }
                    .padding(10)
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    }

    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.bold())
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(active ? Color(red: 0.95, green: 0.89, blue: 0.76) : .white.opacity(0.1), in: Capsule())
            .foregroundStyle(active ? .black : .primary)
    }
}

public struct ShellPhonePadQRImage: View {
    let payload: String
    let size: CGFloat

    public init(payload: String, size: CGFloat = 200) {
        self.payload = payload
        self.size = size
    }

    public var body: some View {
        Group {
            if let img = makeQR() {
                img
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                Color.white
            }
        }
        .frame(width: size, height: size)
        .padding(12)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
    }

    private func makeQR() -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let context = CIContext()
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        #if canImport(UIKit)
        return Image(uiImage: UIImage(cgImage: cg))
        #elseif canImport(AppKit)
        return Image(nsImage: NSImage(cgImage: cg, size: NSSize(width: size, height: size)))
        #else
        return nil
        #endif
    }
}
