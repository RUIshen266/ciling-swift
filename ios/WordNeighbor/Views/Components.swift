import SwiftUI

// MARK: - 通用组件

/// 顶部导航行：返回圆钮 · 标题 · 右侧内容
struct WNNavBar<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)?
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.wn) private var wn

    var body: some View {
        HStack(spacing: 10) {
            if let onBack {
                Button {
                    WNHaptic.tap()
                    onBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(wn.pal.text)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(wn.pal.cardSurface))
                        .overlay(Circle().strokeBorder(wn.pal.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(wn.pal.textDim)
                }
            }
            Spacer(minLength: 6)
            trailing()
        }
    }
}

extension WNNavBar where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, onBack: (() -> Void)?) {
        self.init(title: title, subtitle: subtitle, onBack: onBack) { EmptyView() }
    }
}

/// 主按钮（系统蓝胶囊）
struct WNPrimaryButton: View {
    let title: String
    var icon: String? = nil
    var disabled: Bool = false
    let action: () -> Void
    @Environment(\.wn) private var wn

    var body: some View {
        Button {
            WNHaptic.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                }
                Text(title).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(wn.pal.onAccent)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(disabled ? wn.pal.accent.opacity(0.4) : wn.pal.accent)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// 次按钮（描边）
struct WNSecondaryButton: View {
    let title: String
    var icon: String? = nil
    var danger: Bool = false
    let action: () -> Void
    @Environment(\.wn) private var wn

    var body: some View {
        Button {
            WNHaptic.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                }
                Text(title).font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(danger ? wn.pal.dangerText : wn.pal.text)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(danger ? wn.pal.danger : wn.pal.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(danger ? wn.pal.dangerBorder : wn.pal.glassBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 输入框（带标题）
struct WNField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var isSecure: Bool = false
    @Environment(\.wn) private var wn

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(wn.pal.textSoft)
            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .font(.system(size: 15))
            .foregroundStyle(wn.pal.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(wn.pal.input)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(wn.pal.inputBorder, lineWidth: 1)
            )
        }
    }
}

/// 圆角分组卡片容器
struct WNGroup<Content: View>: View {
    var padding: CGFloat = 16
    var radius: CGFloat = 18
    @ViewBuilder var content: () -> Content
    @Environment(\.wn) private var wn

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(wn.pal.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1)
            )
    }
}

/// 胶囊标签
struct WNPill: View {
    let text: String
    var active: Bool = false
    @Environment(\.wn) private var wn

    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: active ? .semibold : .regular))
            .foregroundStyle(active ? wn.pal.onAccent : wn.pal.textSoft)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(active ? wn.pal.accent : wn.pal.surface)
            )
    }
}

/// 头像：图片或首字圆
struct WNAvatar: View {
    let url: URL?
    let name: String
    var size: CGFloat = 36
    @Environment(\.wn) private var wn

    var body: some View {
        ZStack {
            Circle().fill(wn.pal.accentSoft)
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(wn.pal.sameLetter)
            if let url {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(wn.pal.accentLine, lineWidth: 0.6))
    }
}

/// 轻量 Toast（顶部浮层）
struct WNToastView: View {
    let message: String?
    @Environment(\.wn) private var wn

    var body: some View {
        if let message {
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(wn.pal.text)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule().fill(wn.isDark ? Color(hex: 0x2C2C2E) : Color.white)
                )
                .overlay(
                    Capsule().strokeBorder(wn.pal.cardBorder, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(wn.isDark ? 0.4 : 0.14), radius: 16, y: 6)
                .padding(.horizontal, 36)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

/// 空态 / 提示卡
struct WNStateCard: View {
    let icon: String
    let title: String
    let message: String
    let cta: String
    let action: () -> Void
    @Environment(\.wn) private var wn

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(wn.pal.accentText)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(wn.pal.text)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(wn.pal.textDim)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            Button {
                WNHaptic.tap()
                action()
            } label: {
                Text(cta)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(wn.pal.ink)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(wn.pal.accent))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(wn.pal.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(wn.pal.cardBorder, lineWidth: 1)
        )
        .shadow(color: wn.pal.focusShadow, radius: 22, y: 10)
    }
}

/// 页面级容器：统一主题背景 + 键盘避让
struct WNScreen<Content: View>: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            content()
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// 收起键盘
func wnHideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
