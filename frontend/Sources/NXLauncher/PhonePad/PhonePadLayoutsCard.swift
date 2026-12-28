import SwiftUI
import AppKit
import NXCore
import NXModel

/// Manages the 9 built-in controller templates, synced custom layouts, JSON import/export,
/// and per-game recommended phone controller profiles.
package struct PhonePadLayoutsCard: View {
    @ObservedObject var store: PhonePadStore
    let games: [(titleID: String, name: String)]
    @State private var selectedGameTitleID: String = ""
    @State private var bindingTemplate: String = PhonePadTemplateID.proClassic.rawValue
    @State private var bindingMode: PhonePadMode = .pro
    @State private var importNote: String?

    package init(store: PhonePadStore, games: [(titleID: String, name: String)]) {
        self.store = store
        self.games = games
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 1. Default template selector + 9 presets gallery
            CardGroup("手柄模板库（9 套内置模板）") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("新手机加入时的默认模板").foregroundStyle(DS.Color.textSecondary)
                        Spacer()
                        Picker("", selection: $store.defaultTemplateId) {
                            ForEach(PhonePadTemplateID.allCases) { tpl in
                                Text(tpl.nameZH).tag(tpl.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 220)

                        Picker("", selection: $store.defaultMode) {
                            ForEach(PhonePadMode.allCases) { m in
                                Text(m.displayNameZH).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 110)

                        if store.connectedCount > 0 {
                            Button("实时同步到已连手机") {
                                store.pushTemplateToAll(templateId: store.defaultTemplateId)
                                importNote = "已向 \(store.connectedCount) 部已连接手机实时推送模板 ✓"
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                        ForEach(PhonePadTemplateID.allCases) { tpl in
                            let selected = store.defaultTemplateId == tpl.rawValue
                            Button {
                                store.defaultTemplateId = tpl.rawValue
                                store.defaultMode = tpl.recommendedMode
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(tpl.nameZH).font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text(tpl.recommendedMode.displayNameZH)
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.white.opacity(0.08))
                                            .clipShape(Capsule())
                                    }
                                    Text(tpl.descriptionZH)
                                        .font(.caption2)
                                        .foregroundStyle(DS.Color.textSecondary)
                                        .lineLimit(2)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(selected ? LauncherPalette.selectedFill : Color.white.opacity(0.03))
                                .clipShape(RoundedRectangle(cornerRadius: 11))
                                .overlay(RoundedRectangle(cornerRadius: 11).stroke(selected ? LauncherPalette.selectedBorder : LauncherPalette.cardBorder, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }

            // 2. Per-game binding & Custom layouts archive
            CardGroup("按游戏独立配置与自定义布局管理") {
                VStack(alignment: .leading, spacing: 12) {
                    if !games.isEmpty {
                        HStack(spacing: 8) {
                            Picker("游戏", selection: $selectedGameTitleID) {
                                Text("选择游戏库中的游戏…").tag("")
                                ForEach(games, id: \.titleID) { g in
                                    Text(g.name).tag(g.titleID)
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: 230)

                            Picker("模板", selection: $bindingTemplate) {
                                ForEach(PhonePadTemplateID.allCases) { t in
                                    Text(t.nameZH).tag(t.rawValue)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 170)

                            Picker("模式", selection: $bindingMode) {
                                ForEach(PhonePadMode.allCases) { m in
                                    Text(m.displayNameZH).tag(m)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 110)

                            Button("保存游戏配置") {
                                guard let g = games.first(where: { $0.titleID == selectedGameTitleID }) else { return }
                                store.saveGameBinding(titleID: g.titleID, gameName: g.name, templateId: bindingTemplate, mode: bindingMode)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(selectedGameTitleID.isEmpty)
                        }
                    }

                    if !store.layoutArchive.gameBindings.isEmpty {
                        ForEach(store.layoutArchive.gameBindings.values.sorted(by: { $0.gameName < $1.gameName }), id: \.titleID) { b in
                            HStack {
                                Text(b.gameName).fontWeight(.medium)
                                Spacer()
                                Text(PhonePadTemplateID(rawValue: b.templateId)?.nameZH ?? b.templateId)
                                    .font(.caption).foregroundStyle(DS.Color.textSecondary)
                                Text("· \(b.mode.displayNameZH)")
                                    .font(.caption).foregroundStyle(DS.Color.textSecondary)
                                Button("删除") { store.removeGameBinding(titleID: b.titleID) }
                                    .buttonStyle(.borderless).foregroundStyle(LauncherPalette.danger).font(.caption)
                            }
                        }
                        Divider().opacity(0.25)
                    }

                    if !store.layoutArchive.customLayouts.isEmpty {
                        Text("从手机同步的自定义布局").font(.caption).foregroundStyle(DS.Color.textSecondary)
                        ForEach(store.layoutArchive.customLayouts) { layout in
                            HStack {
                                Text(layout.name).font(.subheadline)
                                Text("(\(layout.orientation == "portrait" ? "竖屏" : "横屏") · \(layout.theme))")
                                    .font(.caption).foregroundStyle(DS.Color.textTertiary)
                                Spacer()
                                if store.connectedCount > 0 {
                                    Button("实时推送") {
                                        store.pushTemplateToAll(templateId: layout.baseTemplate, controlsJSON: layout.controlsJSON)
                                        importNote = "已将「\(layout.name)」实时推送到已连接手机 ✓"
                                    }
                                    .buttonStyle(.borderedProminent).controlSize(.small)
                                }
                                Button("复制") { store.duplicateCustomLayout(id: layout.id) }
                                    .buttonStyle(.bordered).controlSize(.small)
                                Button("删除") { store.deleteCustomLayout(id: layout.id) }
                                    .buttonStyle(.bordered).controlSize(.small).tint(LauncherPalette.danger)
                            }
                        }
                        Divider().opacity(0.25)
                    }

                    HStack(spacing: 10) {
                        Button("导出全部布局 JSON") {
                            let json = store.exportLayoutsJSON()
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(json, forType: .string)
                            importNote = "已将全部自定义布局和游戏配置导出到剪贴板 ✓"
                        }
                        .buttonStyle(.bordered).controlSize(.small)

                        Button("从剪贴板导入布局") {
                            let raw = NSPasteboard.general.string(forType: .string) ?? ""
                            importNote = store.importLayoutsJSON(raw) ? "布局导入成功 ✓" : "剪贴板中未检测到有效的布局 JSON"
                        }
                        .buttonStyle(.bordered).controlSize(.small)

                        Button("恢复全部默认") {
                            store.resetLayoutsToDefault()
                            importNote = "已恢复全部默认布局配置"
                        }
                        .buttonStyle(.bordered).controlSize(.small).tint(LauncherPalette.danger)

                        if let note = importNote {
                            Text(note).font(.caption).foregroundStyle(DS.Color.textPrimary)
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}
