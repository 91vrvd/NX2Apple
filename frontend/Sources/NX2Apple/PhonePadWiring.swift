import SwiftUI
import NXCore
import NXModel
import NXLauncher

/// Top-bar button with live wireless status dot and connected player badge.
struct PhonePadHeaderButton: View {
    @ObservedObject var store: PhonePadStore
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                HStack(spacing: 5) {
                    Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .medium))
                    if store.running {
                        Text(store.connectedCount > 0 ? "\(store.connectedCount)" : "开")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                }
                .foregroundStyle(store.running ? LauncherPalette.cream : Color.primary)
                if store.running {
                    Circle()
                        .fill(store.gameConnected ? LauncherPalette.ready : LauncherPalette.cream)
                        .frame(width: 7, height: 7)
                        .offset(x: 4, y: -3)
                }
            }
            .padding(.horizontal, store.running ? 10 : 0)
            .frame(minWidth: LauncherControl.height, minHeight: LauncherControl.height)
            .frame(height: LauncherControl.height)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .launcherGlass(in: Capsule())
        .launcherHover()
        .help(store.running ? "手机无线手柄服务运行中（已连 \(store.connectedCount) 部）" : "打开手机无线手柄（扫码直连）")
        .accessibilityLabel("手机无线手柄")
    }
}

/// Sheet presentation and active-game sync wiring for the wireless phone gamepad module.
private struct PhonePadSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    @ObservedObject var store: PhonePadStore
    @ObservedObject var library: GameLibrary
    let lang: Lang

    func body(content: Content) -> some View {
        content
            .onChange(of: library.selectedID) { _ in syncSelectedGame() }
            .onAppear { syncSelectedGame() }
            .sheet(isPresented: $isPresented) {
                VStack(spacing: 0) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                                .foregroundStyle(LauncherPalette.cream)
                            Text("手机无线手柄中心")
                                .font(DS.Font.headline)
                        }
                        Spacer()
                        Button("完成") { isPresented = false }
                            .keyboardShortcut(.cancelAction)
                            .buttonStyle(.borderedProminent)
                            .tint(LauncherPalette.cream)
                            .foregroundStyle(LauncherPalette.onCream)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(LauncherPalette.surface)
                    Divider().opacity(0.25)

                    PhonePadView(
                        store: store,
                        games: library.games.map { (titleID: $0.titleID, name: $0.displayName(lang)) }
                    )
                }
                .frame(minWidth: 820, idealWidth: 960, minHeight: 620, idealHeight: 760)
                .background(LauncherPalette.background)
            }
    }

    private func syncSelectedGame() {
        if let g = library.selected {
            store.setActiveGame(titleID: g.titleID, name: g.displayName(lang))
        }
    }
}

extension View {
    func phonePadSheet(isPresented: Binding<Bool>, store: PhonePadStore, library: GameLibrary, lang: Lang) -> some View {
        modifier(PhonePadSheetModifier(isPresented: isPresented, store: store, library: library, lang: lang))
    }
}
