import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var reminderRequestInProgress = false
    @State private var showingDeleteConfirmation = false
    @State private var deletingData = false
    @State private var showingDeleteSuccess = false
    @State private var showingDeleteError = false

    private var deletionScope: String {
        store.hasCloudConfiguration
            ? "匿名アカウント、同期した記録、このiPhoneの記録と再開位置を削除します。"
            : "このiPhoneの運動記録、再開位置、リマインダーなどの設定を削除します。"
    }

    var body: some View {
        Form {
            Section {
                Toggle("毎日20:50に通知", isOn: Binding(
                    get: { store.reminderEnabled },
                    set: { enabled in
                        if enabled {
                            reminderRequestInProgress = true
                            Task {
                                _ = await store.requestReminderPermission()
                                reminderRequestInProgress = false
                            }
                        } else {
                            store.disableReminder()
                        }
                    }
                ))
                .disabled(reminderRequestInProgress || deletingData || store.reminderIssue == .denied)
                if store.reminderIssue == .denied,
                   let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    Link("iPhoneの通知設定を開く", destination: url)
                }
            } footer: {
                switch store.reminderIssue {
                case .denied:
                    Text("iPhoneで通知を許可してから、ここでオンにしてください。")
                case .missing:
                    Text("通知が未設定です。もう一度オンにしてください。")
                case .failed:
                    Text("通知を設定できません。もう一度お試しください。")
                case nil:
                    EmptyView()
                }
            }

            Section {
                Label(store.syncStatus.title, systemImage: store.hasCloudConfiguration ? "icloud" : "iphone")
                    .foregroundStyle(store.syncStatus == .connected ? AppColor.positive : .secondary)
            } header: {
                Text("データ")
            } footer: {
                if store.hasCloudConfiguration {
                    Text("今日の状態と運動記録を同期します。再開位置とヒントは端末内のみです。")
                }
            }

            if store.hasCloudConfiguration {
                Section {
                    Text("「仲間」で共有すると、友達に表示名・運動日数・最終運動日が見えます。友達の通知を受け取る場合は、通知先のトークンをFirebaseに保存します。")
                        .font(AppFont.regular(14, relativeTo: .subheadline))
                        .foregroundStyle(AppColor.caption)
                } header: {
                    Text("プライバシー")
                }
            }

            Section {
                Link("プライバシーポリシー", destination: URL(string: "https://future-body-app-20260816.web.app/privacy")!)
                Link("サポート", destination: URL(string: "https://future-body-app-20260816.web.app/support")!)
                DisclosureGroup("使用フォント") {
                    Text("LINE Seed JP")
                    Text("© LY Corporation. SIL Open Font License 1.1")
                        .font(AppFont.regular(13, relativeTo: .caption))
                        .foregroundStyle(AppColor.caption)
                }
            }

            Section {
                Button(store.hasCloudConfiguration ? "アカウントとデータを削除" : "このiPhoneの記録と設定を削除", role: .destructive) {
                    showingDeleteConfirmation = true
                }
                .disabled(deletingData)

                Text(deletionScope)
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(AppColor.caption)
            } header: {
                Text(store.hasCloudConfiguration ? "アカウントとデータ" : "データの削除")
            }
        }
        .font(AppFont.regular(16, relativeTo: .body))
        .task(id: scenePhase) {
            if scenePhase == .active { await store.refreshReminderStatus() }
        }
        .navigationTitle("設定")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") {
                    dismiss()
                }
            }
        }
        .alert("削除しますか？ この操作は元に戻せません。", isPresented: $showingDeleteConfirmation) {
            Button("削除する", role: .destructive) {
                deleteData()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text(deletionScope)
        }
        .alert("削除しました", isPresented: $showingDeleteSuccess) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(store.hasCloudConfiguration ? "アカウントと記録を削除しました。" : "このiPhoneの記録と設定を削除しました。")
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
