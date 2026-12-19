import SwiftUI
import NXCore
import NXModel

/// Live real-time monitor for testing button presses, dual analog sticks, and 6-axis IMU telemetry.
package struct PhonePadTesterCard: View {
    @ObservedObject var store: PhonePadStore
    @Binding var selectedToken: String?

    package init(store: PhonePadStore, selectedToken: Binding<String?>) {
        self.store = store
        self._selectedToken = selectedToken
    }

    private var activeDevice: PhonePadDeviceSnapshot? {
        if let tok = selectedToken, let match = store.devices.first(where: { $0.id == tok }) {
            return match
        }
        return store.devices.first
    }

    private static let buttonLabels: [(String, UInt32)] = [
        ("A", 1 << 0), ("B", 1 << 1), ("X", 1 << 2), ("Y", 1 << 3),
        ("L", 1 << 6), ("R", 1 << 7), ("ZL", 1 << 8), ("ZR", 1 << 9),
        ("L3", 1 << 4), ("R3", 1 << 5), ("+", 1 << 10), ("-", 1 << 11),
        ("↑", 1 << 13), ("↓", 1 << 15), ("←", 1 << 12), ("→", 1 << 14),
        ("SL", (1 << 24) | (1 << 26)), ("SR", (1 << 25) | (1 << 27))
    ]

    package var body: some View {
        CardGroup("实时按键与六轴体感测试仪") {
            if let dev = activeDevice {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("正在监测：P\((dev.gamePlayerSlot ?? dev.preferredSlot) + 1) · \(dev.name)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if store.devices.count > 1 {
                            Picker("切换设备", selection: Binding(
                                get: { dev.id },
                                set: { selectedToken = $0 }
                            )) {
                                ForEach(store.devices) { d in
                                    Text("P\((d.gamePlayerSlot ?? d.preferredSlot) + 1) \(d.name)").tag(d.id)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }
                    }

                    HStack(alignment: .top, spacing: 20) {
                        // Analog sticks radar
                        HStack(spacing: 14) {
                            stickRadar(title: "左摇杆", x: dev.lx, y: dev.ly)
                            stickRadar(title: "右摇杆", x: dev.rx, y: dev.ry)
                        }

                        // Buttons live grid
                        VStack(alignment: .leading, spacing: 6) {
                            Text("按键实时状态").font(.caption).foregroundStyle(DS.Color.textSecondary)
                            LazyVGrid(columns: Array(repeating: GridItem(.fixed(42), spacing: 6), count: 6), spacing: 6) {
                                ForEach(Self.buttonLabels, id: \.0) { label, mask in
                                    let on = (dev.buttons & mask) != 0
                                    Text(label)
                                        .font(.caption.bold())
                                        .frame(width: 42, height: 26)
                                        .background(on ? LauncherPalette.cream : Color.white.opacity(0.07))
                                        .foregroundStyle(on ? LauncherPalette.onCream : DS.Color.textSecondary)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                            }
                        }

                        // 6-axis IMU live bars
                        VStack(alignment: .leading, spacing: 6) {
                            Text("六轴 IMU 实时数据").font(.caption).foregroundStyle(DS.Color.textSecondary)
                            imuBar("Acc X", value: dev.acc.0, range: 2.0, unit: "G")
                            imuBar("Acc Y", value: dev.acc.1, range: 2.0, unit: "G")
                            imuBar("Acc Z", value: dev.acc.2, range: 2.0, unit: "G")
                            imuBar("Gyro X", value: dev.gyro.0, range: 6.0, unit: "r/s")
                            imuBar("Gyro Y", value: dev.gyro.1, range: 6.0, unit: "r/s")
                            imuBar("Gyro Z", value: dev.gyro.2, range: 6.0, unit: "r/s")
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(16)
            } else {
                Text("连接一部手机后，此处将实时可视化显示按键、双摇杆坐标和六轴陀螺仪/加速度计数据。")
                    .font(.caption)
                    .foregroundStyle(DS.Color.textSecondary)
                    .padding(16)
            }
        }
    }

    private func stickRadar(title: String, x: Int16, y: Int16) -> some View {
        let nx = CGFloat(x) / 32767.0
        let ny = -CGFloat(y) / 32767.0
        return VStack(spacing: 4) {
            ZStack {
                Circle().fill(Color.white.opacity(0.05)).frame(width: 78, height: 78)
                Circle().stroke(LauncherPalette.cardBorder, lineWidth: 1).frame(width: 78, height: 78)
                Rectangle().fill(Color.white.opacity(0.08)).frame(width: 78, height: 1)
                Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1, height: 78)
                Circle()
                    .fill(LauncherPalette.cream)
                    .frame(width: 14, height: 14)
                    .offset(x: nx * 30, y: ny * 30)
            }
            Text(title).font(.caption2).foregroundStyle(DS.Color.textSecondary)
            Text(String(format: "%.2f, %.2f", Double(x) / 32767.0, Double(y) / 32767.0))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(DS.Color.textTertiary)
        }
    }

    private func imuBar(_ label: String, value: Float, range: Float, unit: String) -> some View {
        let clamped = max(-1, min(1, Double(value / range)))
        return HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(DS.Color.textSecondary)
                .frame(width: 44, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .center) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.08))
                    let w = abs(clamped) * (geo.size.width / 2)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LauncherPalette.cream)
                        .frame(width: max(2, w))
                        .offset(x: clamped >= 0 ? w / 2 : -w / 2)
                }
            }
            .frame(height: 6)
            Text(String(format: "%+.2f%@", value, unit))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(DS.Color.textTertiary)
                .frame(width: 62, alignment: .trailing)
        }
    }
}
