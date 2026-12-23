import SwiftUI
import UIKit
import UserNotifications

let WN_APP_VERSION = "1.0.1"

enum WNTab: String { case study, cards, mine }

struct FormRoute: Identifiable {
    let id = UUID()
    let card: WNCard?
}

struct ReviewRoute: Identifiable {
    let id = UUID()
    let mode: ReviewMode
}

enum SaveOutcome {
    case saved(downgraded: Bool)
    case queued
}

// MARK: - 离线队列模型

private struct PendingReview: Codable { let cardId: String; let grade: Int; let clientRef: String }
private struct PendingFavorite: Codable { let cardId: String; let value: Bool; let clientRef: String }
private struct PendingCreate: Codable { let clientRef: String; let payload: CardPayload }

struct FavoriteCache: Codable { var ids: [String]; var list: [WNCard] }

// MARK: - Store

@MainActor
final class Store: ObservableObject {
    // 认证
    @Published var token: String?
    @Published var user: WNUser?
    @Published var stats: WNStats = .zero
    @Published var showAuth = false
    @Published var authStep: AuthStep = .login
    @Published var authEmail = ""

    // 卡片数据
    @Published var cards: [WNCard] = []
    @Published var favCards: [WNCard] = []
    @Published var mineCards: [WNCard] = []
    @Published var favorites: [String] = []
    @Published var scope: CardScope = .publicCards
    @Published var typeFilter: CardTypeFilter = .all
    @Published var cardsLoading = false
    @Published var cardsError: String?

    // 复习
    @Published var reviewStats: ReviewStats?
    @Published var reviewScope: ReviewScope = .all
    @Published var revQty: Int = 10
    @Published var newQty: Int = 10
    @Published var streak: Int = 0

    // 偏好
    @Published var themeMode: String = "light"     // system | light | dark
    @Published var backgroundId: String = "graphite"
    @Published var highlightSame = true
    @Published var clipboardAutoOpen = true
    @Published var reminderEnabled = true

    // 导航 / 浮层
    @Published var tab: WNTab = .study
    @Published var reviewRoute: ReviewRoute?
    @Published var formRoute: FormRoute?
    @Published var previewCard: WNCard?
    @Published var showSearch = false
    @Published var showRanking = false
    @Published var showGame = false
    @Published var showLearningStats = false
    @Published var showFeedback = false
    @Published var showAccount = false      // 我的 → 账户/资料
    @Published var showAppearance = false   // 主题
    @Published var showBackground = false   // 背景
    @Published var showSettings = false     // 设置
    @Published var shareCard: WNCard?
    @Published var reportTarget: WNCard?
    @Published var deleteTarget: WNCard?
    @Published var updateInfo: AppUpdateInfo?
    @Published var toastMessage: String?

    let api = APIClient.shared

    private var pendingAfterLogin: (() -> Void)?
    private var toastTask: Task<Void, Never>?
    private var cardsRequestSeq = 0
    private var bootstrapped = false

    var isLoggedIn: Bool { token != nil && user != nil }

    init() {
        let d = UserDefaults.standard
        token = KeychainStore.string(key: KeychainStore.Key.token)
        themeMode = d.string(forKey: "wn_theme_mode") ?? "light"
        backgroundId = wnBackgroundPreset(d.string(forKey: "wn_background_id")).id
        if d.object(forKey: "wn_highlight_same") != nil { highlightSame = d.bool(forKey: "wn_highlight_same") }
        if d.object(forKey: "wn_clipboard_auto_open") != nil { clipboardAutoOpen = d.bool(forKey: "wn_clipboard_auto_open") }
        if d.object(forKey: "wn_review_reminder") != nil { reminderEnabled = d.bool(forKey: "wn_review_reminder") }
        revQty = d.object(forKey: "wn_study_rev_qty") != nil ? d.integer(forKey: "wn_study_rev_qty") : 10
        newQty = d.object(forKey: "wn_study_new_qty") != nil ? d.integer(forKey: "wn_study_new_qty") : 10
        if let rawScope = d.string(forKey: "wn_study_scope"), let s = ReviewScope(rawValue: rawScope) { reviewScope = s }

        api.tokenProvider = { KeychainStore.string(key: KeychainStore.Key.token) }
        api.onUnauthorized = { [weak self] in
            Task { @MainActor in self?.handleUnauthorized() }
        }
        refreshStreak()
    }

