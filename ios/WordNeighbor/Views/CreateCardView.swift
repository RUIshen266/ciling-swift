import SwiftUI

struct CreateCardView: View {
    let route: FormRoute
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn

    private struct Row: Identifiable {
        let id = UUID()
        var word: String = ""
        var meaning: String = ""
        var status: String = ""
        var statusKind: Int = 0   // 0 无 / 1 已收录 / 2 未收录 / 3 查询失败
    }

    @State private var type = "look"
    @State private var rows: [Row] = [Row(), Row()]
    @State private var note = ""
    @State private var tip = ""
    @State private var isPublic = false
    @State private var busy = false
    @State private var checking = false
    @State private var errorText = ""

    private var editing: WNCard? { route.card }

    private var noteHint: String {
        type == "meaning" ? "big 与 large 都表示“大”" : "quiet 与 quite 的区别…"
    }
    private var tipHint: String {
        type == "meaning" ? "怎么记住用法区别" : "怎么记住拼写差异"
    }

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            VStack(spacing: 0) {
                topBar
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        sectionTitle("类型")
                        HStack(spacing: 8) {
                            typePill("长得像", value: "look")
                            typePill("意思像", value: "meaning")
                        }

                        sectionTitle("单词")
                        wordEditor

                        sectionTitle("相似点")
                        textArea(text: $note, placeholder: noteHint, limit: 300)

                        sectionTitle("记忆技巧")
                        textArea(text: $tip, placeholder: tipHint, limit: 600)

                        sectionTitle("公开")
                        Toggle(isOn: $isPublic) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("公开到公共区")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(wn.pal.text)
                                Text("其他人可查看和收藏")
                                    .font(.system(size: 12))
                                    .foregroundStyle(wn.pal.textDim)
                            }
                        }
                        .tint(wn.pal.accent)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(wn.pal.cardSurface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))

                        if !errorText.isEmpty {
                            Text(errorText)
                                .font(.system(size: 12.5))
                                .foregroundStyle(wn.pal.dangerText)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                bottomBar
            }
        }
        .onAppear(perform: loadInitial)
    }

    private func loadInitial() {
        if let c = editing {
            type = c.type
            rows = c.words.map { Row(word: $0.word, meaning: $0.meaning) }
            if rows.count < 2 { rows = [Row(), Row()] }
            note = c.note
            tip = c.tip
            isPublic = c.isPublic
        }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack {
            Button {
                WNHaptic.tap()
                store.formRoute = nil
            } label: {
                Text("取消")
                    .font(.system(size: 15))
                    .foregroundStyle(wn.pal.textSoft)
                    .padding(.vertical, 10)
                    .padding(.trailing, 10)
            }
            .buttonStyle(.plain)
            Spacer()
            Text(editing == nil ? "新建卡片" : "编辑卡片")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(wn.pal.text)
            Spacer()
            Button {
                Task { await checkWords() }
            } label: {
                Text(checking ? "检查中…" : "检查单词")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(wn.pal.accent)
                    .padding(.vertical, 10)
                    .padding(.leading, 10)
            }
            .buttonStyle(.plain)
            .disabled(checking)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    // MARK: 字段

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(wn.pal.textDim)
            .padding(.leading, 2)
    }

    private func typePill(_ title: String, value: String) -> some View {
        Button {
            WNHaptic.select()
            type = value
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(type == value ? wn.pal.onAccent : wn.pal.textSoft)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(type == value ? wn.pal.accent : wn.pal.surface)
                )
        }
        .buttonStyle(.plain)
    }

    private var wordEditor: some View {
        VStack(spacing: 10) {
            ForEach(Array(rows.indices), id: \.self) { i in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        TextField("英文", text: Binding(
                            get: { rows[i].word },
                            set: { rows[i].word = $0; rows[i].status = "" }
                        ))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(wn.pal.input))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(wn.pal.inputBorder, lineWidth: 1))

                        TextField("释义", text: Binding(
                            get: { rows[i].meaning },
                            set: { rows[i].meaning = $0 }
                        ))
                        .font(.system(size: 15))
                        .foregroundStyle(wn.pal.text)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(wn.pal.input))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(wn.pal.inputBorder, lineWidth: 1))

                        Button {
                            WNHaptic.tap()
                            guard rows.count > 2 else { return }
                            rows.remove(at: i)
                        } label: {
                            Image(systemName: "minus.circle")
                                .font(.system(size: 19))
                                .foregroundStyle(rows.count > 2 ? wn.pal.textDim : wn.pal.line)
                        }
                        .buttonStyle(.plain)
                        .disabled(rows.count <= 2)
                        .accessibilityLabel("删除这个单词")
                    }
                    if !rows[i].status.isEmpty {
                        Text(rows[i].status)
                            .font(.system(size: 11.5))
                            .foregroundStyle(statusColor(rows[i].statusKind))
                            .padding(.leading, 2)
                    }
                }
            }

            Button {
                WNHaptic.tap()
                guard rows.count < 6 else { return }
                rows.append(Row())
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                    Text("加一个单词").font(.system(size: 13.5, weight: .semibold))
                }
                .foregroundStyle(rows.count < 6 ? wn.pal.accent : wn.pal.textDim)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(wn.pal.accentLine, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            }
            .buttonStyle(.plain)
            .disabled(rows.count >= 6)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    private func statusColor(_ kind: Int) -> Color {
        switch kind {
        case 1: return wn.pal.success
        case 2: return wn.pal.warning
        default: return wn.pal.textDim
        }
    }

    private func textArea(text: Binding<String>, placeholder: String, limit: Int) -> some View {
        let binding = Binding<String>(
            get: { text.wrappedValue },
            set: { text.wrappedValue = String($0.prefix(limit)) }
        )
        return ZStack(alignment: .topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .font(.system(size: 15))
                    .foregroundStyle(wn.pal.textDim)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
            }
            TextEditor(text: binding)
                .font(.system(size: 15))
                .foregroundStyle(wn.pal.text)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .frame(minHeight: 88)
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(wn.pal.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1))
    }

    // MARK: 底部操作

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                WNHaptic.tap()
                store.formRoute = nil
            } label: {
                Text("取消")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.textSoft)
                    .frame(width: 88, height: 48)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(wn.pal.surface))
            }
            .buttonStyle(.plain)

            Button {
                Task { await save() }
            } label: {
                HStack(spacing: 8) {
                    if busy { ProgressView().tint(wn.pal.onAccent) }
                    Text(editing == nil ? "创建卡片" : "保存修改")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(wn.pal.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(busy ? wn.pal.accent.opacity(0.5) : wn.pal.accent)
                )
            }
            .buttonStyle(.plain)
            .disabled(busy)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(
            Rectangle().fill(wn.pal.cardSurface.opacity(wn.isDark ? 0.94 : 0.96))
                .overlay(alignment: .top) { Rectangle().fill(wn.pal.line).frame(height: 0.5) }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: 逻辑

    private func checkWords() async {
        guard !checking else { return }
        let words = rows.map { $0.word.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !words.isEmpty else {
            errorText = "请先填写至少一个单词"
            return
        }
        checking = true
        defer { checking = false }
        do {
            let results = try await store.api.checkWords(words)
            for r in results {
                guard let w = r.word, let idx = rows.firstIndex(where: { $0.word.trimmingCharacters(in: .whitespaces).lowercased() == w.lowercased() }) else { continue }
                if r.exists == true {
                    rows[idx].status = "词典已收录"
                    rows[idx].statusKind = 1
                    if rows[idx].meaning.trimmingCharacters(in: .whitespaces).isEmpty,
                       let m = r.meaning, !m.isEmpty {
                        rows[idx].meaning = m
                    }
                } else if r.exists == false {
                    rows[idx].status = "词典未收录（公开时可能自动转为私有）"
                    rows[idx].statusKind = 2
                } else {
                    rows[idx].status = "暂时无法查询，已跳过校验"
                    rows[idx].statusKind = 3
                }
            }
        } catch {
            errorText = "查词失败：\(error.localizedDescription)"
        }
    }

    private func save() async {
        errorText = ""
        let cleaned = rows
            .map { WordEntry(word: $0.word.trimmingCharacters(in: .whitespaces),
                             meaning: $0.meaning.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.word.isEmpty }
        guard cleaned.count >= 2 else { errorText = "一张卡片至少填 2 个单词"; return }
        guard cleaned.count <= 6 else { errorText = "一张卡片最多 6 个单词"; return }
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-'.")
        for w in cleaned {
            if w.word.rangeOfCharacter(from: allowed.inverted) != nil {
                errorText = "「单词」只能填英文字母、数字、连字符、撇号或句点"
                return
            }
        }
        let payload = CardPayload(
            type: type,
            words: cleaned,
            note: String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)),
            tip: String(tip.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600)),
            isPublic: isPublic,
            clientRef: nil
        )
        busy = true
        defer { busy = false }
        do {
            let outcome = try await store.saveCard(payload, editingId: editing?.id)
            switch outcome {
            case .queued:
                store.toast("已保存到离线队列，联网后自动发布")
            case .saved(let downgraded):
                if downgraded {
                    store.toast("有单词未被词典收录，已保存为仅自己可见")
                }
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}
