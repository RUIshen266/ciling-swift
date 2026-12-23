import SwiftUI

@main
struct WordNeighborApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .task { await store.bootstrap() }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        Task {
                            await store.flushPending()
                            await store.refreshReviewStats()
                            await store.refreshMe()
                        }
                    }
                }
        }
    }
}

// MARK: - 根视图（3 个 Tab + 全局浮层）

struct RootView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var systemScheme

    private var effectiveScheme: ColorScheme {
        switch store.themeMode {
        case "dark": return .dark
        case "light": return .light
        default: return systemScheme
        }
    }

    private var theme: WNTheme {
        effectiveScheme == .dark
            ? WNTheme(isDark: true, pal: .dark)
            : WNTheme(isDark: false, pal: .light)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: theme.isDark)
                .ignoresSafeArea()

            Group {
                switch store.tab {
                case .study: StudyHomeView()
                case .cards: CardsHomeView()
                case .mine: MineView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 搜索层：盖在 Tab 之上的全屏覆盖层（非 Modal），详情 / 编辑仍可正常从根层弹出
            if store.showSearch {
                SearchView()
                    .environment(\.wn, theme)
                    .transition(.opacity)
                    .zIndex(20)
            }

            tabBar
        }
        .environment(\.wn, theme)
        .preferredColorScheme(store.themeMode == "system" ? nil : (store.themeMode == "dark" ? .dark : .light))
        .overlay(alignment: .top) {
            WNToastView(message: store.toastMessage)
                .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
                .allowsHitTesting(false)
        }
        .sheet(isPresented: $store.showAuth) {
            AuthView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .fullScreenCover(item: $store.reviewRoute) { route in
            ReviewView(route: route)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .fullScreenCover(item: $store.formRoute) { route in
            CreateCardView(route: route)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .fullScreenCover(item: $store.previewCard) { card in
            CardDetailView(cardId: card.id, initialCard: card)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .fullScreenCover(isPresented: $store.showRanking) {
            RankingView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .fullScreenCover(isPresented: $store.showGame) {
            GameView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showLearningStats) {
            LearningStatsView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showFeedback) {
            FeedbackView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showAccount) {
            AccountView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showAppearance) {
            ThemePickerView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showBackground) {
            BackgroundPickerView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(isPresented: $store.showSettings) {
            SettingsView()
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(item: $store.shareCard) { card in
            ShareSheetView(card: card)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(item: $store.reportTarget) { card in
            ReportSheetView(card: card)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .sheet(item: $store.updateInfo) { info in
            UpdateSheetView(info: info)
                .environmentObject(store)
                .environment(\.wn, theme)
        }
        .alert("删除卡片", isPresented: Binding(
            get: { store.deleteTarget != nil },
            set: { if !$0 { store.deleteTarget = nil } }
        )) {
            Button("取消", role: .cancel) { store.deleteTarget = nil }
            Button("删除", role: .destructive) {
                Task { await store.confirmDelete() }
            }
        } message: {
            Text("确定要删除这张卡片吗？删除后无法恢复。")
        }
    }

    // MARK: 底部悬浮 Tab 栏

    private var tabBar: some View {
        HStack(spacing: 4) {
            tabButton(.study, icon: "book.fill", title: "学习")
            tabButton(.cards, icon: "rectangle.stack.fill", title: "卡片")
            tabButton(.mine, icon: "person.fill", title: "我的")
        }
        .padding(5)
        .background(
            Capsule()
                .fill(theme.pal.cardSurface.opacity(theme.isDark ? 0.96 : 0.88))
        )
        .overlay(Capsule().strokeBorder(theme.pal.cardBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(theme.isDark ? 0.45 : 0.14), radius: 18, y: 8)
        .padding(.horizontal, 46)
        .padding(.bottom, 4)
    }

    private func tabButton(_ tab: WNTab, icon: String, title: String) -> some View {
        let active = store.tab == tab
        return Button {
            WNHaptic.select()
            withAnimation(.easeInOut(duration: 0.18)) { store.tab = tab }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: active ? .semibold : .medium))
            }
            .foregroundStyle(active ? theme.pal.accent : theme.pal.tabDim)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                Capsule().fill(active ? theme.pal.accentSoft : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}
