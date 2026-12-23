import SwiftUI

private struct CardScrollHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// 卡片详情：全屏展示，卡片本体对齐 App 卡片视觉；点单词朗读，底部为所有者的管理操作。
struct CardDetailView: View {
    let cardId: String
    var initialCard: WNCard? = nil
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss
    @State private var tipExpanded = false
    @State private var scrollContentH: CGFloat = 180
    @State private var remoteCard: WNCard? = nil
    @State private var loadAttempted = false

    private var card: WNCard? {
        if let p = store.previewCard, p.id == cardId { return p }
        if let c = store.cards.first(where: { $0.id == cardId }) { return c }
        if let c = store.favCards.first(where: { $0.id == cardId }) { return c }
        if let c = store.mineCards.first(where: { $0.id == cardId }) { return c }
        if let c = remoteCard { return c }
        return initialCard
    }

    private let cardWidth: CGFloat = min(UIScreen.main.bounds.width - 40, 340)
    private var maxScrollH: CGFloat { max(140, UIScreen.main.bounds.height * 0.68 - 150) }
    private var scrollH: CGFloat { min(max(scrollContentH, 44), maxScrollH) }

    private var onScrim: Color { Color(red: 242 / 255, green: 244 / 255, blue: 247 / 255) }
    private var onScrimBg: Color { Color.white.opacity(0.16) }
    private var onScrimBorder: Color { Color.white.opacity(0.22) }

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
                .ignoresSafeArea()
            Color.black.opacity(wn.isDark ? 0.45 : 0.32)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }

            if let card {
                VStack(spacing: 10) {
                    detailCard(card)
                    actionRow(card)
                }
                .padding(.horizontal, 16)
            } else {
                WNStateCard(icon: "rectangle.stack", title: "卡片不存在", message: "这张卡片可能已被删除或设为私有。", cta: "返回") { close() }
                    .padding(.horizontal, 28)
            }
        }
        .onAppear {
            guard let card, card.isPublic else { return }
            Task { _ = try? await store.api.markViewed(id: card.id) }
        }
        .task {
            guard !loadAttempted else { return }
            loadAttempted = true
            // 本地列表里没有（搜索 / 榜单 / 分享链接进入）→ 向后端拉单卡详情
            if card == nil {
                remoteCard = try? await store.api.cardDetail(id: cardId, auth: store.token != nil)
            }
        }
    }

    private func close() {
        store.previewCard = nil
        dismiss()
    }

    // MARK: 卡片本体

    private func detailCard(_ card: WNCard) -> some View {
        VStack(spacing: 0) {
            head(card)
            wordScroll(card)
            tipBlock(card)
            foot(card)
        }
        .padding(19)
        .frame(width: cardWidth)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        .overlay(alignment: .top) {
            Rectangle().fill(wn.pal.line).frame(height: 1).padding(.horizontal, 40)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: wn.pal.focusShadow, radius: 24, y: 12)
    }

    private func head(_ card: WNCard) -> some View {
        let favorited = store.favorites.contains(card.id)
        return HStack {
            HStack(spacing: 7) {
                Circle()
                    .fill(card.type == "meaning" ? wn.pal.purple : wn.pal.accent)
                    .frame(width: 7, height: 7)
                Text(card.typeLabelText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(wn.pal.textSoft)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
            .background(Capsule().fill(wn.pal.surface))
            .overlay(Capsule().strokeBorder(wn.pal.glassBorder, lineWidth: 1))

            Spacer(minLength: 8)

            Button {
                WNHaptic.favorite(!favorited)
                Task { await store.toggleFavorite(card) }
            } label: {
                Image(systemName: favorited ? "star.fill" : "star")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(favorited ? wn.pal.sameLetter : wn.pal.accentText)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(favorited ? wn.pal.accentSoft : wn.pal.surface))
                    .overlay(Circle().strokeBorder(favorited ? wn.pal.accentLine : wn.pal.glassBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favorited ? "取消收藏" : "收藏这张卡片")
        }
        .padding(.bottom, 13)
    }

    private func wordScroll(_ card: WNCard) -> some View {
        let frag = store.highlightSame && card.type != "meaning"
            ? commonFragment(card.words.map(\.word)) : ""
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("点单词可朗读")
                    .font(.system(size: 10))
                    .foregroundStyle(wn.pal.textDim)
                    .padding(.leading, 2)
                    .padding(.bottom, 2)

                ForEach(card.words) { w in
                    wordRow(w, frag: frag)
                }

                if !card.note.isEmpty { noteBlock(card.note) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GeometryReader { g in
                    Color.clear.preference(key: CardScrollHeightKey.self, value: g.size.height)
                }
            )
        }
        .frame(height: scrollH)
        .onPreferenceChange(CardScrollHeightKey.self) { v in
            if abs(v - scrollContentH) > 0.5 { scrollContentH = v }
        }
    }

    private func wordRow(_ w: WordEntry, frag: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                WNHaptic.tap()
                SpeechManager.shared.speak(w.word)
            } label: {
                highlighted(w.word, frag: frag)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("朗读 \(w.word)")

            if !w.meaning.isEmpty {
                Text(w.meaning)
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textSoft)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardInner))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.subCardBorder, lineWidth: 1))
    }

    private func highlighted(_ word: String, frag: String) -> Text {
        let size: CGFloat = 24
        let full = Text(word).font(.system(size: size, weight: .bold)).foregroundColor(wn.pal.text)
        guard !frag.isEmpty, let r = word.range(of: frag, options: .caseInsensitive) else { return full }
        let head = Text(String(word[..<r.lowerBound])).font(.system(size: size, weight: .bold)).foregroundColor(wn.pal.text)
        let hit = Text(String(word[r])).font(.system(size: size, weight: .heavy)).foregroundColor(wn.pal.sameLetter)
        let tail = Text(String(word[r.upperBound...])).font(.system(size: size, weight: .bold)).foregroundColor(wn.pal.text)
        return head + hit + tail
    }

    private func noteBlock(_ note: String) -> some View {
        HStack(spacing: 0) {
            Rectangle().fill(wn.pal.accentLine).frame(width: 3)
            VStack(alignment: .leading, spacing: 5) {
                Text("相似点")
                    .font(.system(size: 10))
                    .tracking(1.5)
                    .foregroundStyle(wn.pal.accentText)
                Text(note)
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textSoft)
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 13)
        }
        .padding(.vertical, 14)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardInner))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.top, 12)
    }

    private func tipBlock(_ card: WNCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Text("✦").font(.system(size: 13)).foregroundStyle(wn.pal.accentText)
                    Text("记忆技巧")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                }
                Spacer()
                Text(card.tip.isEmpty ? "作者还没写" : (tipExpanded ? "收起" : "点开查看"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(wn.pal.accentText)
            }
            if tipExpanded && !card.tip.isEmpty {
                Text(card.tip)
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textSoft)
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(wn.pal.cardInner))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(wn.pal.subCardBorder, lineWidth: 0.6))
        .contentShape(Rectangle())
        .onTapGesture {
            guard !card.tip.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.2)) { tipExpanded.toggle() }
        }
        .padding(.top, 13)
    }

    private func foot(_ card: WNCard) -> some View {
        HStack(spacing: 8) {
            WNAvatar(url: resolveAvatar(card.authorAvatar), name: card.author ?? "词", size: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text("by \(card.author?.isEmpty == false ? card.author! : "词邻")")
                    .font(.system(size: 12))
                    .foregroundStyle(wn.pal.textDim)
                    .lineLimit(1)
                if let sig = card.authorSignature, !sig.isEmpty {
                    Text("「\(sig)」")
                        .font(.system(size: 11))
                        .italic()
                        .foregroundStyle(wn.pal.textDim)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            Text("◉ \(card.views)")
                .font(.system(size: 12))
                .foregroundStyle(wn.pal.textDim)

            Button {
                store.openShare(card)
            } label: {
                Text("分享")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(wn.pal.accentText)
                    .padding(.vertical, 5)
                    .padding(.horizontal, 9)
                    .background(Capsule().fill(wn.pal.surface))
                    .overlay(Capsule().strokeBorder(wn.pal.glassBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            if card.isPublic && store.user?.id != card.userId {
                Button {
                    store.openReport(card)
                } label: {
                    Text("举报")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(wn.pal.textDim)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 9)
                        .background(Capsule().fill(wn.pal.surface))
                        .overlay(Capsule().strokeBorder(wn.pal.glassBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 13)
    }

    // MARK: 底部操作行（卡片之外）

    private func actionRow(_ card: WNCard) -> some View {
        let isOwner = store.user?.id == card.userId
        return VStack(spacing: 8) {
            if isOwner {
                HStack(spacing: 8) {
                    scrimButton("编辑") {
                        close()
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            store.openForm(card)
                        }
                    }
                    scrimButton(card.isPublic ? "转私有" : "转公开") {
                        Task { await store.setPublic(card, value: !card.isPublic) }
                    }
                    scrimButton("删除", danger: true) {
                        close()
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            store.requestDelete(card)
                        }
                    }
                }
            }
            Button {
                close()
            } label: {
                Text("关闭")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(onScrim)
                    .frame(width: 148, height: 44)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(onScrimBg))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(onScrimBorder, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭卡片详情")
        }
        .padding(.top, 2)
    }

    private func scrimButton(_ title: String, danger: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            WNHaptic.tap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(danger ? Color.white : onScrim)
                .frame(minWidth: 64, minHeight: 36)
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(danger ? Color(hex: 0xD94A45) : onScrimBg)
                )
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(onScrimBorder, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}