    // MARK: 启动

    func bootstrap() async {
        guard !bootstrapped else { return }
        bootstrapped = true

        let cardsTask = Task { await loadCards(showLoading: true) }

        if token != nil {
            do {
                let me = try await api.me()
                user = me.user
                stats = me.stats ?? .zero
            } catch let err as APIError where err.code == 401 {
                // 已由 onUnauthorized 清理
            } catch {
                // 离线 / 超时：保留登录态
            }
            if isLoggedIn {
                await refreshFavorites()
                await loadMineCards()
                await refreshReviewStats()
            }
        }
        await cardsTask.value
        await flushPending()
        refreshStreak()
        scheduleReminderIfNeeded()
    }

    private func handleUnauthorized() {
        guard token != nil else { return }
        KeychainStore.remove(key: KeychainStore.Key.token)
        token = nil
        user = nil
        stats = .zero
        favorites = []
        favCards = []
        mineCards = []
        reviewStats = nil
        if scope == .mine { scope = .publicCards }
        showAuth = true
        toast("登录已过期，请重新登录")
    }

    // MARK: 认证

    func applyAuth(_ res: AuthResponse) {
        guard let newToken = res.token, let newUser = res.user else { return }
        try? KeychainStore.set(newToken, key: KeychainStore.Key.token)
        token = newToken
        user = newUser
        stats = res.stats ?? .zero
        showAuth = false
        Task {
            await refreshFavorites()
            await loadMineCards()
            await refreshReviewStats()
            await loadCards()
            resumePending()
        }
    }

    func login(email: String, password: String) async throws {
        let res = try await api.login(email: email.trimmingCharacters(in: .whitespaces).lowercased(), password: password)
        applyAuth(res)
    }

    func register(email: String, password: String, displayName: String?) async throws -> RegisterResponse {
        let res = try await api.register(email: email.trimmingCharacters(in: .whitespaces).lowercased(),
                                         password: password, displayName: displayName)
        authEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
        authStep = .code
        return res
    }

    func verifyCode(email: String, code: String) async throws {
        let res = try await api.verifyCode(email: email.trimmingCharacters(in: .whitespaces).lowercased(),
                                           code: code.trimmingCharacters(in: .whitespaces))
        applyAuth(res)
    }

    func resend(email: String) async throws {
        _ = try await api.resend(email: email.trimmingCharacters(in: .whitespaces).lowercased())
        toast("验证码已重发")
    }

    func forgotPassword(email: String) async throws {
        let res = try await api.forgotPassword(email: email.trimmingCharacters(in: .whitespaces).lowercased())
        if res.emailError == true { throw APIError(code: 400, message: res.emailMessage ?? "邮件发送失败，请稍后再试") }
        authEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
        authStep = .forgotCode
    }

    func resetPassword(email: String, code: String, password: String) async throws {
        let res = try await api.resetPassword(email: email.trimmingCharacters(in: .whitespaces).lowercased(),
                                              code: code.trimmingCharacters(in: .whitespaces), password: password)
        applyAuth(res)
    }

    func logout() {
        KeychainStore.remove(key: KeychainStore.Key.token)
        token = nil
        user = nil
        stats = .zero
        favorites = []
        favCards = []
        mineCards = []
        reviewStats = nil
        if scope == .mine { scope = .publicCards; Task { await loadCards() } }
        cancelReminder()
        toast("已退出登录")
    }

    @discardableResult
    func requireLogin(_ action: @escaping () -> Void) -> Bool {
        guard !isLoggedIn else { return false }
        pendingAfterLogin = action
        showAuth = true
        toast("请先登录后再继续")
        return true
    }

