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
            } header: {
                Text("通知")
            } footer: {
                switch store.reminderIssue {
                case .denied:
                    Text("iPhoneで通知がオフです。通知を許可してから、ここでリマインダーをオンにしてください。")
                case .missing:
                    Text("通知の予約が見つかりません。もう一度オンにしてください。")
                case .failed:
                    Text("通知を予約できませんでした。もう一度お試しください。")
                case nil:
                    Text("このiPhoneで、トレーニングの時間をお知らせします。")
                }
            }

            Section {
                Label(store.syncStatus.title, systemImage: store.hasCloudConfiguration ? "icloud" : "iphone")
                    .foregroundStyle(store.syncStatus == .connected ? AppColor.positive : .secondary)
            } header: {
                Text("データ")
            } footer: {
                if store.hasCloudConfiguration {
                    Text("今日の状態と完了した運動を同期します。再開位置の保存とヒントの作成はこのiPhoneで行います。")
                } else {
                    Text("設定と運動記録はこのiPhoneに保存します。ヒントも端末内で作ります。")
                }
            }

            Section {
                Text("LINE Seed JP")
                Text("© LY Corporation. SIL Open Font License 1.1")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(AppColor.caption)
            } header: {
                Text("フォント")
            }

            if store.hasCloudConfiguration {
                Section {
                    Text("「仲間」で共有をオンにすると、友達に表示名、活動日数、最終運動日が見えます。友達の通知を受け取るときは、通知先を識別するトークンをFirebaseに保存します。")
                        .font(AppFont.regular(14, relativeTo: .subheadline))
                        .foregroundStyle(AppColor.caption)
                } header: {
                    Text("プライバシー")
                }
            }

            Section {
                Link("プライバシーポリシー", destination: URL(string: "https://future-body-app-20260816.web.app/privacy")!)
                Link("サポート", destination: URL(string: "https://future-body-app-20260816.web.app/support")!)
            } header: {
                Text("ご案内")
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
