import SwiftUI

struct TeamView: View {
    @StateObject private var friends = FriendsStore()
    @State private var displayNameDraft = ""
    @State private var inviteCode = ""
    @State private var codeToAccept = ""
    @State private var showingInviteCode = false
    @State private var processingInvite = false
    @State private var showingError = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                identityCard
                inviteCard
                notificationCard
                if friends.isLoading || !friends.friends.isEmpty {
                    friendsList
                }
            }
            .padding(20)
        }
        .navigationTitle("仲間")
        .refreshable { await refreshFriends() }
        .task { await refreshFriends() }
        .onChange(of: friends.errorMessage) { _, value in
            showingError = value != nil
        }
        .alert("仲間の操作を完了できませんでした", isPresented: $showingError) {
            Button("閉じる") {
                friends.errorMessage = nil
            }
        } message: {
            Text(friends.errorMessage ?? "")
        }
        .sheet(isPresented: $showingInviteCode) {
            inviteCodeSheet
                .presentationDetents([.height(300)])
        }
    }

    private func refreshFriends() async {
        let previous = friends.displayName
        await friends.reload()
        if displayNameDraft.isEmpty || displayNameDraft == previous {
            displayNameDraft = friends.displayName
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading("表示名", subtitle: "活動の共有をオンにすると、友達にこの名前が見えます。")
            HStack(spacing: 10) {
                TextField("表示名", text: $displayNameDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(AppFont.regular(16, relativeTo: .body))
                Button("保存") {
                    Task { await friends.saveDisplayName(displayNameDraft) }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(displayNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .cardSurface()
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading("友達を招待", subtitle: "コードは24時間以内に1人だけ使えます。")

            Button {
                processingInvite = true
                Task {
                    defer { processingInvite = false }
                    if let code = await friends.createInviteCode() {
                        inviteCode = code
                        showingInviteCode = true
                    }
                }
            } label: {
                Label("招待コードを作る", systemImage: "person.badge.plus")
            }
            .buttonStyle(PrimaryButtonStyle())

            Divider()

            Text("招待を受けたら")
                .font(AppFont.bold(16))
            TextField("届いた8文字のコード", text: $codeToAccept)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .font(AppFont.regular(16, relativeTo: .body))

            let valid = FriendsStore.invite(codeToAccept) != nil
            if !codeToAccept.isEmpty && !valid {
                Text("英字と2〜9の数字で8文字です。")
                    .font(AppFont.regular(14, relativeTo: .subheadline))
            }
            Button("友達を追加") {
                processingInvite = true
                Task {
                    if await friends.acceptInviteCode(codeToAccept) { codeToAccept = "" }
                    processingInvite = false
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!valid)
        }
        .disabled(processingInvite)
        .cardSurface()
    }

    private var notificationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("活動を友達に共有", isOn: Binding(
                get: { friends.sharingEnabled },
                set: { enabled in
                    Task { await friends.setSharingEnabled(enabled) }
                }
            ))
            .font(AppFont.bold(16, relativeTo: .body))

            Text("表示名、連続・累計・直近7日の運動日数、最終運動日を共有します。通知を希望する友達には、運動の完了も届きます。体調や種目は共有しません。")
                .font(AppFont.regular(13, relativeTo: .caption))
                .foregroundStyle(.secondary)

            Divider()

            Toggle("友達の完了を知らせる", isOn: Binding(
                get: { friends.notificationsEnabled },
                set: { enabled in
                    Task { await friends.setNotificationsEnabled(enabled) }
                }
            ))
            .font(AppFont.bold(16, relativeTo: .body))

            Text("友達がその日のトレーニングを終えたら、1日1回だけ通知します。")
                .font(AppFont.regular(13, relativeTo: .caption))
                .foregroundStyle(.secondary)
        }
        .cardSurface()
    }

    private var friendsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading("友達の活動", subtitle: "運動日数は友達が最後に記録した時点の集計です。")

            if friends.isLoading && friends.friends.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(friends.friends) { friend in
                    FriendActivityCard(friend: friend) {
                        Task { await friends.remove(friend) }
                    }
                }
            }
        }
        .cardSurface()
    }

    private var inviteCodeSheet: some View {
        VStack(spacing: 18) {
            Text("このコードを友達に送ってください")
                .font(AppFont.bold(18, relativeTo: .headline))
            Text(inviteCode)
                .font(AppFont.extraBold(34, relativeTo: .title))
                .tracking(5)
                .foregroundStyle(AppColor.accent)
            Text("24時間有効です。")
                .font(AppFont.regular(14, relativeTo: .body))
                .foregroundStyle(.secondary)
            ShareLink(item: inviteCode) {
                Label("コードを共有", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
    }
}

private struct FriendActivityCard: View {
    let friend: FriendProfile
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(friend.displayName)
                        .font(AppFont.bold(18, relativeTo: .headline))
                    Text(friend.lastWorkoutLabel)
                        .font(AppFont.regular(13, relativeTo: .subheadline))
                        .foregroundStyle(friend.lastWorkoutDate == Self.todayKey ? AppColor.accent : .secondary)
                }
                Spacer()
                Menu {
                    Button("友達を解除", role: .destructive, action: remove)
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.secondary)
                }
            }

            if friend.activityVisible {
                HStack(spacing: 0) {
                    metric("連続", value: "\(friend.currentStreakDays)日")
                    Divider().frame(height: 34)
                    metric("累計", value: "\(friend.totalWorkoutDays)日")
                    Divider().frame(height: 34)
                    metric("直近7日", value: "\(friend.weeklyWorkoutDays)日")
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(AppFont.regular(12, relativeTo: .caption))
                .foregroundStyle(.secondary)
            Text(value)
                .font(AppFont.bold(16, relativeTo: .body))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
    }

    private static var todayKey: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Tokyo")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
