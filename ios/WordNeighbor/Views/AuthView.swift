import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.wn) private var wn
    @Environment(\.dismiss) private var dismiss

    private enum Step { case login, register, code, forgotEmail, forgotCode }

    @State private var step: Step = .login
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var code = ""
    @State private var newPassword = ""
    @State private var busy = false
    @State private var errorText = ""
    @State private var cooldown = 0

    var body: some View {
        ZStack {
            WNBackgroundView(preset: wnBackgroundPreset(store.backgroundId), isDark: wn.isDark)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if step == .login || step == .register {
                        segment
                    }
                    fields
                    if !errorText.isEmpty {
                        Text(errorText)
                            .font(.system(size: 12.5))
                            .foregroundStyle(wn.pal.dangerText)
                    }
                    submitButton
                    footerLinks
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationDragIndicator(.visible)
        .onAppear {
            if case .code = store.authStep {
                step = .code
                email = store.authEmail
            }
        }
    }

    private var title: String {
        switch step {
        case .login: return "登录"
        case .register: return "注册"
        case .code: return "验证邮箱"
        case .forgotEmail: return "找回密码"
        case .forgotCode: return "重置密码"
        }
    }

    private var subtitle: String {
        switch step {
        case .login: return "欢迎回来，继续你的记忆复习"
        case .register: return "创建账号，同步卡片与复习进度"
        case .code: return "验证码已发送到 \(email)"
        case .forgotEmail: return "用注册邮箱找回密码"
        case .forgotCode: return "输入验证码并设置新密码"
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(wn.pal.text)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.textDim)
                    .lineLimit(2)
            }
            Spacer()
            Button {
                dismiss()
                store.showAuth = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(wn.pal.textSoft)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(wn.pal.surface))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
    }

    private var segment: some View {
        HStack(spacing: 4) {
            segmentButton("登录", active: step == .login) { step = .login; errorText = "" }
            segmentButton("注册", active: step == .register) { step = .register; errorText = "" }
        }
        .padding(4)
        .background(Capsule().fill(wn.pal.surface))
    }

    private func segmentButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            WNHaptic.select()
            withAnimation(.easeInOut(duration: 0.15)) { action() }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(active ? wn.pal.onAccent : wn.pal.textSoft)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(Capsule().fill(active ? wn.pal.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var fields: some View {
        VStack(spacing: 14) {
            switch step {
            case .login:
                WNField(label: "邮箱", placeholder: "you@example.com", text: $email, keyboard: .emailAddress)
                WNField(label: "密码", placeholder: "输入密码", text: $password, isSecure: true)
            case .register:
                WNField(label: "昵称", placeholder: "给自己起个名字（选填）", text: $displayName)
                WNField(label: "邮箱", placeholder: "you@example.com", text: $email, keyboard: .emailAddress)
                WNField(label: "密码", placeholder: "至少 6 位", text: $password, isSecure: true)
            case .code:
                WNField(label: "验证码", placeholder: "6 位数字", text: $code, keyboard: .numberPad)
            case .forgotEmail:
                WNField(label: "注册邮箱", placeholder: "you@example.com", text: $email, keyboard: .emailAddress)
            case .forgotCode:
                WNField(label: "验证码", placeholder: "6 位数字", text: $code, keyboard: .numberPad)
                WNField(label: "新密码", placeholder: "至少 6 位", text: $newPassword, isSecure: true)
            }
        }
    }

    private var canSubmit: Bool {
        guard !busy else { return false }
        let mail = email.trimmingCharacters(in: .whitespaces)
        switch step {
        case .login:
            return mail.contains("@") && password.count >= 6
        case .register:
            return mail.contains("@") && password.count >= 6
        case .code:
            return code.trimmingCharacters(in: .whitespaces).count == 6
        case .forgotEmail:
            return mail.contains("@")
        case .forgotCode:
            return code.trimmingCharacters(in: .whitespaces).count == 6 && newPassword.count >= 6
        }
    }

    private var submitButton: some View {
        Button {
            Task { await submit() }
        } label: {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(wn.pal.onAccent) }
                Text(submitTitle)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(wn.pal.onAccent)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(canSubmit ? wn.pal.accent : wn.pal.accent.opacity(0.4))
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit)
    }

    private var submitTitle: String {
        switch step {
        case .login: return "登录"
        case .register: return "注册并发送验证码"
        case .code: return "验证并登录"
        case .forgotEmail: return "发送重置验证码"
        case .forgotCode: return "重置并登录"
        }
    }

    @ViewBuilder
    private var footerLinks: some View {
        VStack(spacing: 12) {
            switch step {
            case .login:
                HStack {
                    Button("忘记密码？") { step = .forgotEmail; errorText = "" }
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.accent)
                    Spacer()
                    Button("没有账号？去注册") { step = .register; errorText = "" }
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.accent)
                }
            case .register:
                Button("已有账号？去登录") { step = .login; errorText = "" }
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.accent)
                    .frame(maxWidth: .infinity)
            case .code:
                HStack {
                    Button(cooldown > 0 ? "\(cooldown)s 后可重发" : "重新发送验证码") {
                        Task { await resend() }
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(cooldown > 0 ? wn.pal.textDim : wn.pal.accent)
                    .disabled(cooldown > 0)
                    Spacer()
                    Button("返回登录") { step = .login; errorText = "" }
                        .font(.system(size: 13))
                        .foregroundStyle(wn.pal.accent)
                }
            case .forgotEmail:
                Button("返回登录") { step = .login; errorText = "" }
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.accent)
                    .frame(maxWidth: .infinity)
            case .forgotCode:
                Button("返回登录") { step = .login; errorText = "" }
                    .font(.system(size: 13))
                    .foregroundStyle(wn.pal.accent)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: 提交逻辑

    private func submit() async {
        guard !busy else { return }
        errorText = ""
        busy = true
        defer { busy = false }
        let mail = email.trimmingCharacters(in: .whitespaces).lowercased()
        do {
            switch step {
            case .login:
                try await store.login(email: mail, password: password)
                dismiss()
            case .register:
                let res = try await store.register(email: mail, password: password,
                                                   displayName: displayName.trimmingCharacters(in: .whitespaces).isEmpty ? nil : displayName.trimmingCharacters(in: .whitespaces))
                if res.needsVerification == false {
                    // 服务端直接登录（少见）：用同一密码登录
                    try await store.login(email: mail, password: password)
                    dismiss()
                } else {
                    withAnimation { step = .code }
                    startCooldown()
                }
            case .code:
                try await store.verifyCode(email: mail, code: code)
                dismiss()
            case .forgotEmail:
                try await store.forgotPassword(email: mail)
                withAnimation { step = .forgotCode }
            case .forgotCode:
                try await store.resetPassword(email: mail, code: code, password: newPassword)
                dismiss()
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func resend() async {
        guard cooldown == 0 else { return }
        do {
            try await store.resend(email: email)
            startCooldown()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func startCooldown() {
        cooldown = 60
        Task { @MainActor in
            while cooldown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                cooldown -= 1
            }
        }
    }
}
