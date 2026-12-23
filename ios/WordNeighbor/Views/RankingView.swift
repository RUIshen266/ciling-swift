import SwiftUI

struct RankingView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    private let types: [(key: String, label: String)] = [
        ("creator", "创作者"), ("favorited", "收藏榜"), ("new", "新晋")
    ]
    private let ranges: [(key: String, label: String)] = [
        ("all", "全部"), ("week", "本周")
    ]

    @State private var type = "creator"
    @State private var range = "all"
    @State private var items: [RankEntry] = []
    @State private var loading = false
    @State private var errorText = ""
    @State private var cache: [String: [RankEntry]] = [:]
    @State private var requestSeq = 0

    @State private var drillCreator: DrillCreator? = nil
    @State private var drillCards: [WNCard] = []
    @State private var drillLoading = false
    @State private var detailCard: WNCard? = nil

    private struct DrillCreator: Identifiable {
        let id = UUID()
        let userId: String
        let name: String
        let avatar: String?
    }

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
                .ignoresSafeArea()
            if let creator = drillCreator {
                creatorPage(creator)
            } else {
                mainPage
            }
        }
        .fullScreenCover(item: $detailCard) { card in
            CardDetailView(cardId: card.id, initialCard: card)
                .environmentObject(store)
                .environment(\.wn, wn)
        }
        .task { await load() }
    }

    // MARK: 主页面

    private var mainPage: some View {
        VStack(spacing: 0) {
            WNNavBar(title: "榜单", subtitle: "看看谁的内容最受欢迎", onBack: { store.showRanking = false })
                .padding(.horizontal, 20)
                .padding(.top, 10)

            // 类型分段
            HStack(spacing: 4) {
                ForEach(types.indices, id: \.self) { i in
                    let t = types[i]
                    Button {
                        WNHaptic.select()
                        type = t.key
                        Task { await load() }
                    } label: {
                        Text(t.label)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(type == t.key ? wn.pal.onAccent : wn.pal.textSoft)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(Capsule().fill(type == t.key ? wn.pal.accent : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Capsule().fill(wn.pal.surface))
            .padding(.horizontal, 20)
            .padding(.top, 16)

            HStack(spacing: 8) {
                ForEach(ranges.indices, id: \.self) { i in
                    let r = ranges[i]
                    Button {
                        WNHaptic.select()
                        range = r.key
                        Task { await load() }
                    } label: {
                        WNPill(text: r.label, active: range == r.key)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            if loading && items.isEmpty {
                ProgressView().tint(wn.pal.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !errorText.isEmpty && items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("暂时无法加载").font(.system(size: 16, weight: .semibold)).foregroundStyle(wn.pal.text)
                    Text(errorText).font(.system(size: 13)).foregroundStyle(wn.pal.textDim)
                    Button("重试") { Task { await load() } }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(wn.pal.accent)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else if items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "trophy").font(.system(size: 28)).foregroundStyle(wn.pal.textDim)
                    Text("榜单还是空的").font(.system(size: 16, weight: .semibold)).foregroundStyle(wn.pal.text)
                    Text("等第一张卡片被收藏后就会出现在这里").font(.system(size: 13)).foregroundStyle(wn.pal.textDim)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(items.indices), id: \.self) { idx in
                            rankRow(idx: idx, item: items[idx])
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
                .refreshable { await load(force: true) }
            }
        }
    }

    private func rankRow(idx: Int, item: RankEntry) -> some View {
        let isCreator = type == "creator"
        let name = isCreator ? (item.name ?? "词邻用户") : (item.title ?? "未命名卡片")
        let subtitle: String = {
            if isCreator {
                return "公开卡片 \(item.cardCount ?? 0) 张 · \(item.views ?? 0) 次浏览"
            }
            let fav = item.favCount ?? 0
            let author = item.author ?? "词邻"
            return "\(typeLabel(item.type ?? "look")) · by \(author)" + (fav > 0 ? " · \(fav) 人收藏" : "")
        }()
        return Button {
            WNHaptic.tap()
            if isCreator {
                let creator = DrillCreator(userId: item.resolvedUserId, name: name, avatar: item.avatar)
                drillCreator = creator
                Task { await loadCreatorCards(creator) }
            } else if let cardId = item.cardId {
                Task {
                    if let c = try? await store.api.cardDetail(id: cardId, auth: store.token != nil) {
                        detailCard = c
                    } else {
                        store.toast("这张卡片暂时无法打开")
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                rankBadge(idx + 1)
                if isCreator {
                    WNAvatar(url: resolveAvatar(item.avatar), name: name, size: 38)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(wn.pal.textDim)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func rankBadge(_ rank: Int) -> some View {
        let color: Color = {
            switch rank {
            case 1: return Color(hex: 0xC99B40)
            case 2: return Color(hex: 0x8C949E)
            case 3: return Color(hex: 0xB27850)
            default: return wn.pal.textDim
            }
        }()
        return Text("\(rank)")
            .font(.system(size: rank <= 3 ? 16 : 13, weight: .bold))
            .foregroundStyle(color)
            .frame(width: 26)
    }

    // MARK: 创作者下钻

    private func creatorPage(_ creator: DrillCreator) -> some View {
        VStack(spacing: 0) {
            WNNavBar(title: creator.name, subtitle: "公开卡片 · \(drillCards.count) 张", onBack: {
                drillCreator = nil
                drillCards = []
            })
            .padding(.horizontal, 20)
            .padding(.top, 10)

            if drillLoading {
                ProgressView().tint(wn.pal.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if drillCards.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("还没有公开卡片").font(.system(size: 16, weight: .semibold)).foregroundStyle(wn.pal.text)
                    Text("TA 还没有公开任何卡片。").font(.system(size: 13)).foregroundStyle(wn.pal.textDim)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach(drillCards) { card in
                            Button {
                                detailCard = card
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(card.typeLabelText)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(wn.pal.textSoft)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(wn.pal.surface))
                                        Text("\(card.words.count) 个单词")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(wn.pal.textDim)
                                        Spacer()
                                        Text("\(card.views) views")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(wn.pal.textDim)
                                    }
                                    ForEach(Array(card.words.prefix(3))) { w in
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Text(w.word)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(wn.pal.text)
                                            Text(w.meaning)
                                                .font(.system(size: 12.5))
                                                .foregroundStyle(wn.pal.textSoft)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
        }
    }

    // MARK: 数据

    private func load(force: Bool = false) async {
        let key = "\(type):\(range)"
        if !force, let cached = cache[key] {
            items = cached
            errorText = ""
            return
        }
        requestSeq += 1
        let seq = requestSeq
        loading = items.isEmpty
        errorText = ""
        do {
            let list = try await store.api.leaderboard(type: type, range: range)
            guard seq == requestSeq else { return }
            cache[key] = list
            items = list
        } catch {
            guard seq == requestSeq else { return }
            errorText = error.localizedDescription
        }
        loading = false
    }

    private func loadCreatorCards(_ creator: DrillCreator) async {
        drillLoading = true
        drillCards = []
        do {
            var list: [WNCard] = []
            if !creator.userId.isEmpty {
                list = (try? await store.api.publicCardsByAuthor(userId: creator.userId)) ?? []
            }
            if list.isEmpty {
                list = (try? await store.api.publicCardsByAuthorName(creator.name)) ?? []
            }
            drillCards = list
        }
        drillLoading = false
    }
}
