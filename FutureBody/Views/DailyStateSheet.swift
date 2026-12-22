import SwiftUI

struct DailyStateSheet: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft = DailyState()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("目的", selection: $draft.focus) {
                        ForEach(FocusArea.allCases) { focus in
                            Text(focus.title).tag(focus)
                        }
                    }
                    .pickerStyle(.menu)
                } footer: {
                    Text(draft.focus.detail)
                }

                Section {
                    if draft.energy == .low {
                        Text("疲れている日は2分")
                    } else {
                        Picker("使える時間", selection: $draft.availableMinutes) {
                            ForEach(SessionType.allCases) { type in
                                Text(type.durationLabel).tag(type.minutes)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                } header: {
                    Text("使える時間")
                } footer: {
                    if store.inProgress != nil {
                        Text("目的と時間の変更は次のメニューから反映します。")
                    }
                }

                Section {
                    Picker("体力", selection: $draft.energy) {
                        ForEach(EnergyLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }

                    Picker("痛み・違和感", selection: $draft.bodyStatus) {
                        ForEach(BodyStatus.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                } footer: {
                    Text("痛みがある日は休みます。違和感が出たら中止してください。")
                }

                Section {
                    Toggle("途中で中断しそう", isOn: $draft.interruptionRisk)
                } footer: {
                    Text("再開のヒントを優先します。オフでも再開できます。")
                }
            }
            .font(AppFont.regular(16, relativeTo: .body))
            .navigationTitle("今日の状態")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.updateDailyState(draft)
                        dismiss()
                    }
                    .font(AppFont.bold(16, relativeTo: .body))
                }
            }
            .onAppear {
                draft = store.dailyState
            }
        }
    }
}
