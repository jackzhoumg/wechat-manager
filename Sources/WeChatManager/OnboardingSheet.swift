import SwiftUI

/// 首次启动：问用户想做什么，决定默认的分身类型和是否启用锁
struct OnboardingSheet: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
            Text(L("欢迎使用 WeChatManager")).font(.title.bold())
            Text(L("在 Mac 上同时登录多个微信。你主要想做什么？")).foregroundStyle(.secondary)

            HStack(spacing: 14) {
                choice(icon: "square.on.square", title: L("多开几个微信"),
                       detail: L("每个分身都在程序坞里显示，像普通 App 一样用。不需要任何权限。")) {
                    model.finishOnboarding(privacy: false)
                }
                choice(icon: "eye.slash", title: L("多开，并且藏起来"),
                       detail: L("分身不出现在程序坞，锁定后窗口全部隐藏，要 Touch ID 才能打开。")) {
                    model.finishOnboarding(privacy: true)
                }
            }
            Text(L("之后可以在设置里随时更改，每个分身也可以单独切换。")).font(.caption).foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(width: 560)
    }

    private func choice(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 30)).foregroundStyle(Color.accentColor)
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 170)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.15)))
        }
        .buttonStyle(.plain)
        .focusable(false)   // 方形的键盘焦点框和圆角卡片不搭
    }
}

/// "请作者喝杯咖啡"：只主动弹一次（创建第 2 个分身后或用满 30 天），之后只在「关于」页里
struct DonationSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Text("☕️").font(.system(size: 40))
            Text(L("用得顺手吗？")).font(.title2.bold())
            Text(L("WeChatManager 免费开源。如果它帮你省了事，可以请作者喝杯咖啡，支持继续更新。"))
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            DonationCodes()
            Button(L("下次再说")) { dismiss() }.keyboardShortcut(.defaultAction)
            Text(L("这个提示只出现一次，以后可以在「关于」页里找到。")).font(.caption).foregroundStyle(.tertiary)
        }
        .padding(28)
        .frame(width: 480)
    }
}

/// 微信 / 支付宝收款码。App 包里放了 donate-wechat.png / donate-alipay.png 就显示图片，否则显示占位
struct DonationCodes: View {
    var body: some View {
        HStack(spacing: 24) {
            code(file: "donate-wechat", title: L("微信支付"), color: .green)
            code(file: "donate-alipay", title: L("支付宝"), color: .blue)
        }
    }

    private func code(file: String, title: String, color: Color) -> some View {
        VStack(spacing: 6) {
            if let url = Bundle.main.url(forResource: file, withExtension: "png"), let img = NSImage(contentsOf: url) {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).frame(width: 160, height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(color.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(width: 150, height: 150)
                    .overlay(Text(L("收款码占位")).font(.caption).foregroundStyle(.secondary))
            }
            Text(title).font(.callout.weight(.medium)).foregroundStyle(color)
        }
    }
}
