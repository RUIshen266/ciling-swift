import Foundation

// MARK: - 基础模型（与 server.js 的 cardDto / publicUser / statsFor 对齐）

struct WordEntry: Codable, Equatable, Hashable, Identifiable {
    var word: String
    var meaning: String
    var id: String { word + "|" + meaning }

    init(word: String = "", meaning: String = "") {
        self.word = word
        self.meaning = meaning
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        word = try c.decodeIfPresent(String.self, forKey: .word) ?? ""
        meaning = try c.decodeIfPresent(String.self, forKey: .meaning) ?? ""
    }
}

struct WNCard: Codable, Equatable, Identifiable {
    var id: String
    var userId: String
    var type: String            // "look" | "meaning"
    var words: [WordEntry]
    var note: String
    var tip: String
    var isPublic: Bool
    var views: Int
    var author: String?
    var authorEmail: String?
    var authorAvatar: String?
    var authorSignature: String?
    var createdAt: String?
    var updatedAt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        userId = try c.decodeIfPresent(String.self, forKey: .userId) ?? ""
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "look"
        words = try c.decodeIfPresent([WordEntry].self, forKey: .words) ?? []
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        tip = try c.decodeIfPresent(String.self, forKey: .tip) ?? ""
        isPublic = try c.decodeIfPresent(Bool.self, forKey: .isPublic) ?? false
        views = try c.decodeIfPresent(Int.self, forKey: .views) ?? 0
        author = try c.decodeIfPresent(String.self, forKey: .author)
        authorEmail = try c.decodeIfPresent(String.self, forKey: .authorEmail)
        authorAvatar = try c.decodeIfPresent(String.self, forKey: .authorAvatar)
        authorSignature = try c.decodeIfPresent(String.self, forKey: .authorSignature)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    init(id: String = "", userId: String = "", type: String = "look", words: [WordEntry] = [],
         note: String = "", tip: String = "", isPublic: Bool = false, views: Int = 0,
         author: String? = nil, authorAvatar: String? = nil, authorSignature: String? = nil) {
        self.id = id; self.userId = userId; self.type = type; self.words = words
        self.note = note; self.tip = tip; self.isPublic = isPublic; self.views = views
        self.author = author; self.authorAvatar = authorAvatar; self.authorSignature = authorSignature
    }

    var typeLabelText: String { type == "meaning" ? "意思像" : "长得像" }

    var payload: CardPayload {
        CardPayload(type: type, words: words, note: note, tip: tip, isPublic: isPublic, clientRef: nil)
    }
}

struct CardPayload: Codable {
    var type: String
    var words: [WordEntry]
    var note: String
    var tip: String
    var isPublic: Bool
    var clientRef: String?
}

struct WNUser: Codable, Equatable, Identifiable {
    var id: String
    var email: String
    var displayName: String?
    var signature: String?
    var avatar: String?
    var role: String
    var emailVerified: Bool?
    var createdAt: String?
    var lastLoginAt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName)
        signature = try c.decodeIfPresent(String.self, forKey: .signature)
        avatar = try c.decodeIfPresent(String.self, forKey: .avatar)
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? "user"
        emailVerified = try c.decodeIfPresent(Bool.self, forKey: .emailVerified)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        lastLoginAt = try c.decodeIfPresent(String.self, forKey: .lastLoginAt)
    }

    init(id: String = "", email: String = "", displayName: String? = nil, signature: String? = nil,
         avatar: String? = nil, role: String = "user") {
        self.id = id; self.email = email; self.displayName = displayName; self.signature = signature
        self.avatar = avatar; self.role = role
    }

    var display: String {
        if let n = displayName, !n.isEmpty { return n }
        return email.split(separator: "@").first.map(String.init) ?? email
    }
    var initials: String { String(display.prefix(1)).uppercased() }
}

struct WNStats: Codable, Equatable {
    var total: Int
    var publicCount: Int
    var views: Int
    static let zero = WNStats(total: 0, publicCount: 0, views: 0)

