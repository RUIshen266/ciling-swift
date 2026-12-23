import SwiftUI
import PhotosUI
import UIKit

// MARK: - 通用 Sheet 头部

struct SheetHeader: View {
    let title: String
    var onClose: (() -> Void)? = nil
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(wn.pal.text)
            Spacer()
            Button {
                if let onClose { onClose() } else { dismiss() }
            } label: {
                Text("完成")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct SheetBackground: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    var body: some View {
        WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            .ignoresSafeArea()
    }
}

// MARK: - 学习数据

struct LearningStatsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @State private var forecast: [ForecastItem] = []
    @State private var loading = true

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    SheetHeader(title: "学习数据")
                    hero
                    sectionTitle("复习池")
                    poolRows
                    sectionTitle("未来 7 天到期")
                    chart
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
        .task {
            await store.refreshReviewStats()
            forecast = (try? await store.api.reviewForecast(days: 7)) ?? []
            loading = false
        }
    }

    private var hero: some View {
        let st = store.reviewStats
        return HStack(spacing: 0) {
            heroCell("\(store.streak)", "连续天数")
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 36)
            heroCell("\(st?.reviewsToday ?? 0)", "今日复习")
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 36)
            heroCell("\(st?.mature ?? 0)", "已巩固")
        }
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    private func heroCell(_ num: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(num)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(wn.pal.text)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(wn.pal.textDim)
        }
        .frame(maxWidth: .infinity)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(wn.pal.textDim)
            .padding(.leading, 2)
    }

    private var poolRows: some View {
        let st = store.reviewStats
        return VStack(spacing: 0) {
            statRow("待复习", "\(st?.dueToday ?? 0)")
            divider
            statRow("学习中", "\(st?.learning ?? 0)")
            divider
            statRow("已巩固", "\(st?.mature ?? 0)")
            divider
            statRow("新卡", "\(st?.newCount ?? 0)")
        }
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(wn.pal.line).frame(height: 0.5).padding(.leading, 16)
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 14.5)).foregroundStyle(wn.pal.text)
            Spacer()
            Text(value).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(wn.pal.accentText)
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
    }

    private var chart: some View {
        let maxVal = max(1, forecast.map(\.dueCount).max() ?? 1)
        return Group {
            if forecast.isEmpty {
                Text(loading ? "加载中…" : "暂无预测数据")
                    .font(.system(size: 12.5))
                    .foregroundStyle(wn.pal.textDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
            } else {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(forecast) { f in
                        VStack(spacing: 5) {
                            Text(f.dueCount > 0 ? "\(f.dueCount)" : "")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(wn.pal.textSoft)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(f.dueCount == 0 ? wn.pal.line : wn.pal.accent)
                                .frame(height: max(2, CGFloat(f.dueCount) / CGFloat(maxVal) * 84))
                            Text(String(f.date.suffix(5)))
                                .font(.system(size: 10))
                                .foregroundStyle(wn.pal.textDim)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            }
        }
    }
}

// MARK: - 意见反馈

struct FeedbackView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    private let types: [(key: String, label: String)] = [
        ("suggestion", "功能建议"), ("bug", "问题反馈"), ("other", "其他")
    ]
    @State private var type = "suggestion"
    @State private var content = ""
    @State private var contact = ""
    @State private var busy = false

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    SheetHeader(title: "意见反馈")
                    HStack(spacing: 8) {
                        ForEach(types.indices, id: \.self) { i in
                            let t = types[i]
                            Button {
                                type = t.key
                            } label: {
                                WNPill(text: t.label, active: type == t.key)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("反馈内容")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(wn.pal.textDim)
                    ZStack(alignment: .topLeading) {
                        if content.isEmpty {
                            Text("说说你的建议或遇到的问题…")
                                .font(.system(size: 15))
                                .foregroundStyle(wn.pal.textDim)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                        }
                        TextEditor(text: $content)
                            .font(.system(size: 15))
                            .foregroundStyle(wn.pal.text)
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .frame(minHeight: 140)
                    }
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(wn.pal.cardSurface))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))

                    WNField(label: "联系方式（选填）", placeholder: "邮箱或手机号，方便我们回复你", text: $contact)

                    Button {
                        Task { await submit() }
                    } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView().tint(wn.pal.onAccent) }
                            Text("提交反馈").font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundStyle(wn.pal.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || busy ? wn.pal.accent.opacity(0.4) : wn.pal.accent))
                    }
                    .buttonStyle(.plain)
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || busy)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
    }

    private func submit() async {
        let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        busy = true
        defer { busy = false }
        do {
            _ = try await store.api.feedback(type: type, content: text,
                                             contact: contact.trimmingCharacters(in: .whitespaces))
            store.toast("反馈已提交，感谢你的建议")
            dismiss()
        } catch {
            store.toast(error.localizedDescription)
        }
    }
}

