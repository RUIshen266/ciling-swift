import SwiftUI

struct CardsHomeView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @State private var query = ""

    private var sourceCards: [WNCard] {
        switch store.scope {
        case .publicCards: return store.cards
        case .mine: return store.mineCards
        case .favorites: return store.favCards
        }
    }

    private var cards: [WNCard] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return sourceCards }
        return sourceCards.filter { card in
            card.words.contains { $0.word.lowercased().contains(q) || $0.meaning.lowercased().contains(q) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchBar
            filterRow
            content
        }
    }

    // MARK: 标题 + 新建

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("卡片")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                Text("\(store.stats.total) 张 · 收藏 \(store.favorites.count)")
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textDim)
            }
            Spacer()
            Button {
                WNHaptic.tap()
                store.openForm()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.system(size: 14, weight: .semibold))
                    Text("新建").font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(wn.pal.onAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(wn.pal.accent))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("新建卡片")
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
    }

    // MARK: 搜索

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(wn.pal.textDim)
            TextField("搜索单词、释义…", text: $query)
                .font(.system(size: 14))
                .foregroundStyle(wn.pal.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(wn.pal.textDim)
                }
                .buttonStyle(.plain)
            }
            Button {
                WNHaptic.tap()
                query = ""
                store.showSearch = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "globe")
                        .font(.system(size: 12))
                    Text("全站")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(wn.pal.accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(wn.pal.accentSoft))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("全站搜索")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(wn.pal.surface))
        .padding(.horizontal, 18)
        .padding(.top, 14)
    }

    // MARK: 筛选行

    private var filterRow: some View {
        HStack(spacing: 8) {
            ForEach(CardScope.allCases) { s in
                Button {
                    WNHaptic.select()
                    store.setScope(s)
                } label: {
                    WNPill(text: s.label, active: store.scope == s)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 4)
            if store.scope == .publicCards {
                Menu {
                    ForEach(CardTypeFilter.allCases) { t in
                        Button {
                            store.setType(t)
                        } label: {
                            HStack {
                                Text(t.label)
                                if store.typeFilter == t { Image(systemName: "checkmark") }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(store.typeFilter.label)
                            .font(.system(size: 12.5))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10))
                    }
                    .foregroundStyle(wn.pal.textSoft)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
    }

    // MARK: 列表

    @ViewBuilder
    private var content: some View {
        if store.cardsLoading && sourceCards.isEmpty {
            ProgressView()
                .tint(wn.pal.accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let err = store.cardsError, sourceCards.isEmpty, store.scope == .publicCards {
            VStack(spacing: 12) {
                Spacer()
                Text("加载失败").font(.system(size: 16, weight: .semibold)).foregroundStyle(wn.pal.text)
                Text(err).font(.system(size: 13)).foregroundStyle(wn.pal.textDim)
                Button("重试") { store.retryLoadCards() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if cards.isEmpty {
            VStack(spacing: 10) {
                Spacer()
                Image(systemName: "rectangle.stack")
                    .font(.system(size: 30))
                    .foregroundStyle(wn.pal.textDim)
                Text(emptyTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                Text(emptyHint)
                    .font(.system(size: 12.5))
                    .foregroundStyle(wn.pal.textDim)
                if store.scope != .favorites {
                    Button {
                        store.openForm()
                    } label: {
                        Text("新建卡片")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(wn.pal.onAccent)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(wn.pal.accent))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    ForEach(cards) { card in
                        cardRow(card)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 100)
            }
            .refreshable {
                await store.loadCards()
                await store.loadMineCards()
                await store.refreshFavorites()
            }
        }
    }

    private var emptyTitle: String {
        switch store.scope {
        case .publicCards: return "还没有公共卡片"
        case .mine: return "还没有我的卡片"
        case .favorites: return "还没有收藏"
        }
    }

    private var emptyHint: String {
        switch store.scope {
        case .publicCards: return "点右上角「新建」发布第一张卡片"
        case .mine: return "点右上角「新建」创建第一张卡片"
        case .favorites: return "在卡片详情里点星标即可收藏"
        }
    }

    // MARK: 卡片行（完整卡片样式）

    private func cardRow(_ card: WNCard) -> some View {
        Button {
            WNHaptic.tap()
            store.openCardDetail(card)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                // 顶部：类型胶囊 + 单词数
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(card.type == "meaning" ? wn.pal.purple : wn.pal.accent)
                            .frame(width: 6, height: 6)
                        Text(card.typeLabelText)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(wn.pal.text)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(wn.pal.surface))
                    .overlay(Capsule().strokeBorder(wn.pal.cardBorder, lineWidth: 0.6))
                    Spacer()
                    if store.favorites.contains(card.id) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(wn.pal.accent)
                    }
                    Text("\(card.words.count) 个单词")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                }

                // 词条行
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(card.words) { w in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(w.word)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(wn.pal.text)
                            Text(w.meaning)
                                .font(.system(size: 13))
                                .foregroundStyle(wn.pal.textSoft)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(wn.pal.cardInner)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(wn.pal.subCardBorder, lineWidth: 0.6)
                        )
                    }
                }

                // 记忆技巧提示
                if !card.tip.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkle").font(.system(size: 11))
                        Text("含记忆技巧 · 打开卡片后点开查看")
                            .font(.system(size: 12))
                    }
                    .foregroundStyle(wn.pal.textDim)
                }

                // 底部：作者 + 浏览 + 公共/私人
                HStack(spacing: 8) {
                    WNAvatar(url: resolveAvatar(card.authorAvatar), name: card.author ?? "词", size: 26)
                    Text("by \(card.author?.isEmpty == false ? card.author! : "词邻")")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                    Text("\(card.views) views")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                    Text(card.isPublic ? "公共" : "私人")
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                    Spacer()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
            .shadow(color: wn.pal.glassShadow, radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(card.typeLabelText)，\(card.words.prefix(2).map(\.word).joined(separator: "、"))")
    }
}
