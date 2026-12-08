import SwiftUI

struct CalendarScreen: View {
    @EnvironmentObject private var store: WorkStore
    @State private var month = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())
    @State private var editing: ShiftEntry?
    @State private var pendingDelete: ShiftEntry?
    @State private var confirmDelete = false
    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthHeader
                    calendarGrid
                    monthlySummary
                    selectedDayRecords
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("月曆紀錄")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editing) { entry in
                EditTimeSheet(entry: entry) { date in
                    store.updateToday(id: entry.id, time: date)
                    editing = nil
                }
            }
            .confirmationDialog("確定刪除這筆打卡紀錄？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("刪除紀錄", role: .destructive) {
                    if let item = pendingDelete { store.deleteToday(id: item.id) }
                    pendingDelete = nil
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button { moveMonth(-1) } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 40, height: 40)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
            }
            Spacer()
            Text(month.formatted(.dateTime.year().month())).font(.title3.bold())
            Spacer()
            Button { moveMonth(1) } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 40, height: 40)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
            }
            .disabled(cal.isDate(month, equalTo: Date(), toGranularity: .month))
        }
    }

    private var calendarGrid: some View {
        let first = cal.dateInterval(of: .month, for: month)?.start ?? month
        let count = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let weekday = cal.component(.weekday, from: first)
        let leading = (weekday + 5) % 7
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { name in
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            ForEach(0..<leading, id: \.self) { _ in
                Color.clear.frame(height: 62)
            }
            ForEach(0..<count, id: \.self) { offset in
                if let date = cal.date(byAdding: .day, value: offset, to: first) {
                    dayButton(date)
                }
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func dayButton(_ date: Date) -> some View {
        let duration = store.duration(on: date)
        let hasLog = !store.entries(on: date).isEmpty
        let selected = cal.isDate(date, inSameDayAs: selectedDay)
        let today = cal.isDateInToday(date)
        let locked = date < cal.startOfDay(for: Date())
        return Button { selectedDay = date } label: {
            VStack(spacing: 3) {
                HStack(spacing: 2) {
                    Text("\(cal.component(.day, from: date))")
                        .font(.subheadline.weight(selected ? .bold : .regular))
                    if locked && hasLog { Image(systemName: "lock.fill").font(.system(size: 7)) }
                }
                Text(hasLog ? shortDuration(duration.work) : " ")
                    .font(.system(size: 8, weight: .medium)).lineLimit(1)
                Circle().fill(hasLog ? .green : .clear).frame(width: 4, height: 4)
            }
            .foregroundStyle(selected ? Color.white : today ? Color.green : Color.primary)
            .frame(maxWidth: .infinity).frame(height: 58)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.green : Color.clear))
            .overlay {
                if today && !selected {
                    RoundedRectangle(cornerRadius: 10).stroke(Color.green, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var monthlySummary: some View {
        let total = store.monthlyDuration(month)
        return HStack(spacing: 10) {
            summaryCard("本月上班", value: durationText(total.work), icon: "briefcase.fill")
            summaryCard("本月休息", value: durationText(total.rest), icon: "cup.and.saucer.fill")
        }
    }

    private func summaryCard(_ title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit()).minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var selectedDayRecords: some View {
        let records = Array(store.entries(on: selectedDay).reversed())
        let past = selectedDay < cal.startOfDay(for: Date())
        let today = cal.isDateInToday(selectedDay)
        let duration = store.duration(on: selectedDay)
        return VStack(alignment: .leading, spacing: 13) {
            Text(selectedDay.formatted(.dateTime.year().month().day().weekday(.wide)))
                .font(.headline)
            Text("上班 \(durationText(duration.work))　休息 \(durationText(duration.rest))")
                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            if past {
                Label("日期已結束，紀錄鎖定為唯讀", systemImage: "lock.fill")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            }
            if records.isEmpty {
                Text("這一天沒有打卡紀錄").font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 10)
            } else {
                ForEach(records) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.title).font(.subheadline.weight(.medium))
                            Text(entry.date.formatted(date: .omitted, time: .shortened))
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if today {
                            Button { editing = entry } label: { Image(systemName: "pencil") }
                                .buttonStyle(.borderless)
                            Button(role: .destructive) {
                                pendingDelete = entry
                                confirmDelete = true
                            } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless)
                        } else {
                            Image(systemName: "lock.fill").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(17).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func moveMonth(_ amount: Int) {
        guard let newMonth = cal.date(byAdding: .month, value: amount, to: month) else { return }
        month = newMonth
        selectedDay = cal.dateInterval(of: .month, for: newMonth)?.start ?? newMonth
    }

    private func shortDuration(_ value: TimeInterval) -> String {
        let mins = max(0, Int(value)) / 60
        return "\(mins / 60)h\(mins % 60)m"
    }
}

private struct EditTimeSheet: View {
    let entry: ShiftEntry
    let onSave: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: Date

    init(entry: ShiftEntry, onSave: @escaping (Date) -> Void) {
        self.entry = entry
        self.onSave = onSave
        _chosen = State(initialValue: entry.date)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("打卡紀錄") {
                    LabeledContent("項目", value: entry.title)
                    DatePicker("修改時間", selection: $chosen,
                               in: Calendar.current.startOfDay(for: Date())...Date(),
                               displayedComponents: .hourAndMinute)
                }
                Section {
                    Text("只允許修改今天的紀錄。日期過去後會自動鎖定。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("編輯時間")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") { onSave(chosen) }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
