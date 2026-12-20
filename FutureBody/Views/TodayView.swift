import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var showingState = false
    @State private var showingFuture = false
    @State private var showingWorkout = false
    @State private var showingSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !store.shouldRestToday {
                    header
                    durationChooser
                }
                recommendationCard
                if !store.shouldRestToday {
                    coachCard
                }
                weeklyCard
                futureCard
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Re:Body")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: store.dailyState) {
            await store.refreshCoachMessage()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("設定")
            }
        }
        .sheet(isPresented: $showingState) {
            DailyStateSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingFuture) {
            FutureScenarioSheet()
        }
        .sheet(isPresented: $showingWorkout) {
            WorkoutPlayerView(plan: store.recommendedPlan)
                .environmentObject(store)
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
                    .environmentObject(store)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(store.completedToday ? "今日のトレーニング完了" : "今日のトレーニング")
                .font(AppFont.extraBold(26, relativeTo: .title))

            Button {
                showingState = true
            } label: {
                Label(stateSummary, systemImage: "slider.horizontal.3")
                    .font(AppFont.bold(15, relativeTo: .body))
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("目的・体調を変える")
            .accessibilityValue(stateSummary)
        }
    }

    private var durationChooser: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading("今日は何分？")

            HStack(spacing: 8) {
                durationOption(minutes: 2, title: "2分", subtitle: "1周")
                durationOption(minutes: 10, title: "10分", subtitle: "2周")
                durationOption(minutes: 15, title: "15分以上", subtitle: "3周")
            }

            if store.dailyState.energy == .low && selectedDuration > 2 {
                Label("疲れている日のおすすめは2分です", systemImage: "heart.text.square")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            }
        }
        .cardSurface()
    }

    private func durationOption(minutes: Int, title: String, subtitle: String) -> some View {
        let isSelected = selectedDuration == minutes

        return Button {
            chooseDuration(minutes)
        } label: {
            VStack(spacing: 4) {
                Text(title)
                    .font(AppFont.bold(18, relativeTo: .headline))
                Text(subtitle)
                    .font(AppFont.regular(11, relativeTo: .caption))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? .white : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(isSelected ? AppColor.buttonFill : Color(uiColor: .tertiarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)のトレーニング")
        .accessibilityValue(isSelected ? "選択中" : "未選択")
    }

    private var futureCard: some View {
        Button {
            showingFuture = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(AppColor.warm)
                        .frame(width: 72, height: 72)
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("目的別のメニュー")
                        .font(AppFont.bold(18, relativeTo: .headline))
                    Text("お腹、胸と腕、脚と体幹、全身")
                        .font(AppFont.regular(14, relativeTo: .subheadline))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardSurface()
        .accessibilityHint("未来の自分のイメージを表示します")
    }

    private var coachCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(store.coachSource == .onDevice ? "iPhone内のAIコーチ" : "今日のコーチ", systemImage: "sparkles")
                    .font(AppFont.bold(16, relativeTo: .headline))
                Spacer()
                Button {
                    Task {
                        await store.refreshCoachMessage(force: true)
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("コーチのひとことを更新")
            }

            Text(store.coachMessage)
                .font(AppFont.regular(15, relativeTo: .body))
                .foregroundStyle(.primary)

            Text(store.coachSource == .onDevice ? "今日の体調と最近の記録から、このiPhoneで作りました" : "今日の体調に合わせたヒントです")
                .font(AppFont.regular(12, relativeTo: .caption))
                .foregroundStyle(.secondary)
        }
        .cardSurface()
    }

    private var recommendationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.shouldRestToday {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(AppColor.accent)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("今日は休む日")
                            .font(AppFont.bold(20, relativeTo: .title3))
                        Text("痛みがある日は、筋トレをしなくて大丈夫です。")
                            .font(AppFont.regular(14, relativeTo: .subheadline))
                            .foregroundStyle(.secondary)
                    }
                }

                Button("目的・体調を変える") {
                    showingState = true
                }
                .buttonStyle(SecondaryButtonStyle())

                Text("痛みが続く、または強くなる場合は運動をせず、専門家に相談してください。")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            } else {
                let plan = store.recommendedPlan
                VStack(alignment: .leading, spacing: 7) {
                    Text(plan.format)
                        .font(AppFont.bold(14, relativeTo: .subheadline))
                        .foregroundStyle(AppColor.accent)
                    Text(plan.title)
                        .font(AppFont.bold(21, relativeTo: .title3))
                    Text(plan.exercises.map(\.name).joined(separator: "、"))
                        .font(AppFont.regular(15, relativeTo: .body))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    showingWorkout = true
                } label: {
                    Label("\(store.recommendedPlan.type.durationLabel)を始める", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .cardSurface()
    }

    private var weeklyCard: some View {
        HStack(spacing: 16) {
            ProgressRing(progress: min(Double(store.completedThisWeek) / 3, 1))

            VStack(alignment: .leading, spacing: 4) {
                Text(store.completedToday ? "今日の運動を記録しました" : "今週の運動")
                    .font(AppFont.bold(17, relativeTo: .headline))
                Text("\(store.completedThisWeek) / 3回")
                    .font(AppFont.extraBold(25, relativeTo: .title2))
                Text("メニューを最後まで終えると1回に数えます")
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            }
        }
        .cardSurface()
    }

    private var stateSummary: String {
        "\(store.dailyState.focus.title) · \(store.dailyState.energy.title) · \(store.dailyState.bodyStatus.title)　変更"
    }

    private var selectedDuration: Int {
        switch store.dailyState.availableMinutes {
        case ...2:
            return 2
        case 3..<15:
            return 10
        default:
            return 15
        }
    }

    private func chooseDuration(_ minutes: Int) {
        var state = store.dailyState
        state.availableMinutes = minutes
        store.updateDailyState(state)
    }
}

struct ProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppColor.accentSoft, lineWidth: 9)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(AppColor.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "figure.strengthtraining.traditional")
                .foregroundStyle(AppColor.accent)
        }
        .frame(width: 66, height: 66)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("今週のトレーニング進捗")
        .accessibilityValue("\(Int(progress * 100))パーセント")
    }
}
