import SwiftUI

struct WorkoutPlayerView: View {
    let plan: WorkoutPlan
    let openLog: () -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var completed = false
    @State private var showingExit = false
    @State private var timer: IntervalTimer?
    @State private var pending: Move?

    private enum Move { case previous, next, reset }

    init(session: WorkoutSession, openLog: @escaping () -> Void) {
        plan = session.plan
        self.openLog = openLog
        _timer = State(initialValue: session.timer)
    }

    var body: some View {
        NavigationStack {
            Group {
                if completed {
                    completion
                } else if !store.shouldRestToday, let session = store.inProgress, let exercise = session.exercise {
                    workout(session, exercise)
                        .id(session.position)
                        .interactiveDismissDisabled()
                } else {
                    ContentUnavailableView {
                        Label("トレーニングを停止しました", systemImage: "pause.circle")
                    } actions: {
                        Button("今日に戻る") { dismiss() }
                    }
                }
            }
            .navigationTitle(completed ? "完了" : "\(plan.focus.title)・\(plan.type.durationLabel)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !completed && store.inProgress != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("中断") { showingExit = true }
                    }
                }
            }
            .alert("運動を中断しますか？", isPresented: $showingExit) {
                Button("後で続ける") { dismiss() }
                Button("破棄して終了", role: .destructive) {
                    store.discardWorkout()
                    dismiss()
                }
                Button("運動に戻る", role: .cancel) {}
            } message: {
                Text("「後で続ける」で種目と残り時間をこのiPhoneに保存します。")
            }
        }
    }

    private func workout(_ session: WorkoutSession, _ exercise: Exercise) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        if plan.rounds > 1 {
                            Text("\(session.round)周目（全\(plan.rounds)周）")
                            Spacer()
                        }
                        Text("種目 \(session.position + 1) / \(session.total)")
                    }
                    .font(AppFont.bold(14, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
                    HStack(spacing: 4) {
                        ForEach(0..<session.total, id: \.self) { step in
                            Capsule()
                                .fill(step < session.position ? AppColor.accent :
                                        (step == session.position ? AppColor.warm : AppColor.accentSoft))
                                .frame(height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(exercise.name)
                        .font(AppFont.extraBold(28))
                        .accessibilityAddTraits(.isHeader)
                    Label(exercise.purpose, systemImage: exercise.systemImage)
                        .font(AppFont.regular(15))
                        .foregroundStyle(AppColor.caption)
                }

                if let clock = Binding($timer) {
                    SideTimer(
                        timer: clock,
                        paused: showingExit,
                        reset: { request(.reset, from: session) },
                        save: { store.rememberTimer($0, from: session) }
                    )
                } else {
                    HStack {
                        Text("目標")
                            .font(AppFont.bold(16))
                        Spacer()
                        Text(exercise.target)
                            .font(AppFont.extraBold(28, relativeTo: .title))
                            .monospacedDigit()
                    }
                    .foregroundStyle(AppColor.accent)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 13)
                    .background(AppColor.accentSoft, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityElement(children: .combine)
                }
                directions(exercise)
                if let next = session.nextExercise {
                    Divider()
                    Text("次は \(next.name)　\(next.target)")
                        .font(AppFont.bold(15))
                        .foregroundStyle(AppColor.accent)
                }
                Text("余力を残し、痛みや違和感が出たら中止してください。")
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            controls(session)
        }
    }

    private func directions(_ exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("やり方")
                .font(AppFont.bold(19))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(exercise.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 13) {
                    Text("\(index + 1)")
                        .font(AppFont.bold(17))
                        .monospacedDigit()
                        .foregroundStyle(AppColor.accent)
                        .accessibilityHidden(true)
                    Text(step)
                        .font(AppFont.regular(16))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Label {
                Text(exercise.keyPoint)
                    .font(AppFont.bold(15))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "lightbulb")
            }
            .foregroundStyle(AppColor.accent)
        }
    }

    private func controls(_ session: WorkoutSession) -> some View {
        HStack(spacing: 12) {
            if session.position > 0 {
                Button { request(.previous, from: session) } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 48, height: 48)
                        .background(AppColor.accentSoft, in: Circle())
                }
                .accessibilityLabel("前の種目に戻る")
            }
            Button {
                request(.next, from: session)
            } label: {
                Label(nextAction(session), systemImage: session.nextExercise == nil ? "checkmark" : "arrow.right")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .alert("途中の計測を取り消しますか？", isPresented: Binding(
            get: { pending != nil },
            set: { if !$0 { pending = nil } }
        ), presenting: pending) { move in
            Button(actionName(move, session), role: .destructive) {
                perform(move, from: session)
            }
            Button("計測に戻る", role: .cancel) {}
        } message: { _ in
            Text("一時停止中です。取り消すと最初の側から計り直します。")
        }
    }

    private func actionName(_ move: Move, _ session: WorkoutSession) -> String {
        switch move {
        case .previous: return "前の種目に戻る"
        case .next: return nextAction(session)
        case .reset: return "最初から計り直す"
        }
    }

    private func request(_ move: Move, from session: WorkoutSession) {
        let now = ProcessInfo.processInfo.systemUptime
        if var clock = timer, clock.hasUnfinishedTime(at: now) {
            clock.pause(at: now)
            timer = clock
            store.rememberTimer(clock, from: session)
            pending = move
        } else {
            perform(move, from: session)
        }
    }

    private func perform(_ move: Move, from step: WorkoutSession) {
        guard let session = store.inProgress, session.id == step.id, session.position == step.position else { return }
        switch move {
        case .previous:
            store.previous(from: session)
        case .next:
            if store.advance(from: session) { completed = true }
        case .reset:
            timer?.reset()
            if let timer { store.rememberTimer(timer, from: session) }
        }
        timer = store.inProgress?.timer
    }

    private func nextAction(_ session: WorkoutSession) -> String {
        if session.nextExercise == nil { return "完了して記録" }
        if (session.position + 1).isMultiple(of: plan.exercises.count) { return "次の周へ" }
        return "次の種目へ"
    }

    private var completion: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: "checkmark.circle.fill")
                    .font(AppFont.regular(65, relativeTo: .largeTitle))
                    .foregroundStyle(AppColor.accent)
                    .accessibilityHidden(true)
                Text("今日の運動を記録しました")
                    .font(AppFont.extraBold(26))
                Text("\(plan.title)\n\(plan.format)")
                    .font(AppFont.bold(17))
                    .foregroundStyle(AppColor.caption)
                Divider()
                Text("今週 \(store.completedThisWeek)回　累計 \(store.totalCompleted)回")
                    .font(AppFont.bold(18))
                    .foregroundStyle(AppColor.accent)
                Button("記録を見る") {
                    dismiss()
                    openLog()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("今日に戻る") { dismiss() }
                    .frame(minHeight: 44)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
            .padding(.top, 42)
            .padding(.horizontal, 24)
        }
    }
}