    private func resumePending() {
        guard let action = pendingAfterLogin else { return }
        pendingAfterLogin = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            action()
        }
    }

    // MARK: 卡片

    private func cacheKey(_ scope: CardScope, _ type: CardTypeFilter) -> String {
        "wn_cards_cache_\(scope.rawValue)_\(type == .all ? "all" : type.rawValue)"
    }

    private func cachedCards(_ scope: CardScope, _ type: CardTypeFilter) -> [WNCard] {
        let key = cacheKey(scope, type)
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([WNCard].self, from: data), !list.isEmpty {
            return list
        }
        return []
    }

    private func saveCardsCache(_ scope: CardScope, _ type: CardTypeFilter, _ list: [WNCard]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: cacheKey(scope, type))
        }
    }

    func loadCards(showLoading: Bool = false) async {
        let targetScope = scope
        let targetType: CardTypeFilter = targetScope == .publicCards ? typeFilter : .all
        cardsRequestSeq += 1
        let seq = cardsRequestSeq
        if showLoading && cards.isEmpty {
            cardsLoading = true
            cardsError = nil
        }
        if cards.isEmpty {
            let cached = cachedCards(targetScope, targetType)
            if !cached.isEmpty { cards = cached }
        }
        do {
            let list = try await api.cards(scope: targetScope, type: targetType)
            saveCardsCache(targetScope, targetType, list)
            guard seq == cardsRequestSeq, scope == targetScope,
                  targetScope != .publicCards || typeFilter == targetType else {
                cardsLoading = false
                return
            }
            cards = list
            cardsError = nil
        } catch {
            guard seq == cardsRequestSeq else { return }
            if cards.isEmpty {
                let cached = cachedCards(targetScope, targetType)
                if !cached.isEmpty {
                    cards = cached
                } else {
                    cardsError = error.localizedDescription
                }
            }
        }
        cardsLoading = false
    }

    func retryLoadCards() {
        cardsError = nil
        cardsLoading = true
        Task { await loadCards() }
    }

    func setScope(_ new: CardScope) {
        guard new != scope else { return }
        if new == .mine && requireLogin({ [weak self] in self?.setScope(.mine) }) { return }
        scope = new
        let type: CardTypeFilter = new == .publicCards ? typeFilter : .all
        cards = cachedCards(new, type)
        Task { await loadCards() }
    }

    func setType(_ new: CardTypeFilter) {
        guard new != typeFilter else { return }
        typeFilter = new
        if scope == .publicCards {
            cards = cachedCards(.publicCards, new)
            Task { await loadCards() }
        }
        // 我的 / 收藏范围不按类型过滤
    }

    private func saveFavCache() {
        if let data = try? JSONEncoder().encode(FavoriteCache(ids: favorites, list: favCards)) {
            UserDefaults.standard.set(data, forKey: "wn_favorites_cache")
        }
    }

    private func loadFavCache() {
        if let data = UserDefaults.standard.data(forKey: "wn_favorites_cache"),
           let cached = try? JSONDecoder().decode(FavoriteCache.self, from: data) {
            favorites = cached.ids
            favCards = cached.list
        }
    }

    func refreshFavorites() async {
        guard token != nil else {
            favorites = []
            favCards = []
            return
        }
        do {
            favorites = try await api.favorites()
            favCards = try await api.cards(scope: .favorites)
            saveFavCache()
        } catch {
            loadFavCache()
        }
    }

    func loadMineCards() async {
        guard token != nil else {
            mineCards = []
            return
        }
        do {
            mineCards = try await api.cards(scope: .mine)
            if let data = try? JSONEncoder().encode(mineCards) {
                UserDefaults.standard.set(data, forKey: "wn_mine_cache")
            }
        } catch {
            if let data = UserDefaults.standard.data(forKey: "wn_mine_cache"),
               let cached = try? JSONDecoder().decode([WNCard].self, from: data) {
                mineCards = cached
            }
        }
    }

    func toggleFavorite(_ card: WNCard) async {
        if requireLogin({ [weak self] in Task { await self?.toggleFavorite(card) } }) { return }
        let wasFav = favorites.contains(card.id)
        let willFav = !wasFav

        // 乐观更新
        if willFav {
            if !favorites.contains(card.id) { favorites.append(card.id) }
            if !favCards.contains(where: { $0.id == card.id }) { favCards.insert(card, at: 0) }
        } else {
            favorites.removeAll { $0 == card.id }
            favCards.removeAll { $0.id == card.id }
        }
        saveFavCache()

        do {
            let res = try await api.toggleFavorite(id: card.id)
            if let serverIds = res.ids {
                if willFav && !serverIds.contains(card.id) {
                    // 服务端未真正收藏 → 回滚
                    favorites.removeAll { $0 == card.id }
                    favCards.removeAll { $0.id == card.id }
                    saveFavCache()
                    toast("收藏失败，请重试")
                    return
                }
                if !willFav && serverIds.contains(card.id) {
                    if !favorites.contains(card.id) { favorites.append(card.id) }
                    if !favCards.contains(where: { $0.id == card.id }) { favCards.insert(card, at: 0) }
                    saveFavCache()
                    toast("取消收藏失败，请重试")
                    return
                }
            }
            // 以本地乐观态为准
            if previewCard?.id == card.id { previewCard?.isPublic = card.isPublic }
        } catch let err as APIError where err.isNetwork {
            enqueueFavorite(cardId: card.id, value: willFav)
            toast(willFav ? "已离线收藏，联网后自动同步" : "已离线取消，联网后自动同步")
        } catch {
            // 业务错误：回滚
            if wasFav {
                if !favorites.contains(card.id) { favorites.append(card.id) }
                if !favCards.contains(where: { $0.id == card.id }) { favCards.insert(card, at: 0) }
            } else {
                favorites.removeAll { $0 == card.id }
                favCards.removeAll { $0.id == card.id }
            }
            saveFavCache()
            toast(willFav ? "收藏失败，请重试" : "取消收藏失败，请重试")
        }
    }

    func isFavorited(_ card: WNCard) -> Bool {
        favorites.contains(card.id)
    }

    // MARK: 创建 / 编辑 / 删除 / 公开

    func openForm(_ card: WNCard? = nil) {
        if requireLogin({ [weak self] in self?.openForm(card) }) { return }
        showSearch = false
        previewCard = nil
        formRoute = FormRoute(card: card)
    }

    func saveCard(_ payload: CardPayload, editingId: String?) async throws -> SaveOutcome {
        do {
            let res: CardMutationResponse
            if let eid = editingId {
                res = try await api.updateCard(id: eid, payload: payload)
            } else {
                res = try await api.createCard(payload)
            }
            if let st = res.stats { stats = st }
            await loadCards()
            await loadMineCards()
            await refreshFavorites()
            formRoute = nil
            toast(editingId == nil ? "卡片已创建" : "卡片已更新")
            return .saved(downgraded: res.downgradedPublic == true)
        } catch let err as APIError where err.isNetwork && editingId == nil {
            let clientRef = UUID().uuidString
            var p = payload
            p.clientRef = clientRef
            enqueueCreate(clientRef: clientRef, payload: p)
            formRoute = nil
            return .queued
        } catch {
            toast(error.localizedDescription)
            throw error
        }
    }

    func setPublic(_ card: WNCard, value: Bool) async {
        var payload = card.payload
        payload.isPublic = value
        do {
            let res = try await api.updateCard(id: card.id, payload: payload)
            if let st = res.stats { stats = st }
            func patch(_ list: inout [WNCard]) {
                if let i = list.firstIndex(where: { $0.id == card.id }) { list[i].isPublic = value }
            }
            patch(&cards); patch(&mineCards); patch(&favCards)
            if previewCard?.id == card.id { previewCard?.isPublic = value }
            toast(value ? "已公开到公共区" : "已设为仅自己可见")
            if scope == .publicCards && !value { await loadCards() }
        } catch {
            toast(error.localizedDescription)
        }
    }

    func requestDelete(_ card: WNCard) {
        deleteTarget = card
    }

    func confirmDelete() async {
        guard let card = deleteTarget else { return }
        deleteTarget = nil
        do {
            let res = try await api.deleteCard(id: card.id)
            if let st = res.stats { stats = st }
            if previewCard?.id == card.id { previewCard = nil }
            cards.removeAll { $0.id == card.id }
            mineCards.removeAll { $0.id == card.id }
            if favorites.contains(card.id) {
                favorites.removeAll { $0 == card.id }
                favCards.removeAll { $0.id == card.id }
                saveFavCache()
            }
            toast("已删除")
            await loadCards()
            await loadMineCards()
        } catch {
            toast(error.localizedDescription)
        }
    }

    // MARK: 学习 / 复习

    func refreshReviewStats() async {
        guard isLoggedIn else { return }
        do {
            reviewStats = try await api.reviewStats()
            scheduleReminderIfNeeded()
        } catch { /* 忽略：下次进入再试 */ }
    }

    func startReview(mode: ReviewMode) {
        reviewRoute = ReviewRoute(mode: mode)
    }

    func setRevQty(_ v: Int) {
        revQty = v
        UserDefaults.standard.set(v, forKey: "wn_study_rev_qty")
    }
    func setNewQty(_ v: Int) {
        newQty = v
        UserDefaults.standard.set(v, forKey: "wn_study_new_qty")
    }
    func setReviewScope(_ s: ReviewScope) {
        reviewScope = s
        UserDefaults.standard.set(s.rawValue, forKey: "wn_study_scope")
    }

    func submitReview(cardId: String, grade: Int, isNew: Bool) {
        enqueueReview(cardId: cardId, grade: grade)
        if var st = reviewStats {
            st.reviewsToday += 1
            if isNew {
                st.newCount = max(0, st.newCount - 1)
                st.totalStudied += 1
                st.learning += 1
            } else {
                st.dueToday = max(0, st.dueToday - 1)
            }
            reviewStats = st
        }
        markStudiedToday()
        Task {
            await flushPending()
            await refreshReviewStats()
        }
    }

    func enrollReview(cardId: String, enrolled: Bool) async {
        do {
            _ = try await api.reviewEnroll(cardId: cardId, enrolled: enrolled)
            toast(enrolled ? "已加入复习" : "已移出复习")
            await refreshReviewStats()
        } catch {
            toast(error.localizedDescription)
        }
    }

    // MARK: 连续打卡

    private var studyDaysKey = "wn_study_days_v1"

    private func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }

    func markStudiedToday() {
        var days = UserDefaults.standard.stringArray(forKey: studyDaysKey) ?? []
        let today = dayKey(Date())
        if !days.contains(today) {
            days.append(today)
            days.sort()
            if days.count > 400 { days.removeFirst(days.count - 400) }
            UserDefaults.standard.set(days, forKey: studyDaysKey)
        }
        computeStreak()
    }

    func refreshStreak() {
        computeStreak()
    }

    private func computeStreak() {
        let days = Set(UserDefaults.standard.stringArray(forKey: studyDaysKey) ?? [])
        guard !days.isEmpty else { streak = 0; return }
        var cursor = Date()
        if !days.contains(dayKey(cursor)) {
            cursor = Calendar.current.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        var count = 0
        while days.contains(dayKey(cursor)) {
            count += 1
            guard let prev = Calendar.current.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        streak = count
    }

    // MARK: 偏好

    func setThemeMode(_ mode: String) {
        themeMode = mode
        UserDefaults.standard.set(mode, forKey: "wn_theme_mode")
        WNHaptic.select()
    }

    func setBackground(_ id: String) {
        backgroundId = wnBackgroundPreset(id).id
        UserDefaults.standard.set(backgroundId, forKey: "wn_background_id")
        WNHaptic.select()
    }

    func setHighlightSame(_ value: Bool) {
        highlightSame = value
        UserDefaults.standard.set(value, forKey: "wn_highlight_same")
    }

    func setClipboardAutoOpen(_ value: Bool) {
        clipboardAutoOpen = value
        UserDefaults.standard.set(value, forKey: "wn_clipboard_auto_open")
    }

    func setReminderEnabled(_ value: Bool) async {
        if value {
            let ok = await requestNotificationPermission()
            if !ok {
                reminderEnabled = false
                UserDefaults.standard.set(false, forKey: "wn_review_reminder")
                cancelReminder()
                toast("未获得通知权限，可在系统设置里允许「词邻」发送通知")
                return
            }
        }
        reminderEnabled = value
        UserDefaults.standard.set(value, forKey: "wn_review_reminder")
        if value {
            scheduleReminderIfNeeded()
            toast("已开启复习提醒（每天 20:00，有待复习时提醒）")
        } else {
            cancelReminder()
            toast("已关闭复习提醒")
        }
    }

    private func requestNotificationPermission() async -> Bool {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                cont.resume(returning: granted)
            }
        }
    }

    func scheduleReminderIfNeeded() {
        guard reminderEnabled else { return }
        let due = reviewStats?.dueToday ?? 0
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["wn_review_reminder"])
        guard due > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "词邻 · 今日复习"
        content.body = "还有 \(due) 张卡片等你复习，几分钟就能巩固记忆。"
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 20
        comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        center.add(UNNotificationRequest(identifier: "wn_review_reminder", content: content, trigger: trigger))
    }

    func cancelReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["wn_review_reminder"])
    }

    // MARK: 离线队列

    private let pendingReviewsKey = "wn_pending_reviews_v1"
    private let pendingFavoritesKey = "wn_pending_favorites_v1"
    private let pendingCreatesKey = "wn_pending_creates_v1"

    private func loadQueue<T: Decodable>(_ type: T.Type, key: String) -> [T] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let arr = try? JSONDecoder().decode([T].self, from: data) else { return [] }
        return arr
    }

    private func saveQueue<T: Encodable>(_ arr: [T], key: String) {
        if let data = try? JSONEncoder().encode(arr) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private func enqueueReview(cardId: String, grade: Int) {
        var q = loadQueue(PendingReview.self, key: pendingReviewsKey)
        q.append(PendingReview(cardId: cardId, grade: grade, clientRef: UUID().uuidString))
        saveQueue(q, key: pendingReviewsKey)
    }

    private func enqueueFavorite(cardId: String, value: Bool) {
        var q = loadQueue(PendingFavorite.self, key: pendingFavoritesKey)
        q.removeAll { $0.cardId == cardId }
        q.append(PendingFavorite(cardId: cardId, value: value, clientRef: UUID().uuidString))
        saveQueue(q, key: pendingFavoritesKey)
    }

    private func enqueueCreate(clientRef: String, payload: CardPayload) {
        var q = loadQueue(PendingCreate.self, key: pendingCreatesKey)
        q.append(PendingCreate(clientRef: clientRef, payload: payload))
        saveQueue(q, key: pendingCreatesKey)
    }

    func flushPending() async {
        guard token != nil else { return }

        // 1) 复习评分
        let reviews = loadQueue(PendingReview.self, key: pendingReviewsKey)
        if !reviews.isEmpty {
            var remain: [PendingReview] = []
            var blocked = false
            for item in reviews {
                if blocked { remain.append(item); continue }
                do {
                    try await api.reviewSubmit(cardId: item.cardId, grade: item.grade, clientRef: item.clientRef)
                } catch let err as APIError where err.isNetwork {
                    remain.append(item); blocked = true
                } catch {
                    // 业务错误（卡片已删除等）：丢弃，避免死循环
                }
            }
            saveQueue(remain, key: pendingReviewsKey)
        }

        // 2) 收藏目标态
        let favs = loadQueue(PendingFavorite.self, key: pendingFavoritesKey)
        if !favs.isEmpty {
            var remain: [PendingFavorite] = []
            var blocked = false
            for item in favs {
                if blocked { remain.append(item); continue }
                do {
                    _ = try await api.setFavorite(id: item.cardId, value: item.value)
                } catch let err as APIError where err.isNetwork {
                    remain.append(item); blocked = true
                } catch {
                    // 业务错误：丢弃
                }
            }
            saveQueue(remain, key: pendingFavoritesKey)
        }

        // 3) 离线建卡
        let creates = loadQueue(PendingCreate.self, key: pendingCreatesKey)
        if !creates.isEmpty {
            var remain: [PendingCreate] = []
            var blocked = false
            for item in creates {
                if blocked { remain.append(item); continue }
                do {
                    _ = try await api.createCard(item.payload)
                } catch let err as APIError where err.isNetwork {
                    remain.append(item); blocked = true
                } catch {
                    // 业务错误：丢弃
                }
            }
            saveQueue(remain, key: pendingCreatesKey)
        }
    }

    // MARK: 更新检测

    func checkUpdate(manual: Bool = false) async {
        do {
            guard let info = try await api.appUpdate() else {
                if manual { toast("暂无可用更新") }
                return
            }
            if compareVersion(info.version, WN_APP_VERSION) <= 0 {
                if manual { toast("已是最新版本 (v\(WN_APP_VERSION))") }
                return
            }
            updateInfo = info
        } catch {
            if manual { toast("检查更新失败，请稍后重试") }
        }
    }

    // MARK: 账号

    func updateName(_ name: String) async throws {
        let trimmed = String(name.trimmingCharacters(in: .whitespaces).prefix(30))
        guard !trimmed.isEmpty else { toast("昵称不能为空"); return }
        do {
            let res = try await api.updateName(trimmed)
            if let u = res.user, var cur = user {
                cur.displayName = u.displayName ?? trimmed
                user = cur
            } else if var cur = user {
                cur.displayName = trimmed
                user = cur
            }
            toast("昵称已更新")
        } catch {
            toast(error.localizedDescription)
            throw error
        }
    }

    func updateSignature(_ signature: String) async throws {
        let trimmed = String(signature.trimmingCharacters(in: .whitespaces).prefix(60))
        do {
            let res = try await api.updateSignature(trimmed)
            if var cur = user {
                cur.signature = res.user?.signature ?? trimmed
                user = cur
            }
            toast("签名已更新")
        } catch {
            toast(error.localizedDescription)
            throw error
        }
    }

    func uploadAvatar(dataUrl: String) async throws {
        do {
            let res = try await api.uploadAvatar(dataUrl)
            if let u = res.user { user = u }
            toast("头像已更新")
        } catch {
            toast(error.localizedDescription)
            throw error
        }
    }

    func refreshMe() async {
        guard token != nil else { return }
        if let me = try? await api.me() {
            if let u = me.user { user = u }
            if let st = me.stats { stats = st }
        }
    }

    // MARK: 分享 / 举报 / 卡片详情

    func openCardDetail(_ card: WNCard) {
        previewCard = card
    }

    func openShare(_ card: WNCard) {
        if requireLogin({ [weak self] in self?.openShare(card) }) { return }
        shareCard = card
    }

    func openReport(_ card: WNCard) {
        if requireLogin({ [weak self] in self?.openReport(card) }) { return }
        reportTarget = card
    }

    // MARK: Toast

    func toast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            self.toastMessage = nil
        }
    }
}

// MARK: - 版本比较

func compareVersion(_ a: String, _ b: String) -> Int {
    let pa = a.split(separator: ".").map { Int($0) ?? 0 }
    let pb = b.split(separator: ".").map { Int($0) ?? 0 }
    let n = max(pa.count, pb.count)
    for i in 0..<n {
        let x = i < pa.count ? pa[i] : 0
        let y = i < pb.count ? pb[i] : 0
        if x != y { return x < y ? -1 : 1 }
    }
    return 0
}
