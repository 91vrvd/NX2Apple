import SwiftUI
import NXCore
import NXModel

/// Compact entry row in Settings > Controls grouping wireless phone/tablet/desktop gamepads with physical controllers.
package struct PhonePadSettingsCard: View {
    @ObservedObject var store: PhonePadStore
    let onOpen: () -> Void

    package init(store: PhonePadStore, onOpen: @escaping () -> Void) {
        self.store = store
        self.onOpen = onOpen
    }

    private var statusDetail: String {
        if store.running {
            return store.connectedCount > 0
                ? "运行中 · 已连接 \(store.connectedCount) 台设备（手机/平板/电脑）"
                : "运行中 · 等待手机/平板/电脑扫码接入"
        }
        return "手机、iPad 平板与电脑浏览器扫码直连，免装 App、支持六轴体感与 8 人混接"
    }

    package var body: some View {
        CardGroup("局域网无线手柄") {
            CardRow(
                "无线手柄中心",
                detail: statusDetail,
                dot: store.running ? (store.gameConnected ? LauncherPalette.ready : LauncherPalette.cream) : nil
            ) {
                HStack(spacing: 8) {
                    Button(store.running ? "停止" : "开启服务") {
                        store.toggleService()
                    }
                    Button("打开面板", action: onOpen)
                }
            }
            CardDivider()
            CardRow("启动软件时自动开启", detail: "打开 NX2Apple 后自动监听局域网无线手柄扫码") {
                Toggle("启动软件时自动开启", isOn: $store.autoStartOnLaunch)
                    .labelsHidden()
                    .toggleStyle(LauncherSwitchStyle())
            }
        }
    }
}
