import SwiftUI

private struct ReviewSessionData: Codable {
    let scope: String
    let items: [ReviewItem]
    let index: Int
}

private enum QuizPhase { case ask, revealed }

/// 复习 / 学新词：抽卡 → 单词组（点词展开释义）→ 底部评分（不记得 / 模糊 / 记得）
struct ReviewView: View {
    let route: ReviewRoute
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    @State private var items: [ReviewItem] = []
    @State private var index = 0
    @State private var expanded: [Bool] = []
    @State private var loading = false
    @State private var quizPhase: QuizPhase = .ask
    @State private var revealedFrom: String? = nil
    @State private var localShowAuth = false
    @State private var loadSeq = 0

    private let sessionKey = "wn_review_session"

    private var isNewMode: Bool { route.mode == .newWords }

    private var current: ReviewItem? {
        index < items.count ? items[index] : nil
    }

    private var hideMeanings: Bool {
        isNewMode && (current?.review.isNew ?? false) && quizPhase == .ask
    }

    private var done: Bool { !items.isEmpty && index >= items.count }
    private var empty: Bool { !loading && items.isEmpty }

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            VStack(spacing: 0) {
                topBar
                if store.isLoggedIn {
                    statsRow
                    progressBar
                }
                bodyContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 18)
        }
        .sheet(isPresented: $localShowAuth) {
            AuthView()
                .environmentObject(store)
                .environment(\.wn, wn)
        }
        .task { await initialLoad() }
        .onChange(of: store.isLoggedIn) { loggedIn in
            if loggedIn {
                Task {
                    await store.refreshReviewStats()
                    await loadSession()
                }
            }
        }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                WNHaptic.tap()
                store.reviewRoute = nil
                store.tab = .study
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(wn.pal.cardSurface))
                    .overlay(Circle().strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")

            Text(isNewMode ? "学新词" : "复习")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(wn.pal.text)

            Spacer()

            if store.isLoggedIn {
                Text("\(min(index + 1, max(items.count, 1))) / \(items.count)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(wn.pal.textSoft)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var statsRow: some View {
        let st = store.reviewStats
        return HStack(spacing: 0) {
            statCell("\(st?.dueToday ?? 0)", "待复习", primary: true)
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 30)
            statCell("\(st?.learning ?? 0)", "学习中")
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 30)
            statCell("\(st?.mature ?? 0)", "已巩固")
        }
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        .padding(.bottom, 12)
    }

    private func statCell(_ num: String, _ label: String, primary: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(num)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(primary ? wn.pal.accent : wn.pal.text)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(wn.pal.textSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private var progressBar: some View {
        GeometryReader { geo in
            let pct = items.isEmpty ? 0 : min(1, Double(index) / Double(items.count))
            ZStack(alignment: .leading) {
                Capsule().fill(wn.pal.line)
                Capsule().fill(wn.pal.accent)
                    .frame(width: max(0, geo.size.width * pct))
                    .animation(.easeOut(duration: 0.3), value: index)
            }
        }
        .frame(height: 3)
        .padding(.horizontal, 4)
        .padding(.bottom, 16)
    }

    // MARK: 主体

    @ViewBuilder
    private var bodyContent: some View {
        if !store.isLoggedIn {
            stateCard(icon: "arrow.triangle.2.circlepath", title: "登录后开始复习",
                      message: "复习进度与排程保存在云端，登录后即可继续学习。",
                      cta: "去登录") { localShowAuth = true }
        } else if loading && items.isEmpty {
            Text("正在准备复习卡片…")
                .font(.system(size: 13))
                .foregroundStyle(wn.pal.textDim)
                .padding(.top, 40)
        } else if empty {
            stateCard(icon: isNewMode ? "book" : "tray",
                      title: isNewMode ? "暂无新词可学" : "还没有可复习的卡片",
                      message: isNewMode
                        ? "复习池里的卡都学过了。去卡片页收藏更多，就会有新词进来。"
                        : "收藏或创建卡片后会自动进入复习池。去学习几张吧！",
                      cta: isNewMode ? "去卡片页" : "去卡片流") {
                store.reviewRoute = nil
                store.tab = .cards
            }
        } else if done {
            stateCard(icon: "checkmark",
                      title: isNewMode ? "新词学完了" : "本轮复习完成",
                      message: isNewMode
                        ? "这批新词已加入复习排程，明天会回来检验。"
                        : "今天已复习 \(store.reviewStats?.reviewsToday ?? 0) 次。坚持每天复习，记得更牢。",
                      cta: isNewMode ? "再学一批" : "再来一轮") {
                Task { await loadSession() }
            }
        } else if let current {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                cardView(current)
                    .id(current.card.id)
                    .padding(.top, 8)
                Spacer(minLength: 0)
                if hideMeanings {
                    HStack(spacing: 9) {
                        gradeButton("不认识", bg: wn.pal.danger, border: wn.pal.dangerBorder, fg: wn.pal.dangerText) {
                            WNHaptic.tap()
                            revealedFrom = "unknown"
                            withAnimation(.easeInOut(duration: 0.2)) { quizPhase = .revealed }
                        }
                        gradeButton("认识", bg: wn.pal.accent, border: wn.pal.accent, fg: wn.pal.ink) {
                            WNHaptic.tap()
                            revealedFrom = "know"
                            withAnimation(.easeInOut(duration: 0.2)) { quizPhase = .revealed }
                        }
                    }
                } else {
                    Text(intervalHint(current))
                        .font(.system(size: 11.5))
                        .foregroundStyle(wn.pal.textDim)
                        .padding(.bottom, 10)
                    HStack(spacing: 9) {
                        gradeButton("不记得", bg: wn.pal.danger, border: wn.pal.dangerBorder, fg: wn.pal.dangerText) {
                            commit(0)
                        }
                        gradeButton("模糊", bg: wn.pal.cardSurface, border: wn.pal.line, fg: wn.pal.textSoft) {
                            commit(3)
                        }
                        gradeButton("记得", bg: wn.pal.accent, border: wn.pal.accent, fg: wn.pal.ink) {
                            commit(5)
                        }
                    }
                }
            }
            .padding(.bottom, 18)
        }
    }

    private func intervalHint(_ item: ReviewItem) -> String {
        let p = predictIntervals(reps: item.review.reps, interval: item.review.interval, ease: item.review.ease)
        if revealedFrom == "unknown" {
            return "花几秒记一下 · 记住后 \(formatDays(p.hard))再见"
        }
        return "不记得 \(formatDays(p.again)) · 模糊 \(formatDays(p.hard)) · 记得 \(formatDays(p.good))"
    }

    // MARK: 卡片

    private func cardView(_ item: ReviewItem) -> some View {
        let card = item.card
        let isMeaning = card.type == "meaning"
        let frag = (!isMeaning && store.highlightSame) ? commonFragment(card.words.map(\.word)) : ""
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isMeaning ? wn.pal.purple : wn.pal.accent)
                        .frame(width: 7, height: 7)
                    Text(card.typeLabelText)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(wn.pal.textSoft)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Capsule().fill(wn.pal.surface))
                .overlay(Capsule().strokeBorder(wn.pal.glassBorder, lineWidth: 0.8))
                if item.review.isNew {
                    Text("· 新卡")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(wn.pal.textDim)
                }
                Spacer()
            }
            .padding(.bottom, 4)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(card.words.indices), id: \.self) { i in
                        wordItem(card.words[i], i: i, isLast: i == card.words.count - 1, frag: frag)
                    }
                }
            }
            .frame(maxHeight: 420)

            if hideMeanings {
                Text("先回忆意思，再选择下面")
                    .font(.system(size: 11.5))
                    .foregroundStyle(wn.pal.textDim)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .overlay(alignment: .top) {
                        Rectangle().fill(wn.pal.line).frame(height: 0.5)
                    }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous).fill(wn.pal.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1)
        )
        .shadow(color: wn.pal.focusShadow, radius: 22, y: 10)
        .padding(.horizontal, 2)
    }

    private func wordItem(_ w: WordEntry, i: Int, isLast: Bool, frag: String) -> some View {
        let open = (expanded.indices.contains(i) ? expanded[i] : false) && !hideMeanings
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                guard !hideMeanings else { return }
                WNHaptic.tap()
                if expanded.indices.contains(i) { expanded[i].toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(highlightedWord(w.word, frag: frag))
                        .font(.system(size: wordFontSize(w.word), weight: .bold))
                        .foregroundStyle(wn.pal.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 6)
                    if !hideMeanings {
                        Text(open ? "收起" : "看释义")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(wn.pal.textSoft)
                    }
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if open && !w.meaning.isEmpty {
                Text(w.meaning)
                    .font(.system(size: 15))
                    .foregroundStyle(wn.pal.textSoft)
                    .lineSpacing(5)
                    .padding(.bottom, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            if !isLast { Rectangle().fill(wn.pal.line).frame(height: 0.5) }
        }
        .animation(.easeInOut(duration: 0.2), value: open)
    }

    private func highlightedWord(_ word: String, frag: String) -> AttributedString {
        var attr = AttributedString(word)
        guard !frag.isEmpty else { return attr }
        if let range = attr.range(of: frag, options: .caseInsensitive) {
            attr[range].foregroundColor = wn.pal.sameLetter
        }
        return attr
    }

    // MARK: 按钮

    private func gradeButton(_ title: String, bg: Color, border: Color, fg: Color, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Text(title)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(fg)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(bg))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(border, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func stateCard(icon: String, title: String, message: String, cta: String, action: @escaping () -> Void) -> some View {
        WNStateCard(icon: icon, title: title, message: message, cta: cta, action: action)
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
    }

    // MARK: 逻辑

    private func initialLoad() async {
        guard store.isLoggedIn else { return }
        await store.refreshReviewStats()
        if !isNewMode, let saved = restoreSession() {
            store.setReviewScope(ReviewScope(rawValue: saved.scope) ?? store.reviewScope)
            items = saved.items
            index = min(max(0, saved.index), max(0, saved.items.count - 1))
            expanded = Array(repeating: false, count: current?.card.words.count ?? 0)
            quizPhase = .ask
            revealedFrom = nil
        } else {
            await loadSession()
        }
    }

    private func loadSession() async {
        guard store.isLoggedIn else { return }
        loadSeq += 1
        let seq = loadSeq
        loading = true
        do {
            let limit: Int
            if isNewMode {
                limit = store.newQty
            } else {
                limit = store.revQty < 0 ? 50 : store.revQty
            }
            let list = try await store.api.reviewNext(limit: limit, scope: store.reviewScope, mode: route.mode)
            guard seq == loadSeq else { return }
            items = list
            index = 0
            expanded = Array(repeating: false, count: list.first?.card.words.count ?? 0)
            quizPhase = .ask
            revealedFrom = nil
            if list.isEmpty { clearSession() } else { persistSession() }
        } catch {
            if seq == loadSeq {
                store.toast(error.localizedDescription)
            }
        }
        if seq == loadSeq { loading = false }
    }

    private func commit(_ grade: Int) {
        guard let cur = current else { return }
        WNHaptic.tap()
        store.submitReview(cardId: cur.card.id, grade: grade, isNew: cur.review.isNew)
        let next = index + 1
        withAnimation(.easeOut(duration: 0.18)) { index = next }
        expanded = Array(repeating: false, count: index < items.count ? items[index].card.words.count : 0)
        quizPhase = .ask
        revealedFrom = nil
        if next >= items.count { clearSession() } else { persistSession() }
    }

    private func persistSession() {
        let data = ReviewSessionData(scope: store.reviewScope.rawValue, items: items, index: index)
        if let encoded = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(encoded, forKey: sessionKey)
        }
    }

    private func restoreSession() -> ReviewSessionData? {
        guard let data = UserDefaults.standard.data(forKey: sessionKey),
              let s = try? JSONDecoder().decode(ReviewSessionData.self, from: data),
              !s.items.isEmpty,
              s.index >= 0, s.index < s.items.count,
              ReviewScope(rawValue: s.scope) != nil else { return nil }
        return s
    }

    private func clearSession() {
        UserDefaults.standard.removeObject(forKey: sessionKey)
    }
}
