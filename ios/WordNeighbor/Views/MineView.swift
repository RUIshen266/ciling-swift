import SwiftUI

struct MineView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("我的")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                    .padding(.top, 8)

                profileCard
                statsCard
                quickActions
                moreGroup
                if store.isLoggedIn {
                    logoutButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .refreshable {
            await store.refreshMe()
            await store.refreshReviewStats()
        }
    }

    // MARK: 资料卡

    private var profileCard: some View {
        Button {
            WNHaptic.tap()
            if store.isLoggedIn { store.showAccount = true } else { store.showAuth = true }
        } label: {
            HStack(spacing: 14) {
                WNAvatar(url: resolveAvatar(store.user?.avatar),
                         name: store.user?.display ?? "词",
                         size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.isLoggedIn ? (store.user?.display ?? "词邻用户") : "未登录")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                        .lineLimit(1)
                    if store.isLoggedIn, let sig = store.user?.signature, !sig.isEmpty {
                        Text(sig)
                            .font(.system(size: 12.5))
                            .foregroundStyle(wn.pal.textDim)
                            .lineLimit(1)
                    } else if store.isLoggedIn {
                        Text(store.user?.email ?? "")
                            .font(.system(size: 12.5))
                            .foregroundStyle(wn.pal.textDim)
                            .lineLimit(1)
                    } else {
                        Text("登录后同步卡片、收藏与复习进度")
                            .font(.system(size: 12.5))
                            .foregroundStyle(wn.pal.textDim)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if store.isLoggedIn {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(wn.pal.textDim)
                } else {
                    Text("登录")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(wn.pal.accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(wn.pal.accentSoft))
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            .shadow(color: wn.pal.glassShadow, radius: 14, y: 6)
        }
        .buttonStyle(.plain)
    }

    // MARK: 数据

    private var statsCard: some View {
        HStack(spacing: 0) {
            statItem("\(store.stats.total)", "张上传")
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 26)
            statItem("\(store.stats.publicCount)", "张公开")
            Rectangle().fill(wn.pal.line).frame(width: 1, height: 26)
            statItem("\(store.stats.views)", "次浏览")
        }
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    private func statItem(_ value: String, _ label: String) -> some View {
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

    // MARK: 快捷入口

    private var quickActions: some View {
        HStack(spacing: 10) {
            quickCard(icon: "arrow.triangle.2.circlepath", title: "间隔复习",
                      sub: "\(store.reviewStats?.dueToday ?? 0) 张待复习") {
                WNHaptic.tap()
                store.startReview(mode: .review)
            }
            quickCard(icon: "square.stack.3d.up", title: "词邻辨析", sub: "易混词") {
                WNHaptic.tap()
                if store.requireLogin({ [weak store] in store?.showGame = true }) { return }
                store.showGame = true
            }
            quickCard(icon: "trophy", title: "排行榜", sub: "创作者 / 新晋") {
                WNHaptic.tap()
                store.showRanking = true
            }
        }
    }

    private func quickCard(icon: String, title: String, sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                Text(sub)
                    .font(.system(size: 11))
                    .foregroundStyle(wn.pal.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: 更多

    private var moreGroup: some View {
        VStack(spacing: 0) {
            row(icon: "chart.bar.xaxis", title: "学习数据") {
                store.showLearningStats = true
            }
            divider
            row(icon: "circle.lefthalf.filled", title: "外观", value: themeLabel) {
                store.showAppearance = true
            }
            divider
            row(icon: "photo.on.rectangle", title: "背景", value: wnBackgroundPreset(store.backgroundId).label) {
                store.showBackground = true
            }
            divider
            row(icon: "gearshape", title: "设置") {
                store.showSettings = true
            }
            divider
            row(icon: "bubble.left.and.bubble.right", title: "意见反馈") {
                if store.requireLogin({ [weak store] in store?.showFeedback = true }) { return }
                store.showFeedback = true
            }
            divider
            row(icon: "arrow.down.circle", title: "检查更新", value: "v\(WN_APP_VERSION)") {
                Task { await store.checkUpdate(manual: true) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    private var themeLabel: String {
        switch store.themeMode {
        case "dark": return "深色"
        case "system": return "跟随系统"
        default: return "浅色"
        }
    }

    private var divider: some View {
        Rectangle().fill(wn.pal.line).frame(height: 0.5).padding(.leading, 48)
    }

    private func row(icon: String, title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        Button {
            WNHaptic.tap()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(wn.pal.accent)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 15))
                    .foregroundStyle(wn.pal.text)
                Spacer()
                if let value {
                    Text(value)
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.textDim)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(wn.pal.textDim)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 退出登录

    private var logoutButton: some View {
        Button {
            WNHaptic.tap()
            store.logout()
        } label: {
            Text("退出登录")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(wn.pal.dangerText)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(wn.pal.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
