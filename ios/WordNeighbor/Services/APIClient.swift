import Foundation

// MARK: - 错误

struct APIError: LocalizedError {
    let code: Int      // 0 = 网络错误 / 超时；其它为 HTTP 状态码
    let message: String

    var errorDescription: String? { message }

    static let offline = APIError(code: 0, message: "网络不可用，请稍后再试")
    static let timeout = APIError(code: 0, message: "请求超时，请稍后再试")
    static let unauthorized = APIError(code: 401, message: "登录已过期，请重新登录")
    static let rateLimited = APIError(code: 429, message: "操作太频繁，请稍后再试")

    var isNetwork: Bool { code == 0 }
}

private struct ServerErrorBody: Decodable {
    let error: String?
    let message: String?
}

// MARK: - 网络层
// 只认 https://ciling.icu；写接口注入 X-Auth-Token（不要用 Authorization）。

final class APIClient {
    static let shared = APIClient()

    let baseURL = "https://ciling.icu"
    var tokenProvider: () -> String? = { nil }
    /// 收到 401 时的统一回调（清 Token + 弹登录）
    var onUnauthorized: (() -> Void)?

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 30
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.httpAdditionalHeaders = ["Accept": "application/json"]
        return URLSession(configuration: cfg)
    }()

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private func raw(_ method: String,
                     _ path: String,
                     query: [String: String] = [:],
                     body: Data? = nil,
                     auth: Bool = true) async throws -> Data {
        var comps = URLComponents(string: baseURL + path)
        if !query.isEmpty {
            comps?.queryItems = query.filter { !$0.value.isEmpty }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps?.url else { throw APIError(code: 0, message: "无效的请求地址") }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("WordNeighbor/iOS", forHTTPHeaderField: "User-Agent")
        if auth, let token = tokenProvider(), !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Auth-Token")
        }
        req.httpBody = body

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let error as URLError {
            if error.code == .timedOut { throw APIError.timeout }
            throw APIError(code: 0, message: "网络连接失败，请检查网络")
        } catch {
            throw APIError(code: 0, message: "网络连接失败，请检查网络")
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError(code: 0, message: "服务器响应异常")
        }
        if http.statusCode == 401 {
            let cb = onUnauthorized
            DispatchQueue.main.async { cb?() }
            throw APIError.unauthorized
        }
        if http.statusCode == 429 { throw APIError.rateLimited }
        guard (200..<300).contains(http.statusCode) else {
            let server = try? decoder.decode(ServerErrorBody.self, from: data)
            let msg = server?.error ?? server?.message ?? "请求失败 (\(http.statusCode))"
            throw APIError(code: http.statusCode, message: msg)
        }
        return data.isEmpty ? Data("{}".utf8) : data
    }

    private func decode<R: Decodable>(_ type: R.Type, from data: Data) throws -> R {
        do { return try decoder.decode(type, from: data) }
        catch { throw APIError(code: 0, message: "数据解析失败") }
    }

    func get<R: Decodable>(_ path: String, query: [String: String] = [:], auth: Bool = false) async throws -> R {
        try decode(R.self, from: try await raw("GET", path, query: query, auth: auth))
    }

    func send<B: Encodable, R: Decodable>(_ path: String, method: String, body: B, auth: Bool = true) async throws -> R {
        let data = try encoder.encode(body)
        return try decode(R.self, from: try await raw(method, path, body: data, auth: auth))
    }

    func send<R: Decodable>(_ path: String, method: String, query: [String: String] = [:], auth: Bool = true) async throws -> R {
        try decode(R.self, from: try await raw(method, path, query: query, auth: auth))
    }
}

// MARK: - 请求体

private struct LoginBody: Encodable { let email: String; let password: String }
private struct RegisterBody: Encodable { let email: String; let password: String; let displayName: String? }
private struct VerifyCodeBody: Encodable { let email: String; let code: String }
private struct EmailBody: Encodable { let email: String }
private struct ResetPasswordBody: Encodable { let email: String; let code: String; let password: String }
private struct FavoriteValueBody: Encodable { let value: Bool }
private struct NameBody: Encodable { let displayName: String }
private struct SignatureBody: Encodable { let signature: String }
private struct ReviewSubmitBody: Encodable { let grade: Int; let clientRef: String }
private struct ReviewEnrollBody: Encodable { let enrolled: Bool }
private struct FeedbackBody: Encodable { let type: String; let content: String; let contact: String; let images: [String] }
private struct ReportBody: Encodable { let reason: String }
private struct WordsCheckBody: Encodable { let words: [String]; let withMeaning: Bool }
private struct AvatarBody: Encodable { let dataUrl: String }

