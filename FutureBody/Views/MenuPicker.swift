import SwiftUI

struct MenuPicker: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(store.menuOptions) { plan in
                let selected = plan.focus == store.dailyState.focus
                Button {
                    store.selectMenu(plan)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(plan.focus.title)
                                .font(AppFont.bold(18, relativeTo: .headline))
                            Spacer()
                            if selected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(AppColor.accent)
                            }
                        }
                        Text(plan.exercises.map(\.name).joined(separator: "、"))
                            .font(AppFont.regular(15))
                            .foregroundStyle(AppColor.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            .listStyle(.plain)
            .navigationTitle("\(store.recommendedPlan.type.durationLabel)のメニューを選ぶ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}
