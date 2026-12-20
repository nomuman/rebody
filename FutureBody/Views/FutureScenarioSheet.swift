import SwiftUI

struct FutureScenarioSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("どこを鍛えたいですか？")
                        .font(AppFont.extraBold(27, relativeTo: .title))

                    scenario(title: "お腹まわり", detail: "体幹を使う動きに、上半身や脚の種目を組み合わせます。", color: AppColor.accentSoft, icon: "tshirt")
                    scenario(title: "胸と腕", detail: "腕立て伏せなど、手で身体を支える種目が中心です。", color: Color(uiColor: .secondarySystemBackground), icon: "figure.strengthtraining.functional")
                    scenario(title: "脚と体幹", detail: "しゃがむ動きや片脚で支える動きを取り入れます。", color: Color(uiColor: .tertiarySystemBackground), icon: "figure.run")
                    scenario(title: "全身", detail: "上半身と下半身をバランスよく使います。", color: AppColor.warm.opacity(0.35), icon: "figure.walk")

                    Text("「今日」で目的と体調の欄をタップして選べます。")
                        .font(AppFont.regular(14, relativeTo: .subheadline))
                        .foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle("目的別のメニュー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func scenario(title: String, detail: String, color: Color, icon: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .semibold))
                .frame(width: 60, height: 60)
                .background(color)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(AppFont.bold(18, relativeTo: .headline))
                Text(detail)
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}