private struct SideTimer: View {
    @Binding var timer: IntervalTimer
    let paused: Bool
    let reset: () -> Void
    let save: (IntervalTimer) -> Void
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize

    private func pause() {
        timer.pause(at: now)
        save(timer)
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.2, paused: !timer.running(at: now))) { _ in
            let time = now
            let remaining = timer.remaining(at: time)
            let running = timer.running(at: time)
            let resume = timer.progress != nil
            let seconds = timer.seconds
            let secondSide = timer.secondSide
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(secondSide ? "反対側" : "片側ずつ")
                        .font(AppFont.bold(16))
                    Spacer()
                    Text("\(remaining)秒")
                        .monospacedDigit()
                        .font(AppFont.extraBold(28))
                        .accessibilityLabel("残り\(remaining)秒")
                }
                ProgressView(value: Double(remaining), total: Double(seconds))
                    .accessibilityHidden(true)
                if remaining == 0 {
                    Text(secondSide ? "両側の計測が終わりました。" : "反対側の姿勢をとってください。")
                        .font(AppFont.regular(15))
                }
                let actions = typeSize >= .xxLarge
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 8))
                actions {
                    if remaining > 0 {
                        Button {
                            if running { pause() } else { timer.start(at: now) }
                        } label: {
                            Label(running ? "一時停止" : (resume ? "再開" : "計測開始"),
                                  systemImage: running ? "pause.fill" : "play.fill")
                        }
                    } else if !secondSide {
                        Button("反対側を始める") {
                            timer.startOtherSide(at: now)
                            save(timer)
                        }
                    }
                    if !running && resume {
                        if typeSize < .xxLarge && (!secondSide || remaining > 0) { Spacer(minLength: 0) }
                        Button("リセット", action: reset)
                    }
                }
                .font(AppFont.bold(16))
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .foregroundStyle(AppColor.accent)
            .padding(16)
            .background(AppColor.accentSoft, in: RoundedRectangle(cornerRadius: 16))
            .onChange(of: remaining) { _, value in
                if value == 0 { pause() }
            }
        }
        .onChange(of: paused) { _, value in
            if value { pause() }
        }
        .onChange(of: phase) { _, state in
            if state != .active { pause() }
        }
    }
}