// MARK: - 账户 / 资料

struct AccountView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var signature = ""
    @State private var nameBusy = false
    @State private var sigBusy = false
    @State private var avatarBusy = false
    @State private var pickerItem: PhotosPickerItem? = nil

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    SheetHeader(title: "我的资料")

                    VStack(spacing: 10) {
                        WNAvatar(url: resolveAvatar(store.user?.avatar), name: store.user?.display ?? "词", size: 84)
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Text(avatarBusy ? "上传中…" : "更换头像")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(wn.pal.accent)
                        }
                        .disabled(avatarBusy)
                        Text(store.user?.email ?? "")
                            .font(.system(size: 12))
                            .foregroundStyle(wn.pal.textDim)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 8) {
                        WNField(label: "昵称", placeholder: "给自己起个名字", text: $name)
                        HStack {
                            Spacer()
                            Button {
                                Task { await saveName() }
                            } label: {
                                Text(nameBusy ? "保存中…" : "保存昵称")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(wn.pal.accent)
                            }
                            .buttonStyle(.plain)
                            .disabled(nameBusy)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        WNField(label: "个性签名", placeholder: "一句话介绍自己（最多 60 字）", text: $signature)
                        HStack {
                            Text("\(signature.count)/60")
                                .font(.system(size: 11.5))
                                .foregroundStyle(wn.pal.textDim)
                            Spacer()
                            Button {
                                Task { await saveSignature() }
                            } label: {
                                Text(sigBusy ? "保存中…" : "保存签名")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(wn.pal.accent)
                            }
                            .buttonStyle(.plain)
                            .disabled(sigBusy)
                        }
                    }

                    WNSecondaryButton(title: "退出登录", danger: true) {
                        dismiss()
                        store.logout()
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            name = store.user?.displayName ?? ""
            signature = store.user?.signature ?? ""
        }
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await uploadAvatar(item) }
        }
    }

    private func saveName() async {
        nameBusy = true
        defer { nameBusy = false }
        try? await store.updateName(name)
    }

    private func saveSignature() async {
        sigBusy = true
        defer { sigBusy = false }
        try? await store.updateSignature(String(signature.prefix(60)))
    }

    private func uploadAvatar(_ item: PhotosPickerItem) async {
        avatarBusy = true
        defer { avatarBusy = false; pickerItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        // 压缩到 256px 以内再 base64
        let side = min(image.size.width, image.size.height)
        let cropRect = CGRect(x: (image.size.width - side) / 2, y: (image.size.height - side) / 2, width: side, height: side)
        let cropped = image.cgImage?.cropping(to: cropRect).map { UIImage(cgImage: $0, scale: image.scale, orientation: image.imageOrientation) } ?? image
        let target = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: target)
        let small = renderer.image { _ in cropped.draw(in: CGRect(origin: .zero, size: target)) }
        guard let jpeg = small.jpegData(compressionQuality: 0.8) else { return }
        let dataUrl = "data:image/jpeg;base64," + jpeg.base64EncodedString()
        try? await store.uploadAvatar(dataUrl: dataUrl)
    }
}

// MARK: - 外观（主题）

struct ThemePickerView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    private let modes: [(key: String, label: String, sub: String, isDarkPreview: Bool?)] = [
        ("system", "跟随系统", "随系统外观自动切换", nil),
        ("light", "浅色", "白色卡片 · 清爽明亮", false),
        ("dark", "深色", "纯黑底 · 深灰卡片", true)
    ]

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(title: "外观")
                    ForEach(modes.indices, id: \.self) { i in
                        let m = modes[i]
                        Button {
                            store.setThemeMode(m.key)
                        } label: {
                            HStack(spacing: 14) {
                                themePreview(m.isDarkPreview)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.label)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(wn.pal.text)
                                    Text(m.sub)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(wn.pal.textDim)
                                }
                                Spacer()
                                if store.themeMode == m.key {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(wn.pal.accent)
                                }
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(store.themeMode == m.key ? wn.pal.accentLine : wn.pal.cardBorder, lineWidth: store.themeMode == m.key ? 1.5 : 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
    }

    private func themePreview(_ dark: Bool?) -> some View {
        let darkSide = WNPalette.dark
        let lightSide = WNPalette.light
        return ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill((dark ?? wn.isDark) ? darkSide.bg1 : lightSide.bg1)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill((dark ?? wn.isDark) ? darkSide.cardSurface : lightSide.cardSurface)
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder((dark ?? wn.isDark) ? darkSide.cardBorder : lightSide.cardBorder, lineWidth: 1))
                .padding(8)
            if dark == nil {
                Rectangle().fill(lightSide.bg1).frame(width: 14, height: 36)
                Rectangle().fill(darkSide.bg1).frame(width: 14, height: 36).offset(x: 14)
            }
        }
        .frame(width: 56, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }
}