// MARK: - 接口

extension APIClient {
    // 认证
    func config() async throws -> ConfigResponse { try await get("/api/config", auth: false) }

    func login(email: String, password: String) async throws -> AuthResponse {
        try await send("/api/auth/login", method: "POST", body: LoginBody(email: email, password: password), auth: false)
    }

    func register(email: String, password: String, displayName: String?) async throws -> RegisterResponse {
        try await send("/api/auth/register", method: "POST",
                       body: RegisterBody(email: email, password: password, displayName: displayName), auth: false)
    }

    func verifyCode(email: String, code: String) async throws -> AuthResponse {
        try await send("/api/auth/verify-code", method: "POST", body: VerifyCodeBody(email: email, code: code), auth: false)
    }

    func resend(email: String) async throws -> OkResponse {
        try await send("/api/auth/resend", method: "POST", body: EmailBody(email: email), auth: false)
    }

    func forgotPassword(email: String) async throws -> RegisterResponse {
        try await send("/api/auth/forgot-password", method: "POST", body: EmailBody(email: email), auth: false)
    }

    func resetPassword(email: String, code: String, password: String) async throws -> AuthResponse {
        try await send("/api/auth/reset-password", method: "POST",
                       body: ResetPasswordBody(email: email, code: code, password: password), auth: false)
    }

    func me() async throws -> MeResponse { try await get("/api/me", auth: true) }

    // 账号
    func updateName(_ name: String) async throws -> AccountUserResponse {
        try await send("/api/account/name", method: "POST", body: NameBody(displayName: name), auth: true)
    }

    func updateSignature(_ signature: String) async throws -> AccountUserResponse {
        try await send("/api/account/signature", method: "POST", body: SignatureBody(signature: signature), auth: true)
    }

    func uploadAvatar(_ dataUrl: String) async throws -> AccountUserResponse {
        try await send("/api/account/avatar", method: "POST", body: AvatarBody(dataUrl: dataUrl), auth: true)
    }

    // 卡片
    func cards(scope: CardScope, type: CardTypeFilter = .all, q: String = "", author: String? = nil, authorName: String? = nil) async throws -> [WNCard] {
        var query: [String: String] = ["scope": scope.rawValue]
        if type != .all { query["type"] = type.rawValue }
        if !q.isEmpty { query["q"] = q }
        if let author, !author.isEmpty { query["author"] = author }
        if let authorName, !authorName.isEmpty { query["authorName"] = authorName }
        let res: CardsResponse = try await get("/api/cards", query: query, auth: true)
        return res.items ?? []
    }

    func search(q: String, scope: CardScope) async throws -> [WNCard] {
        let res: CardsResponse = try await get("/api/search", query: ["q": q, "scope": scope.rawValue], auth: true)
        return res.items ?? []
    }

    func cardDetail(id: String, auth: Bool = false) async throws -> WNCard? {
        let res: CardDetailResponse = try await get("/api/cards/\(id)", auth: auth)
        return res.item
    }

    func favorites() async throws -> [String] {
        let res: FavoritesResponse = try await get("/api/favorites", auth: true)
        return res.ids ?? []
    }

    func toggleFavorite(id: String) async throws -> FavoriteToggleResponse {
        try await send("/api/favorites/\(id)", method: "POST", auth: true)
    }

    func setFavorite(id: String, value: Bool) async throws -> FavoriteToggleResponse {
        try await send("/api/favorites/\(id)", method: "PUT", body: FavoriteValueBody(value: value), auth: true)
    }

    func createCard(_ payload: CardPayload) async throws -> CardMutationResponse {
        try await send("/api/cards", method: "POST", body: payload, auth: true)
    }

    func updateCard(id: String, payload: CardPayload) async throws -> CardMutationResponse {
        try await send("/api/cards/\(id)", method: "PUT", body: payload, auth: true)
    }

    func deleteCard(id: String) async throws -> OkResponse {
        try await send("/api/cards/\(id)", method: "DELETE", auth: true)
    }

    func markViewed(id: String) async throws -> ViewsResponse {
        try await send("/api/cards/\(id)/view", method: "POST", auth: false)
    }

