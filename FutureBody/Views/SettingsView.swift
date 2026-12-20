import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var reminderRequestInProgress = false
    @State private var reminderFailed = false
    @State private var showingDeleteConfirmation = false
    @State private var deletingData = false
    @State private var showingDeleteSuccess = false
    @State private var showingDeleteError = false

    var body: some View {
        Form {
            Section {
                Toggle("毎日20:50に通知", isOn: Binding(
                    get: { store.reminderEnabled },
                    set: { enabled in
                        if enabled {
                            reminderRequestInProgress = true
                            Task {
                                reminderFailed = !(await store.requestReminderPermission())
                                reminderRequestInProgress = false
                            }
                        } else {
                            store.disableReminder()
                        }
                    }
                ))
                .disabled(reminderRequestInProgress || deletingData)
            } header: {
                Text("通知")
            } footer: {
                if reminderFailed {
                    Text("通知を登録できませんでした。iPhoneの「設定」で通知を許可してから、もう一度お試しください。")
                } else {
                    Text("このiPhoneで、トレーニングの時間をお知らせします。")
                }
            }

            Section {
                Label(store.syncStatus.title, systemImage: store.syncStatus == .connected ? "checkmark.icloud" : "icloud")
                    .foregroundStyle(store.syncStatus == .connected ? AppColor.positive : .secondary)
            } header: {
                Text("データ")
            } footer: {
                Text("同期時は、今日の状態と運動記録を匿名アカウントに保存します。コーチの文章はこのiPhone内で作ります。")
            }

            Section {
                Text("LINE Seed JP")
                Text("© LY Corporation. SIL Open Font License 1.1")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            } header: {
                Text("フォント")
            }

            Section {
                Text("「仲間」で共有をオンにすると、友達に表示名、活動日数、最終運動日が見えます。友達の通知を受け取るときは、通知先を識別するトークンをFirebaseに保存します。")
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(.secondary)
            } header: {
                Text("プライバシー")
            }

            Section {
                Link("プライバシーポリシー", destination: URL(string: "https://future-body-app-20260816.web.app/privacy")!)
                Link("サポート", destination: URL(string: "https://future-body-app-20260816.web.app/support")!)
            } header: {
                Text("ご案内")
            }

            Section {
                Button("アカウントとデータを削除", role: .destructive) {
                    showingDeleteConfirmation = true
                }
                .disabled(deletingData)

                Text("匿名アカウント、同期した記録、端末内の記録を削除します。この操作は元に戻せません。")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            } header: {
                Text("アカウントとデータ")
            }
        }
        .font(AppFont.regular(16, relativeTo: .body))
        .navigationTitle("設定")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") {
                    dismiss()
                }
            }
        }
        .confirmationDialog("アカウントとデータを削除しますか？", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("削除する", role: .destructive) {
                deleteData()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("匿名アカウント、同期データ、端末内の記録をすべて削除します。")
        }
        .alert("削除しました", isPresented: $showingDeleteSuccess) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("アカウントと記録を削除しました。")
        }
        .alert("削除できませんでした", isPresented: $showingDeleteError) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("通信を確認して、もう一度お試しください。端末内の記録はまだ削除されていません。")
        }
    }

    private func deleteData() {
        deletingData = true
        Task {
            do {
                try await store.deleteAllData()
                await MainActor.run {
                    deletingData = false
                    showingDeleteSuccess = true
                }
            } catch {
                await MainActor.run {
                    deletingData = false
                    showingDeleteError = true
                }
            }
        }
    }
}
