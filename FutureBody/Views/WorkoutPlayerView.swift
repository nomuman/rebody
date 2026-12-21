import SwiftUI

struct WorkoutPlayerView: View {
    let plan: WorkoutPlan
    let openLog: () -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var completed = false
    @State private var showingExit = false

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
            .confirmationDialog("今の種目から再開できます", isPresented: $showingExit, titleVisibility: .visible) {
                Button("後で続ける") { dismiss() }
                Button("破棄して終了", role: .destructive) {
                    store.discardWorkout()
                    dismiss()
                }
                Button("運動に戻る", role: .cancel) {}
            } message: {
                Text("再開位置とタイマーの残り時間はこの端末に保存します。途中の運動は完了回数に含みません。")
            }
        }
    }

    private func workout(_ session: WorkoutSession, _ exercise: Exercise) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(plan.rounds == 1 ? "今日のメニュー" : "\(session.round)周目（全\(plan.rounds)周）")
                        Spacer()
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

                if let timer = session.timer {
                    SideTimer(timer: timer, paused: showingExit) { current in
                        store.rememberTimer(current, from: session)
                    }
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
                Text("余裕を残せる回数で止めてください。痛みや違和感が出たら中止しましょう。")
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
                        .font(.headline.monospacedDigit())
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
                Button { store.previous(from: session) } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 48, height: 48)
                        .background(AppColor.accentSoft, in: Circle())
                }
                .accessibilityLabel("前の種目に戻る")
            }
            Button {
                if store.advance(from: session) { completed = true }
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
                    .font(.system(size: 65))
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
    let paused: Bool
    let save: (IntervalTimer) -> Void
    @Environment(\.scenePhase) private var phase
    @State private var timer: IntervalTimer

    init(timer: IntervalTimer, paused: Bool, save: @escaping (IntervalTimer) -> Void) {
        self.paused = paused
        self.save = save
        _timer = State(initialValue: timer)
    }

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
                    Text(secondSide ? "反対側" : "片側ずつ \(seconds)秒")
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
                    Text(secondSide ? "両側の計測が終わりました。" : "反対側の姿勢をとってから始めてください。")
                        .font(AppFont.regular(15))
                }
                HStack {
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
                    Spacer()
                    Button("リセット") {
                        timer.reset()
                        save(timer)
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