// MARK: - 背景

struct BackgroundPickerView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(title: "背景")
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(WN_BACKGROUND_PRESETS) { preset in
                            Button {
                                store.setBackground(preset.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    ZStack {
                                        let colors = wn.isDark ? preset.dark : preset.light
                                        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                                        Circle().fill(wn.isDark ? preset.darkGlow1 : preset.lightGlow1)
                                            .frame(width: 80, height: 80).blur(radius: 22).opacity(0.8)
                                            .offset(x: -40, y: -24)
                                        Circle().fill(wn.isDark ? preset.darkGlow2 : preset.lightGlow2)
                                            .frame(width: 70, height: 70).blur(radius: 22).opacity(0.8)
                                            .offset(x: 40, y: 26)
                                    }
                                    .frame(height: 110)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(store.backgroundId == preset.id ? wn.pal.accent : wn.pal.cardBorder, lineWidth: store.backgroundId == preset.id ? 2 : 1))

                                    HStack {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(preset.label)
                                                .font(.system(size: 14.5, weight: .semibold))
                                                .foregroundStyle(wn.pal.text)
                                            Text(preset.desc)
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(wn.pal.textDim)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        if store.backgroundId == preset.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(wn.pal.accent)
                                        }
                                    }
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
    }
}

// MARK: - 设置

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    var body: some View {
        ZStack {
            SheetBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    SheetHeader(title: "设置")
                    VStack(spacing: 0) {
                        toggleRow("高亮相同字母", sub: "「长得像」卡片里把共有的字母标成蓝色", isOn: Binding(
                            get: { store.highlightSame },
                            set: { store.setHighlightSame($0) }
                        ))
                        divider
                        toggleRow("复制链接自动打开", sub: "复制分享链接后回到 App，自动跳到那张卡片", isOn: Binding(
                            get: { store.clipboardAutoOpen },
                            set: { store.setClipboardAutoOpen($0) }
                        ))
                        divider
                        toggleRow("复习提醒", sub: "每天 20:00，有待复习卡片时提醒", isOn: Binding(
                            get: { store.reminderEnabled },
                            set: { v in Task { await store.setReminderEnabled(v) } }
                        ))
                    }
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))

                    Text("词邻 iOS 原生版 v\(WN_APP_VERSION)")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(wn.pal.line).frame(height: 0.5).padding(.leading, 16)
    }

    private func toggleRow(_ title: String, sub: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(wn.pal.text)
                Text(sub)
                    .font(.system(size: 12))
                    .foregroundStyle(wn.pal.textDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(wn.pal.accent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}

// MARK: - 分享面板

struct ShareSheetView: View {
    let card: WNCard
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    @State private var shareUrl: String? = nil
    @State private var canManage = false
    @State private var loading = true
    @State private var busy = false

    var body: some View {
        ZStack {
            SheetBackground()
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: "分享卡片")
                WNGroup {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(card.typeLabelText + " · \(card.words.count) 个单词")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(wn.pal.textDim)
                        ForEach(Array(card.words.prefix(3))) { w in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(w.word).font(.system(size: 15, weight: .bold)).foregroundStyle(wn.pal.text)
                                Text(w.meaning).font(.system(size: 12.5)).foregroundStyle(wn.pal.textSoft).lineLimit(1)
                            }
                        }
                    }
                }

                if loading {
                    HStack(spacing: 8) {
                        ProgressView().tint(wn.pal.accent)
                        Text("正在准备分享链接…").font(.system(size: 13)).foregroundStyle(wn.pal.textDim)
                    }
                } else if let url = shareUrl {
                    WNGroup {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("分享链接").font(.system(size: 12, weight: .semibold)).foregroundStyle(wn.pal.textDim)
                            Text(url)
                                .font(.system(size: 13))
                                .foregroundStyle(wn.pal.text)
                                .textSelection(.enabled)
                                .lineLimit(3)
                        }
                    }
                    VStack(spacing: 10) {
                        WNPrimaryButton(title: "复制链接", icon: "doc.on.doc") {
                            UIPasteboard.general.string = url
                            store.toast("链接已复制")
                        }
                        if let u = URL(string: url) {
                            ShareLink(item: u) {
                                HStack(spacing: 6) {
                                    Image(systemName: "square.and.arrow.up").font(.system(size: 14, weight: .semibold))
                                    Text("更多分享方式").font(.system(size: 14, weight: .semibold))
                                }
                                .foregroundStyle(wn.pal.text)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(wn.pal.surface))
                                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(wn.pal.glassBorder, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                        if canManage {
                            HStack(spacing: 10) {
                                WNSecondaryButton(title: busy ? "处理中…" : "重新生成") {
                                    Task { await regenerate() }
                                }
                                WNSecondaryButton(title: "撤销链接", danger: true) {
                                    Task { await revoke() }
                                }
                            }
                        }
                    }
                } else {
                    Text("这张卡片还没有分享链接")
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.textDim)
                    WNPrimaryButton(title: "生成分享链接", icon: "link") {
                        Task { await createShare() }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .task { await loadShare() }
    }

    private func loadShare() async {
        loading = true
        defer { loading = false }
        if let info = try? await store.api.getCardShare(id: card.id) {
            shareUrl = normalizeShareURL(info.shareUrl)
            canManage = info.canManage == true
        }
    }

    private func createShare() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let res = try await store.api.createCardShare(id: card.id)
            shareUrl = normalizeShareURL(res.shareUrl)
            canManage = res.canManage == true || canManage
        } catch {
            store.toast(error.localizedDescription)
        }
    }

    private func regenerate() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            _ = try await store.api.deleteCardShare(id: card.id)
            let res = try await store.api.createCardShare(id: card.id)
            shareUrl = normalizeShareURL(res.shareUrl)
            canManage = res.canManage == true
            store.toast("已重新生成分享链接")
        } catch {
            store.toast(error.localizedDescription)
        }
    }

    private func revoke() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            _ = try await store.api.deleteCardShare(id: card.id)
            shareUrl = nil
            canManage = false
            store.toast("已撤销分享链接")
        } catch {
            store.toast(error.localizedDescription)
        }
    }
}