    init(total: Int = 0, publicCount: Int = 0, views: Int = 0) {
        self.total = total; self.publicCount = publicCount; self.views = views
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        publicCount = try c.decodeIfPresent(Int.self, forKey: .publicCount) ?? 0
        views = try c.decodeIfPresent(Int.self, forKey: .views) ?? 0
    }
}

// MARK: - 响应

struct ConfigResponse: Decodable { let cloud: Bool?; let clientVersion: String? }

struct AuthResponse: Decodable {
    let token: String?
    let user: WNUser?
    let stats: WNStats?
}

struct RegisterResponse: Decodable {
    let needsVerification: Bool?
    let email: String?
    let emailError: Bool?
    let emailMessage: String?
}

struct MeResponse: Decodable { let user: WNUser?; let stats: WNStats? }

struct CardsResponse: Decodable { let items: [WNCard]?; let total: Int? }

struct CardDetailResponse: Decodable { let item: WNCard? }

struct FavoritesResponse: Decodable { let ids: [String]? }
struct FavoriteToggleResponse: Decodable { let favorited: Bool?; let ids: [String]? }
struct CardMutationResponse: Decodable {
    let item: WNCard?
    let stats: WNStats?
    let downgradedPublic: Bool?
}
struct OkResponse: Decodable { let ok: Bool?; let stats: WNStats? }
struct ViewsResponse: Decodable { let views: Int? }

struct AccountUserResponse: Decodable { let user: WNUser?; let stats: WNStats? }
struct BackgroundRandomResponse: Decodable {
    struct Item: Decodable { let id: String?; let name: String?; let url: String? }
    let item: Item?
}

// MARK: - 复习（SRS）

struct ReviewState: Codable, Equatable {
    var dueAt: String
    var interval: Int
    var reps: Int
    var ease: Double
    var lapses: Int
    var isNew: Bool

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dueAt = try c.decodeIfPresent(String.self, forKey: .dueAt) ?? ""
        interval = try c.decodeIfPresent(Int.self, forKey: .interval) ?? 0
        reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 0
        ease = try c.decodeIfPresent(Double.self, forKey: .ease) ?? 2.5
        lapses = try c.decodeIfPresent(Int.self, forKey: .lapses) ?? 0
        isNew = try c.decodeIfPresent(Bool.self, forKey: .isNew) ?? false
    }

    init(interval: Int = 0, reps: Int = 0, ease: Double = 2.5, lapses: Int = 0, isNew: Bool = true) {
        self.dueAt = ""; self.interval = interval; self.reps = reps
        self.ease = ease; self.lapses = lapses; self.isNew = isNew
    }
}

struct ReviewItem: Codable, Identifiable {
    var card: WNCard
    var review: ReviewState
    var id: String { card.id }

    init(card: WNCard, review: ReviewState) { self.card = card; self.review = review }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        card = try c.decodeIfPresent(WNCard.self, forKey: .card) ?? WNCard()
        review = try c.decodeIfPresent(ReviewState.self, forKey: .review) ?? ReviewState()
    }
}

struct ReviewStats: Codable, Equatable {
    var dueToday: Int
    var dueTotal: Int
    var newCount: Int
    var learning: Int
    var mature: Int
    var totalStudied: Int
    var reviewsToday: Int

    static let zero = ReviewStats(dueToday: 0, dueTotal: 0, newCount: 0, learning: 0, mature: 0, totalStudied: 0, reviewsToday: 0)

    init(dueToday: Int = 0, dueTotal: Int = 0, newCount: Int = 0, learning: Int = 0,
         mature: Int = 0, totalStudied: Int = 0, reviewsToday: Int = 0) {
        self.dueToday = dueToday; self.dueTotal = dueTotal; self.newCount = newCount
        self.learning = learning; self.mature = mature; self.totalStudied = totalStudied
        self.reviewsToday = reviewsToday
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dueToday = try c.decodeIfPresent(Int.self, forKey: .dueToday) ?? 0
        dueTotal = try c.decodeIfPresent(Int.self, forKey: .dueTotal) ?? 0
        newCount = try c.decodeIfPresent(Int.self, forKey: .newCount) ?? 0
        learning = try c.decodeIfPresent(Int.self, forKey: .learning) ?? 0
        mature = try c.decodeIfPresent(Int.self, forKey: .mature) ?? 0
        totalStudied = try c.decodeIfPresent(Int.self, forKey: .totalStudied) ?? 0
        reviewsToday = try c.decodeIfPresent(Int.self, forKey: .reviewsToday) ?? 0
    }
}

