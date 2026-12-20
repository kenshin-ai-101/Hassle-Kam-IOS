import HengjuanCore
import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var updateStatus = ""
    @State private var checking = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    Picker("照片像素", selection: $model.settings.resolution) { ForEach(CameraEngine.Resolution.allCases, id: \.self) { Text($0.label).tag($0) } }
                    Toggle("使用 JPEG 格式", isOn: $model.settings.jpeg)
                    Toggle("同时保存 RAW", isOn: $model.settings.saveRAW)
                    Toggle("同时保存未裁切的原片", isOn: $model.settings.keepOriginal)
                } header: { Text("照片") } footer: {
                    Text("像素指裁切前的整幅大小，65:24 保留约一半。镜头达不到所选像素时用它支持的最高值。多帧合成类模式固定使用 1200 万像素，亿像素模式固定存 JPEG。RAW 在普通、快拍（不变焦）和精合 RAW 模式下保存。")
                }
                Section("操作") {
                    Toggle("音量键和相机控制按钮拍照", isOn: $model.settings.volumeShutter)
                    Toggle("触感反馈", isOn: $model.settings.haptics)
                }
                Section {
                    TextField(DeviceInfo.name, text: $model.settings.deviceName).submitLabel(.done)
                } header: { Text("相框上的机型名") } footer: { Text("留空则自动识别。") }
                Section("外观") {
                    Picker("机身颜色", selection: $model.settings.deckTone) { ForEach(AppSettings.DeckTone.allCases, id: \.self) { Text($0.label).tag($0) } }
                    if UIApplication.shared.supportsAlternateIcons {
                        NavigationLink("App 图标") { page("App 图标") { IconPicker() } }
                    }
                }
                Section {
                    Picker("冬日主题", selection: $model.settings.holiday) { ForEach(HolidayTheme.allCases, id: \.self) { Text($0.label).tag($0) } }
                    if model.holidayActive { Toggle("取景框飘雪", isOn: $model.settings.finderSnow) }
                } header: { Text("节日") } footer: { Text("应季是 12 月 10 日到 1 月 2 日。开启后有飘雪、冬日开卷、5 款相框和 10 款图标。取景框里的雪不会拍进照片。") }
                Section("开场") {
                    Button("重播开卷动画") { model.replayIntro() }
                    Button("重新启动册页机身") { model.showSettings = false; model.setBody(.folio); model.resetBoot() }
                    Toggle("动画音效", isOn: $model.settings.sounds)
                }
                Section("镜头") {
                    ForEach(model.stops) { s in LabeledContent("\(s.label)×", value: "等效 \(s.focal35)mm\(s.factor > 1 ? " · 中心裁切" : "")") }
                }
                Section {
                    LabeledContent("版本", value: AppInfo.version)
                    Toggle("自动检查更新", isOn: $model.settings.autoUpdateCheck)
                    Button { check() } label: { HStack { Text("检查更新"); Spacer(); if checking { ProgressView() } else { Text(updateStatus).foregroundStyle(.secondary) } } }.disabled(checking)
                    NavigationLink(AppLinks.shared.hasCommunity ? "社群与致谢" : "致谢") { page("社群与致谢") { CommunityView() } }
                } header: { Text("关于") } footer: { Text("照片只在本机处理，不会上传。检查更新每天最多自动联网一次，只读取公开的版本信息。") }
            }
            .navigationTitle("设置").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
        .tint(Theme.jade)
        .sheet(isPresented: Binding(get: { model.update != nil }, set: { if !$0 { model.update = nil } })) {
            if let r = model.update { UpdateView(release: r) }
        }
    }

    private func page<V: View>(_ title: String, @ViewBuilder _ v: () -> V) -> some View {
        v().padding(.horizontal, 20).background(Theme.ink).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
    private func check() {
        checking = true; updateStatus = ""
        Task {
            switch await UpdateChecker.shared.check(manual: true) {
            case .available(let r): updateStatus = "有新版本"; model.update = r
            case .current, .skipped: updateStatus = "已是最新"
            case .unconfigured: updateStatus = "未配置更新源"
            case .failed: updateStatus = "暂时查不到，稍后再试"
            }
            checking = false
        }
    }
}