// MARK: - 举报

struct ReportSheetView: View {
    let card: WNCard
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    private let reasons = ["垃圾广告", "侵权抄袭", "不实或误导信息", "其他"]
    @State private var reason = "垃圾广告"
    @State private var detail = ""
    @State private var busy = false

    var body: some View {
        ZStack {
            SheetBackground()
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: "举报卡片")
                VStack(spacing: 8) {
                    ForEach(reasons, id: \.self) { r in
                        Button {
                            reason = r
                        } label: {
                            HStack {
                                Text(r).font(.system(size: 15)).foregroundStyle(wn.pal.text)
                                Spacer()
                                Image(systemName: reason == r ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(reason == r ? wn.pal.accent : wn.pal.textDim)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(wn.pal.surface))
                        }
                        .buttonStyle(.plain)
                    }
                }
                ZStack(alignment: .topLeading) {
                    if detail.isEmpty {
                        Text("补充说明（选填）")
                            .font(.system(size: 14))
                            .foregroundStyle(wn.pal.textDim)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }
                    TextEditor(text: $detail)
                        .font(.system(size: 14))
                        .foregroundStyle(wn.pal.text)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .frame(minHeight: 80)
                }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(wn.pal.surface))
                WNPrimaryButton(title: busy ? "提交中…" : "提交举报", disabled: busy) {
                    Task { await submit() }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
    }

    private func submit() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let full = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? reason : "\(reason)：\(detail.trimmingCharacters(in: .whitespacesAndNewlines))"
        do {
            let res = try await store.api.reportCard(id: card.id, reason: full)
            if res.already == true {
                store.toast("你已举报过这张卡片")
            } else if res.hidden == true {
                store.toast("举报成功，卡片已下架待复核")
            } else {
                store.toast("举报已提交，感谢反馈")
            }
            dismiss()
        } catch {
            store.toast(error.localizedDescription)
        }
    }
}

// MARK: - 更新提示

struct UpdateSheetView: View {
    let info: AppUpdateInfo
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            SheetBackground()
            VStack(alignment: .leading, spacing: 16) {
                Text(info.title?.isEmpty == false ? info.title! : "发现新版本 v\(info.version)")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                Text("当前版本 v\(WN_APP_VERSION) → v\(info.version)")
                    .font(.system(size: 12.5))
                    .foregroundStyle(wn.pal.textDim)
                if let notes = info.notes, !notes.isEmpty {
                    ScrollView {
                        Text(notes)
                            .font(.system(size: 14))
                            .foregroundStyle(wn.pal.textSoft)
                            .lineSpacing(5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 200)
                }
                Spacer(minLength: 0)
                WNPrimaryButton(title: "立即更新", icon: "arrow.down.circle") {
                    if let url = URL(string: info.downloadUrl) {
                        UIApplication.shared.open(url)
                    }
                    if info.force != true { dismiss() }
                }
                if info.force != true {
                    WNSecondaryButton(title: "以后再说") { dismiss() }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 24)
        }
    }
}
