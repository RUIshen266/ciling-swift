import SwiftUI

private struct GameQuestion: Identifiable {
    let id = UUID()
    let prompt: String
    let options: [String]
    let answer: Int
    let explain: String
}

/// 词邻辨析：从复习池 / 本地卡片抽易混词对，出「词→义」「义→词」选择题。
struct GameView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    private enum Phase { case loading, needLogin, play, settle }

    @State private var phase: Phase = .loading
    @State private var questions: [GameQuestion] = []
    @State private var qIndex = 0
    @State private var picked: Int? = nil
    @State private var score = 0
    @State private var combo = 0
    @State private var maxCombo = 0
    @State private var rightCount = 0
    @State private var wrongCount = 0

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                switch phase {
                case .loading:
                    ProgressView().tint(wn.pal.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
                case .needLogin:
                    WNStateCard(icon: "person.crop.circle", title: "登录后开始辨析",
                                message: "词邻辨析会使用你的复习池与卡片内容出题。",
                                cta: "去登录") {
                        store.showGame = false
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 300_000_000)
                            store.showAuth = true
                        }
                    }
                    .padding(.horizontal, 24)
                    .frame(maxHeight: .infinity)
                case .play:
                    if let q = currentQuestion {
                        playBody(q)
                    }
                case .settle:
                    settleBody
                }
            }
        }
        .task { await start() }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                WNHaptic.tap()
                store.showGame = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(wn.pal.surface))
                    .overlay(Circle().strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")

            Text("词邻辨析")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(wn.pal.text)
            Spacer()
            if phase == .play {
                Text("\(score) 分")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(wn.pal.surface))
                if combo > 1 {
                    Text("连对 ×\(combo)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(wn.pal.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(wn.pal.accentSoft))
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var currentQuestion: GameQuestion? {
        qIndex < questions.count ? questions[qIndex] : nil
    }

    // MARK: 答题

    private func playBody(_ q: GameQuestion) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                // 进度
                VStack(alignment: .leading, spacing: 6) {
                    Text("第 \(qIndex + 1) / \(questions.count) 题")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(wn.pal.textDim)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(wn.pal.line)
                            Capsule().fill(wn.pal.accent)
                                .frame(width: geo.size.width * CGFloat(qIndex) / CGFloat(max(questions.count, 1)))
                        }
                    }
                    .frame(height: 4)
                }

                // 题干
                Text(q.prompt)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)

                // 选项
                VStack(spacing: 10) {
                    ForEach(Array(q.options.indices), id: \.self) { i in
                        optionButton(q, i: i, text: q.options[i])
                    }
                }

                // 辨析说明
                if picked != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 5) {
                            Image(systemName: picked == q.answer ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(picked == q.answer ? wn.pal.success : wn.pal.dangerText)
                            Text(picked == q.answer ? "答对了" : "答错了")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(picked == q.answer ? wn.pal.success : wn.pal.dangerText)
                        }
                        Text(q.explain)
                            .font(.system(size: 14))
                            .foregroundStyle(wn.pal.textSoft)
                            .lineSpacing(4)
                    }
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))

                    WNPrimaryButton(title: qIndex + 1 >= questions.count ? "查看结果" : "下一题") {
                        next()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
    }

    private func optionButton(_ q: GameQuestion, i: Int, text: String) -> some View {
        let answered = picked != nil
        let isCorrect = i == q.answer
        let isPicked = picked == i
        let bg: Color = {
            if !answered { return wn.pal.cardSurface }
            if isCorrect { return wn.pal.accentSoft }
            if isPicked { return wn.pal.danger }
            return wn.pal.cardSurface
        }()
        let border: Color = {
            if !answered { return wn.pal.cardBorder }
            if isCorrect { return wn.pal.accentLine }
            if isPicked { return wn.pal.dangerBorder }
            return wn.pal.cardBorder
        }()
        let fg: Color = {
            if answered && isPicked { return wn.pal.dangerText }
            return wn.pal.text
        }()
        return Button {
            guard picked == nil else { return }
            WNHaptic.tap()
            picked = i
            if isCorrect {
                rightCount += 1
                combo += 1
                maxCombo = max(maxCombo, combo)
                score += 10 + min(combo - 1, 5) * 2
            } else {
                wrongCount += 1
                combo = 0
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(String(UnicodeScalar(65 + i)!))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(wn.pal.textDim)
                    .frame(width: 20)
                Text(text)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(fg)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if answered && isCorrect {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(wn.pal.accent)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(bg))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(border, lineWidth: answered && (isCorrect || isPicked) ? 1.6 : 1))
        }
        .buttonStyle(.plain)
        .disabled(answered)
    }

    // MARK: 结算

    private var settleBody: some View {
        let total = max(rightCount + wrongCount, 1)
        let accuracy = Int((Double(rightCount) / Double(total) * 100).rounded())
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                Image(systemName: "sparkles")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
                    .padding(.top, 30)
                Text("本轮完成")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                Text("\(score) 分")
                    .font(.system(size: 44, weight: .heavy))
                    .foregroundStyle(wn.pal.accent)

                HStack(spacing: 0) {
                    settleCell("\(rightCount)", "答对")
                    Rectangle().fill(wn.pal.line).frame(width: 1, height: 30)
                    settleCell("\(wrongCount)", "答错")
                    Rectangle().fill(wn.pal.line).frame(width: 1, height: 30)
                    settleCell("\(accuracy)%", "正确率")
                    Rectangle().fill(wn.pal.line).frame(width: 1, height: 30)
                    settleCell("\(maxCombo)", "最高连对")
                }
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))

                VStack(spacing: 10) {
                    WNPrimaryButton(title: "再来一轮") {
                        Task { await start() }
                    }
                    WNSecondaryButton(title: "退出") {
                        store.showGame = false
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 30)
        }
    }

    private func settleCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(wn.pal.text)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(wn.pal.textDim)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 逻辑

    private func next() {
        picked = nil
        if qIndex + 1 >= questions.count {
            withAnimation(.easeInOut(duration: 0.2)) { phase = .settle }
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { qIndex += 1 }
        }
    }

    private func start() async {
        guard store.token != nil else {
            phase = .needLogin
            return
        }
        phase = .loading
        resetStats()
        do {
            var cards: [WNCard] = []
            var seen = Set<String>()
            func merge(_ list: [WNCard]) {
                for c in list where !c.id.isEmpty && !seen.contains(c.id) {
                    seen.insert(c.id)
                    cards.append(c)
                }
            }
            if let pool = try? await store.api.reviewNext(limit: 24, scope: store.reviewScope, mode: .review) {
                merge(pool.map(\.card))
            }
            merge(store.cards)
            merge(store.favCards)
            merge(store.mineCards)
            if cards.count < 8, let pub = try? await store.api.cards(scope: .publicCards) {
                merge(pub)
            }

            let usable = cards.filter { c in
                c.words.filter { !$0.word.isEmpty && !$0.meaning.isEmpty }.count >= 2
            }
            guard !usable.isEmpty else {
                store.toast("还没有可辨析的卡片，先去创建几张吧")
                store.showGame = false
                return
            }

            let allMeanings = cards.flatMap { $0.words.map(\.meaning) }.filter { !$0.isEmpty }
            let allWords = cards.flatMap { $0.words.map(\.word) }.filter { !$0.isEmpty }

            var qs: [GameQuestion] = []
            let pickedCards = Array(usable.shuffled().prefix(5))
            for card in pickedCards {
                let ws = card.words.filter { !$0.word.isEmpty && !$0.meaning.isEmpty }.shuffled()
                let a = ws[0]
                let b = ws[1]
                let explain: String = {
                    var s = "\(a.word) = \(a.meaning)\n\(b.word) = \(b.meaning)"
                    if card.type == "look" {
                        let frag = commonFragment([a.word, b.word])
                        if !frag.isEmpty { s += "\n共有片段：\(frag)" }
                    }
                    return s
                }()
                // 词→义
                var mOpts = [a.meaning]
                for m in allMeanings.shuffled() where !mOpts.contains(m) && m != a.meaning {
                    mOpts.append(m)
                    if mOpts.count == 4 { break }
                }
                let mAnswer = mOpts.count > 1 ? Int.random(in: 0..<mOpts.count) : 0
                if mOpts.count > 1 { mOpts.swapAt(0, mAnswer) }
                qs.append(GameQuestion(prompt: "「\(a.word)」是什么意思？", options: mOpts, answer: mAnswer, explain: explain))

                // 义→词
                var wOpts = [b.word]
                for w in allWords.shuffled() where !wOpts.contains(w) && w != b.word {
                    wOpts.append(w)
                    if wOpts.count == 4 { break }
                }
                let wAnswer = wOpts.count > 1 ? Int.random(in: 0..<wOpts.count) : 0
                if wOpts.count > 1 { wOpts.swapAt(0, wAnswer) }
                qs.append(GameQuestion(prompt: "「\(b.meaning)」对应哪个词？", options: wOpts, answer: wAnswer, explain: explain))
            }
            guard !qs.isEmpty else {
                store.toast("还没有可辨析的卡片，先去创建几张吧")
                store.showGame = false
                return
            }
            questions = qs
            qIndex = 0
            picked = nil
            withAnimation(.easeInOut(duration: 0.2)) { phase = .play }
        }
    }

    private func resetStats() {
        score = 0
        combo = 0
        maxCombo = 0
        rightCount = 0
        wrongCount = 0
        picked = nil
        qIndex = 0
    }
}
