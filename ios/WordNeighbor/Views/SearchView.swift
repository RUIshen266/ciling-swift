import SwiftUI

/// 全屏搜索层（盖在 Tab 之上，非独立 Modal）：同时搜公共与我的卡片，点击进入详情。
struct SearchView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    @State private var query = ""
    @State private var results: [WNCard] = []
    @State private var loading = false
    @State private var searched = false
    @State private var history: [String] = []
    @State private var searchTask: Task<Void, Never>?
    @FocusState private var focused: Bool

    private let historyKey = "wn_search_history_v1"

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                searchField
                content
            }
        }
        .onAppear {
            history = UserDefaults.standard.stringArray(forKey: historyKey) ?? []
            focused = true
        }
        .onDisappear {
            searchTask?.cancel()
        }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack {
            Text("搜索")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(wn.pal.text)
            Spacer()
            Button {
                close()
            } label: {
                Text("完成")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(wn.pal.textDim)
            TextField("搜一个单词", text: $query)
                .font(.system(size: 16))
                .foregroundStyle(wn.pal.text)
                .focused($focused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { runSearch(query) }
                .onChange(of: query) { value in
                    searchTask?.cancel()
                    let kw = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !kw.isEmpty else {
                        results = []
                        searched = false
                        loading = false
                        return
                    }
                    searchTask = Task {
                        try? await Task.sleep(nanoseconds: 280_000_000)
                        guard !Task.isCancelled else { return }
                        await performSearch(kw)
                    }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(wn.pal.textDim)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    // MARK: 内容

    @ViewBuilder
    private var content: some View {
        let kw = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if kw.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                if !history.isEmpty {
                    HStack {
                        Text("最近搜索")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(wn.pal.textDim)
                        Spacer()
                        Button("清除") {
                            history = []
                            UserDefaults.standard.removeObject(forKey: historyKey)
                        }
                        .font(.system(size: 12.5))
                        .foregroundStyle(wn.pal.accent)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    FlowChips(items: history) { kw in
                        query = kw
                        runSearch(kw)
                    }
                    .padding(.horizontal, 20)
                }
                Spacer()
            }
        } else if loading && results.isEmpty {
            ProgressView()
                .tint(wn.pal.accent)
                .padding(.top, 40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if searched && results.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26))
                    .foregroundStyle(wn.pal.textDim)
                Text("没有找到相关卡片")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.text)
                Text("试试搜索卡片里的英文单词")
                    .font(.system(size: 12.5))
                    .foregroundStyle(wn.pal.textDim)
            }
            .padding(.top, 50)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    ForEach(results) { card in
                        resultRow(card)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
        }
    }

    private func resultRow(_ card: WNCard) -> some View {
        Button {
            WNHaptic.tap()
            rememberSearch(query)
            store.openCardDetail(card)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(card.typeLabelText)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(wn.pal.textSoft)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(wn.pal.surface))
                        Text(card.isPublic ? "公共" : "私人")
                            .font(.system(size: 11))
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
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(wn.pal.textDim)
                    .padding(.top, 4)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: 逻辑

    private func close() {
        focused = false
        store.showSearch = false
    }

    private func runSearch(_ kw: String) {
        searchTask?.cancel()
        searchTask = Task { await performSearch(kw.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    private func performSearch(_ kw: String) async {
        guard !kw.isEmpty else { return }
        loading = true
        do {
            let pub = try await store.api.search(q: kw, scope: .publicCards)
            var mineList: [WNCard] = []
            if store.isLoggedIn {
                mineList = (try? await store.api.search(q: kw, scope: .mine)) ?? []
            }
            var seen = Set<String>()
            var merged: [WNCard] = []
            for c in pub + mineList where !seen.contains(c.id) {
                seen.insert(c.id)
                merged.append(c)
            }
            results = merged
        } catch {
            results = []
        }
        searched = true
        loading = false
    }

    private func rememberSearch(_ raw: String) {
        let kw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty else { return }
        var list = history.filter { $0 != kw }
        list.insert(kw, at: 0)
        if list.count > 10 { list = Array(list.prefix(10)) }
        history = list
        UserDefaults.standard.set(list, forKey: historyKey)
    }
}

/// 自动换行的历史搜索词
private struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void
    @Environment(\.wn) private var wn

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onTap(item)
                } label: {
                    Text(item)
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.textSoft)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(wn.pal.surface))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