struct ReviewNextResponse: Decodable { let items: [ReviewItem]? }

struct ReviewStatsResponse: Decodable {
    let dueToday: Int?; let dueTotal: Int?; let newCount: Int?; let learning: Int?
    let mature: Int?; let totalStudied: Int?; let reviewsToday: Int?
    // 兼容：有些实现直接返回 { stats: {...} } 或外层带 stats 字段
}

struct ForecastItem: Decodable, Identifiable {
    let date: String
    let dueCount: Int
    var id: String { date }
}
struct ForecastResponse: Decodable { let items: [ForecastItem]? }

// MARK: - 排行榜

struct RankEntry: Decodable, Identifiable {
    let userId: String?
    let uid: String?
    let rawId: String?
    let name: String?
    let avatar: String?
    let cardCount: Int?
    let views: Int?
    let cardId: String?
    let title: String?
    let type: String?
    let author: String?
    let authorAvatar: String?
    let favCount: Int?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case userId, uid, name, avatar, cardCount, views, cardId, title, type, author, authorAvatar, favCount, createdAt
        case rawId = "id"
    }

    var stableId: String { cardId ?? userId ?? uid ?? rawId ?? UUID().uuidString }
    var id: String { stableId }
    var resolvedUserId: String { userId ?? uid ?? rawId ?? "" }
}

struct LeaderboardResponse: Decodable { let items: [RankEntry]? }

// MARK: - 分享 / 举报 / 反馈 / 更新 / 查词

struct CardShareInfo: Decodable {
    let token: String?
    let shareUrl: String?
    let canManage: Bool?
}

struct CardShareResult: Decodable {
    let ok: Bool?
    let token: String?
    let shareUrl: String?
    let canManage: Bool?
}

struct ReportResult: Decodable {
    let ok: Bool?
    let already: Bool?
    let reportCount: Int?
    let hidden: Bool?
}

struct FeedbackResponse: Decodable { let ok: Bool? }

struct AppUpdateInfo: Codable, Equatable, Identifiable {
    let version: String
    let downloadUrl: String
    let title: String?
    let notes: String?
    let force: Bool?
    let platform: String?

    var id: String { version }
}

struct WordCheckResult: Decodable {
    let results: [WordCheckItem]?
}
struct WordCheckItem: Decodable {
    let word: String?
    let exists: Bool?
    let meaning: String?
}

// MARK: - 枚举

enum CardScope: String, CaseIterable, Identifiable {
    case publicCards = "public"
    case mine = "mine"
    case favorites = "favorites"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .publicCards: return "公共"
        case .mine: return "我的"
        case .favorites: return "收藏"
        }
    }
}

enum CardTypeFilter: String, CaseIterable, Identifiable {
    case all, look, meaning
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "全部"
        case .look: return "长得像"
        case .meaning: return "意思像"
        }
    }
}

enum ReviewScope: String, CaseIterable, Identifiable {
    case all, favorites, mine
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "全部"
        case .favorites: return "收藏"
        case .mine: return "我的卡片"
        }
    }
}

enum ReviewMode {
    case review
    case newWords
}

enum AuthStep {
    case login, register, code, forgotEmail, forgotCode
}

// MARK: - 头像地址解析

func resolveAvatar(_ url: String?) -> URL? {
    guard let raw = url, !raw.isEmpty else { return nil }
    if raw.hasPrefix("http") { return URL(string: raw) }
    if raw.hasPrefix("data:") { return nil }
    return URL(string: "https://ciling.icu" + raw)
}

/// 分享链接可能是相对路径（/share?t=xxx），统一补全成绝对地址
func normalizeShareURL(_ raw: String?) -> String? {
    guard let r = raw, !r.isEmpty else { return nil }
    if r.hasPrefix("http") { return r }
    return "https://ciling.icu" + (r.hasPrefix("/") ? r : "/" + r)
}