    func checkWords(_ words: [String], withMeaning: Bool = true) async throws -> [WordCheckItem] {
        let res: WordCheckResult = try await send("/api/words/check", method: "POST",
                                                 body: WordsCheckBody(words: words, withMeaning: withMeaning), auth: true)
        return res.results ?? []
    }

    // 复习（SRS）
    func reviewNext(limit: Int = 20, scope: ReviewScope = .all, mode: ReviewMode = .review) async throws -> [ReviewItem] {
        var query: [String: String] = ["limit": String(limit), "scope": scope.rawValue]
        if mode == .newWords { query["mode"] = "new" }
        let res: ReviewNextResponse = try await get("/api/review/next", query: query, auth: true)
        return res.items ?? []
    }

    func reviewStats() async throws -> ReviewStats {
        let res: ReviewStatsResponse = try await get("/api/review/stats", auth: true)
        return ReviewStats(dueToday: res.dueToday ?? 0, dueTotal: res.dueTotal ?? 0, newCount: res.newCount ?? 0,
                           learning: res.learning ?? 0, mature: res.mature ?? 0,
                           totalStudied: res.totalStudied ?? 0, reviewsToday: res.reviewsToday ?? 0)
    }

    func reviewForecast(days: Int = 7) async throws -> [ForecastItem] {
        let res: ForecastResponse = try await get("/api/review/forecast", query: ["days": String(days)], auth: true)
        return res.items ?? []
    }

    func reviewSubmit(cardId: String, grade: Int, clientRef: String) async throws -> EmptyResponse {
        let _: EmptyResponse = try await send("/api/review/\(cardId)", method: "POST",
                                              body: ReviewSubmitBody(grade: grade, clientRef: clientRef), auth: true)
        return EmptyResponse()
    }

    func reviewEnroll(cardId: String, enrolled: Bool) async throws -> OkResponse {
        try await send("/api/review/enroll/\(cardId)", method: "POST", body: ReviewEnrollBody(enrolled: enrolled), auth: true)
    }

    // 排行榜（公开）
    func leaderboard(type: String, range: String) async throws -> [RankEntry] {
        let res: LeaderboardResponse = try await get("/api/leaderboard", query: ["type": type, "range": range], auth: false)
        return res.items ?? []
    }

    func publicCardsByAuthor(userId: String) async throws -> [WNCard] {
        try await cards(scope: .publicCards, author: userId)
    }

    func publicCardsByAuthorName(_ name: String) async throws -> [WNCard] {
        try await cards(scope: .publicCards, authorName: name)
    }

    // 分享 / 举报
    func getCardShare(id: String) async throws -> CardShareInfo {
        try await get("/api/cards/\(id)/share", auth: true)
    }

    func createCardShare(id: String) async throws -> CardShareResult {
        try await send("/api/cards/\(id)/share", method: "POST", auth: true)
    }

    func deleteCardShare(id: String) async throws -> OkResponse {
        try await send("/api/cards/\(id)/share", method: "DELETE", auth: true)
    }

    func shareCardDetail(token: String) async throws -> WNCard? {
        let res: CardDetailResponse = try await get("/api/share/\(token.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? token)", auth: false)
        return res.item
    }

    func reportCard(id: String, reason: String) async throws -> ReportResult {
        try await send("/api/cards/\(id)/report", method: "POST", body: ReportBody(reason: reason), auth: true)
    }

    // 反馈
    func feedback(type: String, content: String, contact: String, images: [String] = []) async throws -> FeedbackResponse {
        try await send("/api/feedback", method: "POST",
                       body: FeedbackBody(type: type, content: content, contact: contact, images: images), auth: true)
    }

    // 更新检测（公开）
    func appUpdate(platform: String = "ios") async throws -> AppUpdateInfo? {
        let info: AppUpdateInfo? = try? await get("/api/app/update", query: ["platform": platform], auth: false)
        guard let info, !info.version.isEmpty, !info.downloadUrl.isEmpty else { return nil }
        return info
    }

    // 随机背景
    func randomBackgroundURL() async throws -> URL? {
        let res: BackgroundRandomResponse = try await get("/api/backgrounds/random", auth: false)
        guard let raw = res.item?.url else { return nil }
        return URL(string: raw.hasPrefix("http") ? raw : baseURL + raw)
    }
}

struct EmptyResponse: Decodable {}
