import SwiftUI

struct TodayView: View {
    let openLog: () -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingState = false
    @State private var choosingMenu = false
    @State private var showingSettings = false
    @State private var player: WorkoutSession?
    @State private var confirmingDiscard = false
    @State private var date = Date.now

    private var plan: WorkoutPlan { store.inProgress?.plan ?? store.recommendedPlan }
    private var resting: Bool { store.shouldRestToday }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                header
                if resting {
                    rest
                } else {
                    startSection
                }
                if !resting, store.inProgress == nil {
                    let hints = LocalCoachMessage.options(state: store.dailyState, plan: plan)
                    TrainingHint(hints: hints, hasRecord: !store.records.isEmpty)
                        .id(hints)
                }
                activity
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 35)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            date = .now
        }
        .onAppear { date = .now }

        .sheet(isPresented: $showingState) { DailyStateSheet() }
        .sheet(isPresented: $choosingMenu) { MenuPicker() }
        .sheet(item: $player) { started in
            WorkoutPlayerView(session: started, openLog: openLog)
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack { SettingsView() }
        }
        .alert("途中のメニューを破棄しますか？", isPresented: $confirmingDiscard) {
            Button("戻る", role: .cancel) {}
            Button("破棄する", role: .destructive) { store.discardWorkout() }
        } message: {
            Text("今の再開位置が消えます。これまでに完了した記録は残ります。")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            layout {
                Text("Re:Body")
                    .font(AppFont.extraBold(25, relativeTo: .title2))
                    .accessibilityAddTraits(.isHeader)
                Text(date, format: .dateTime.locale(Locale(identifier: "ja_JP")).month().day().weekday())
                    .font(AppFont.bold(15, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(AppColor.accentSoft, in: Circle())
            }
            .accessibilityLabel("設定")
        }
    }

    private func timerStatus(_ progress: IntervalTimer.Progress) -> String {
        let side = progress.secondSide ? "反対側" : "最初の側"
        let remaining = IntervalTimer.displaySeconds(progress.remaining)
        if remaining > 0 { return "\(side)・残り\(remaining)秒" }
        return progress.secondSide ? "両側の計測を完了" : "次は反対側から"
    }

    @ViewBuilder
    private var startSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TrainingCover(plan: plan, paused: store.inProgress != nil)
            stateButton
        }
        if let session = store.inProgress, let exercise = session.exercise {
            VStack(alignment: .leading, spacing: 11) {
                SectionHeading("\(session.round)周目の続き", subtitle: "\(exercise.name)　\(exercise.target)")
                if let progress = session.timerProgress {
                    Text(timerStatus(progress))
                        .font(AppFont.bold(16))
                        .foregroundStyle(AppColor.accent)
                }
                ProgressView(value: Double(session.position), total: Double(session.total))
                    .accessibilityLabel("メニューの進み具合")
                Text("\(session.position) / \(session.total) 種目を完了。再開位置はこの端末に保存しています。")
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
                startButton("続きから始める")
                discardButton
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                if store.dailyState.energy != .low { durations }
                VStack(alignment: .leading, spacing: 6) {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                        : AnyLayout(HStackLayout(spacing: 6))
                    layout {
                        Text("最初の種目")
                            .font(AppFont.extraBold(21, relativeTo: .title2))
                            .accessibilityAddTraits(.isHeader)
                        if !typeSize.isAccessibilitySize { Spacer() }
                        Button { choosingMenu = true } label: {
                            Label("見比べる", systemImage: "list.bullet")
                                .font(AppFont.bold(15, relativeTo: .subheadline))
                                .frame(minHeight: 44)
                        }
                        .accessibilityHint("目的ごとの全種目を見比べて選びます")
                    }
                    if let first = plan.exercises.first {
                        let row = typeSize >= .xxLarge
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                        row {
                            Text(first.name)
                                .font(AppFont.regular(16))
                                .fixedSize(horizontal: false, vertical: true)
                            if typeSize < .xxLarge { Spacer(minLength: 0) }
                            Text(first.target)
                                .font(AppFont.bold(16))
                                .foregroundStyle(AppColor.accent)
                                .layoutPriority(1)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                startButton("\(plan.type.durationLabel)を始める")
            }
        }
    }

    private func startButton(_ title: String) -> some View {
        Button {
            player = store.startWorkout()
        } label: {
            Label(title, systemImage: "play.fill")
        }
        .buttonStyle(PrimaryButtonStyle())
    }

    private var discardButton: some View {
        Button("途中のメニューを破棄", role: .destructive) { confirmingDiscard = true }
            .font(AppFont.regular(15, relativeTo: .subheadline))
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private var stateButton: some View {
        Button { showingState = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3")
                let state = store.dailyState
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(state.focus.title)
                        Text(state.energy.title)
                        Text(state.bodyStatus.title)
                    }
                } else {
                    Text("\(state.focus.title)・\(state.energy.title)・\(state.bodyStatus.title)")
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Text("変更")
                    .fixedSize()
            }
            .font(AppFont.bold(15, relativeTo: .subheadline))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("目的・体調を変える")
        .accessibilityValue("\(store.dailyState.focus.title)、\(store.dailyState.energy.title)、\(store.dailyState.bodyStatus.title)")
    }

    private var durations: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            ForEach(SessionType.allCases) { kind in
                let selected = plan.type == kind
                Button {
                    guard !selected else { return }
                    var state = store.dailyState
                    state.availableMinutes = kind.minutes
                    store.updateDailyState(state)
                } label: {
                    VStack(spacing: 3) {
                        Text(kind.durationLabel)
                            .font(AppFont.bold(18))
                        Text("\(kind.rounds)周")
                            .font(AppFont.regular(13, relativeTo: .caption))
                    }
                    .foregroundStyle(selected ? Color.white : AppColor.accent)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(selected ? AppColor.buttonFill : AppColor.accentSoft,
                                in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(kind.durationLabel)のトレーニング")
                .accessibilityValue("\(kind.rounds)周")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var rest: some View {
        VStack(alignment: .leading, spacing: 15) {
            Image(systemName: "leaf.fill")
                .font(.largeTitle)
                .foregroundStyle(AppColor.accent)
                .accessibilityHidden(true)
            Text("今日は休む日")
                .font(AppFont.extraBold(29))
            Text("痛みがある日は運動を休みましょう。痛みが続く、または強くなる場合は専門家に相談してください。")
                .font(AppFont.regular(16))
            Button("目的・体調を変える") { showingState = true }
                .buttonStyle(SecondaryButtonStyle())
            if store.inProgress != nil {
                Text("途中のメニューはこの端末に残っています。")
                    .font(AppFont.regular(14))
                discardButton
            }
        }
        .padding(.vertical, 22)
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Button(action: openLog) {
                HStack {
                    Text(store.completedToday ? "今日は完了" : "運動記録")
                        .foregroundStyle(.primary)
                        .font(AppFont.bold(18))
                    Spacer()
                    Text("今週 \(store.completedThisWeek)回")
                        .font(AppFont.bold(17))
                    Image(systemName: "chevron.right").imageScale(.small)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityHint("記録の画面に移動します")
            if store.completedThisWeek > 0 {
                WeekStrip(week: WorkoutWeek(containing: date, records: store.records))
            }
        }
    }
}

private struct TrainingHint: View {
    let hints: [String]
    let hasRecord: Bool
    @State private var seen: [String] = []
    @State private var loading = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "lightbulb")
                .foregroundStyle(AppColor.accent)
                .accessibilityHidden(true)
            Text(seen.last ?? hints.first ?? "")
                .font(AppFont.regular(15))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if hints.count > 1 {
                Button { loading = true } label: {
                    if loading {
                        ProgressView().frame(width: 44, height: 44)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .frame(width: 44, height: 44)
                    }
                }
                .accessibilityLabel("別のヒント")
                .disabled(loading)
            }
        }
        .task(id: loading) {
            guard loading else { return }
            let remaining = hints.dropFirst().filter { !seen.contains($0) }
            if let next = await LocalCoachService.next(from: remaining, hasRecord: hasRecord) {
                seen.append(next)
            } else {
                seen.removeAll()
            }
            loading = false
        }
    }
}

private struct TrainingCover: View {
    let plan: WorkoutPlan
    let paused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize >= .xxLarge {
                copy.padding(20)
            } else {
                Image("TrainingDay")
                    .resizable()
                    .scaledToFit()
                    .accessibilityHidden(true)
                    .overlay(alignment: .leading) {
                        GeometryReader { bounds in
                            copy
                                .frame(width: bounds.size.width * 0.46 - 16,
                                       height: bounds.size.height, alignment: .leading)
                                .padding(.leading, 16)
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.04, green: 0.27, blue: 0.26))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(paused ? "途中のメニュー" : plan.focus.title)
                .font(AppFont.bold(16))
                .foregroundStyle(Color(red: 1, green: 0.75, blue: 0.46))
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text("\(plan.type.minutes)")
                    .font(.system(size: 49, weight: .bold, design: .rounded)).monospacedDigit()
                Text(plan.type == .extended ? "分以上" : "分")
                    .font(AppFont.bold(17))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(plan.type.durationLabel)
            .minimumScaleFactor(0.72)
            .lineLimit(1)
            Text(plan.format)
                .font(AppFont.regular(14, relativeTo: .subheadline))
        }
        .foregroundStyle(.white)
    }
}
