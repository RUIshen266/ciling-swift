import SwiftUI

struct StudyHomeView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @State private var showSettings = false

    private var revQtyLabel: String {
        store.revQty < 0 ? "全部" : "\(store.revQty) 张"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                progressCard
                    .padding(.top, 20)
                sectionLabel("新词", top: 22)
                actionRow(
                    title: "学新词",
                    subtitle: store.reviewStats.map { $0.newCount > 0 ? "\($0.newCount) 个待学" : "暂无新词" } ?? "暂无新词",
                    icon: "sparkles"
                ) {
                    WNHaptic.tap()
                    store.startReview(mode: .newWords)
                }
                sectionLabel("复习", top: 16)
                actionRow(
                    title: "开始复习",
                    subtitle: "\(revQtyLabel) · \(store.reviewScope.label)",
                    icon: "arrow.triangle.2.circlepath"
                ) {
                    WNHaptic.tap()
                    store.startReview(mode: .review)
                }
                if !store.isLoggedIn {
                    loginHint.padding(.top, 14)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 96)
        }
        .sheet(isPresented: $showSettings) {
            StudySettingsSheet()
                .environmentObject(store)
                .environment(\.wn, wn)
        }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("学习")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                Text(store.streak > 0 ? "连续 \(store.streak) 天" : "开始今天的学习")
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textDim)
            }
            Spacer()
            Button {
                WNHaptic.tap()
                showSettings = true
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(wn.pal.surface))
                    .overlay(Circle().strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("学习设置")
        }
    }

    // MARK: 今日进度

    private var progressCard: some View {
        let done = store.reviewStats?.reviewsToday ?? 0
        let due = store.reviewStats?.dueToday ?? 0
        let total = max(due + done, 1)
        return HStack(spacing: 18) {
            ProgressRing(done: done, total: total, accent: wn.pal.accent, track: wn.pal.surface, text: wn.pal.text, dim: wn.pal.textDim)
            VStack(alignment: .leading, spacing: 5) {
                Text("今日进度")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                Text(progressSubtitle(done: done, due: due))
                    .font(.system(size: 12.5))
                    .foregroundStyle(wn.pal.textDim)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        .shadow(color: wn.pal.glassShadow, radius: 14, y: 6)
    }

    private func progressSubtitle(done: Int, due: Int) -> String {
        var s = "今日已复习 \(done) 张 · 还剩 \(due) 张"
        if let n = store.reviewStats?.newCount, n > 0 { s += "\n\(n) 个新词待学" }
        return s
    }

    // MARK: 行

    private func sectionLabel(_ text: String, top: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(wn.pal.textDim)
            .padding(.leading, 4)
            .padding(.top, top)
            .padding(.bottom, 8)
    }

    private func actionRow(title: String, subtitle: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(wn.pal.accentSoft))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                    Text(subtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(wn.pal.textSoft)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(wn.pal.textDim)
            }
            .frame(minHeight: 76)
            .padding(.vertical, 18)
            .padding(.horizontal, 18)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            .shadow(color: wn.pal.glassShadow, radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)，\(subtitle)")
    }

    private var loginHint: some View {
        Button {
            store.showAuth = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 16))
                    .foregroundStyle(wn.pal.accent)
                Text("登录后同步复习进度与排程")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(wn.pal.textSoft)
                Spacer()
                Text("去登录")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
            }
            .padding(15)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 环形进度

private struct ProgressRing: View {
    let done: Int
    let total: Int
    let accent: Color
    let track: Color
    let text: Color
    let dim: Color

    private let size: CGFloat = 66
    private let stroke: CGFloat = 7

    var body: some View {
        let pct = total > 0 ? min(1, Double(done) / Double(total)) : 0
        ZStack {
            Circle().stroke(track, lineWidth: stroke)
            Circle()
                .trim(from: 0, to: pct)
                .stroke(accent, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(done)")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(text)
                Text("/ \(max(total, 1))")
                    .font(.system(size: 9))
                    .foregroundStyle(dim)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("今日进度 \(done) / \(max(total, 1))")
    }
}

// MARK: - 学习设置

struct StudySettingsSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("学习设置")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(wn.pal.text)
                        Spacer()
                        Button("完成") { dismiss() }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(wn.pal.accent)
                    }
                    .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("每次复习")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(wn.pal.textDim)
                        HStack(spacing: 8) {
                            ForEach([10, 20, 50, -1], id: \.self) { n in
                                Button {
                                    store.setRevQty(n)
                                } label: {
                                    WNPill(text: n < 0 ? "全部" : "\(n) 张", active: store.revQty == n)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("每次学新词")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(wn.pal.textDim)
                        HStack(spacing: 8) {
                            ForEach([5, 10, 20, 50], id: \.self) { n in
                                Button {
                                    store.setNewQty(n)
                                } label: {
                                    WNPill(text: "\(n) 个", active: store.newQty == n)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("复习范围")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(wn.pal.textDim)
                        HStack(spacing: 8) {
                            ForEach(ReviewScope.allCases) { s in
                                Button {
                                    store.setReviewScope(s)
                                } label: {
                                    WNPill(text: s.label, active: store.reviewScope == s)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text("设置会记住，下次沿用")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                        .padding(.top, 2)
                }
                .padding(20)
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
