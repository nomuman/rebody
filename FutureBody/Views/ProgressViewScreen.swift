import SwiftUI

struct ProgressViewScreen: View {
    let planToday: () -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedWeek: Date?
    @State private var today = Date.now
    @State private var selectedRecord: WorkoutRecord?

    var body: some View {
        let week = WorkoutWeek(containing: selectedWeek ?? today, records: store.records)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !store.records.isEmpty {
                    weekPicker(week)
                    WeekStrip(week: week)
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                    layout {
                        metric("運動した日", "\(week.activeDays)日")
                        metric("この週の完了", "\(week.records.count)回")
                        metric("累計", "\(store.totalCompleted)回")
                    }
                    Divider()
                }
                if week.records.isEmpty {
                    emptyWeek
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("完了したメニュー")
                            .font(AppFont.bold(20, relativeTo: .title3))
                        Text("時間はメニューの目安です。")
                            .font(AppFont.regular(14, relativeTo: .subheadline))
                            .foregroundStyle(AppColor.caption)
                    }
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(week.records) { record in
                            Button { selectedRecord = record } label: {
                                recordRow(record)
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .onAppear { today = .now }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = .now
        }
        .navigationTitle("運動記録")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if selectedWeek != nil { Button("今週") { selectedWeek = nil } }
            }
        }
        .sheet(item: $selectedRecord) { record in
            CompletedWorkout(record: record)
        }
    }

    private func weekPicker(_ week: WorkoutWeek) -> some View {
        HStack {
            Button { selectedWeek = week.previous } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("前の週")
            .disabled(!store.records.contains { $0.completedAt < week.start })
            Spacer(minLength: 1)
            VStack(spacing: 3) {
                Text(week.start, format: .dateTime.locale(Locale(identifier: "ja_JP")).year())
                    .font(AppFont.regular(13, relativeTo: .caption))
                    .foregroundStyle(AppColor.caption)
                if let last = week.days.last {
                    let format = Date.FormatStyle.dateTime.locale(Locale(identifier: "ja_JP")).month().day()
                    let first = week.start.formatted(format)
                    let end = last.date.formatted(format)
                    ViewThatFits(in: .horizontal) {
                        Text("\(first)〜\(end)").fixedSize()
                        Text("\(first)から\n\(end)まで")
                    }
                    .font(AppFont.bold(18))
                    .multilineTextAlignment(.center)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 1)
            Button {
                let current = WorkoutWeek(containing: today, records: []).start
                selectedWeek = week.next >= current ? nil : week.next
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("次の週")
            .disabled(week.next > today)
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        return layout {
            Text(title)
                .font(AppFont.regular(13, relativeTo: .caption))
                .foregroundStyle(AppColor.caption)
            if typeSize.isAccessibilitySize { Spacer(minLength: 2) }
            Text(value)
                .font(AppFont.extraBold(25, relativeTo: .title2))
                .monospacedDigit()
                .foregroundStyle(AppColor.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var emptyWeek: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeading(store.records.isEmpty ? "まだ記録がありません" : "この週の記録はありません")
            if let last = store.lastCompletedDate, last <= today {
                Button("最後に運動した週を見る") {
                    selectedWeek = last
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Button(store.shouldRestToday ? "今日の状態を見る" : "今日のメニューを見る", action: planToday)
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func recordRow(_ record: WorkoutRecord) -> some View {
        let plan = WorkoutCatalog.all.first { $0.id == record.planID }
        return HStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(AppFont.regular(22, relativeTo: .title2))
                .foregroundStyle(AppColor.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(record.completedAt, format: .dateTime.locale(Locale(identifier: "ja_JP"))
                    .month().day().weekday().hour().minute())
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
                Text(plan?.title ?? record.sessionType.title)
                    .font(AppFont.bold(17))
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 2)
            Image(systemName: "chevron.right")
                .imageScale(.small)
                .foregroundStyle(AppColor.caption)
        }
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct WeekStrip: View {
    let week: WorkoutWeek
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2),
                                 count: typeSize.isAccessibilitySize ? (typeSize >= .accessibility3 ? 3 : 4) : 7), spacing: 8) {
            ForEach(week.days) { day in
                let done = day.count > 0
                let today = Calendar.current.isDateInToday(day.date)
                VStack(spacing: 7) {
                    Text(day.date, format: .dateTime.locale(Locale(identifier: "ja_JP")).weekday(.narrow))
                        .font(AppFont.regular(13, relativeTo: .caption))
                        .foregroundStyle(AppColor.caption)
                    Text(verbatim: String(Calendar.current.component(.day, from: day.date)))
                        .font(AppFont.bold(15))
                        .monospacedDigit()
                        .foregroundStyle(done ? Color.white : AppColor.accent)
                        .padding(3)
                        .frame(minWidth: 32, minHeight: 32)
                        .background(done ? AppColor.buttonFill : AppColor.accentSoft, in: Circle())
                    Image(systemName: done ? "checkmark" : "minus")
                        .font(AppFont.bold(12, relativeTo: .caption))
                        .foregroundStyle(done || today ? AppColor.accent : AppColor.caption)
                }
                .padding(.bottom, 5)
                .overlay(alignment: .bottom) {
                    if today { Capsule().fill(AppColor.warm).frame(width: 23, height: 3) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day.date, format: .dateTime.month().day().weekday()))
                .accessibilityValue("\(today ? "今日、" : "")\(day.count)回完了")
            }
        }
    }
}

private struct CompletedWorkout: View {
    let record: WorkoutRecord
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    Text(record.completedAt, format: .dateTime.locale(Locale(identifier: "ja_JP"))
                        .year().month().day().weekday().hour().minute())
                        .font(AppFont.regular(15))
                        .foregroundStyle(AppColor.caption)
                    if let plan = WorkoutCatalog.all.first(where: { $0.id == record.planID }) {
                        SectionHeading(plan.title, subtitle: plan.format)
                        ForEach(plan.exercises) { exercise in
                            Divider()
                            VStack(alignment: .leading, spacing: 5) {
                                Text(exercise.name)
                                    .font(AppFont.bold(18))
                                Text(exercise.target)
                                    .font(AppFont.bold(16))
                                    .foregroundStyle(AppColor.accent)
                            }
                        }
                    } else {
                        SectionHeading(record.sessionType.title, subtitle: "以前のメニューです。種目の詳細はありません。")
                    }
                    Text("回数と時間は目安です。")
                        .font(AppFont.regular(14, relativeTo: .subheadline))
                        .foregroundStyle(AppColor.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
            }
            .navigationTitle("完了したメニュー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
            }
        }
    }
}
