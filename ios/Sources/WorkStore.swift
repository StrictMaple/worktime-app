import Foundation
import Combine

enum ShiftState: String, Codable {
    case work, rest, off
}

struct ShiftEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date
    var state: ShiftState
    var title: String
}

struct ShiftDuration {
    var work: TimeInterval = 0
    var rest: TimeInterval = 0
}

@MainActor
final class WorkStore: ObservableObject {
    @Published private(set) var entries: [ShiftEntry] = []
    private let key = "worktime.native.entries"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([ShiftEntry].self, from: data) {
            entries = saved.sorted { $0.date < $1.date }
        }
    }

    var state: ShiftState {
        entries.sorted { $0.date < $1.date }.last?.state ?? .off
    }

    func entries(on day: Date) -> [ShiftEntry] {
        entries.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
            .sorted { $0.date < $1.date }
    }

    func record(_ next: ShiftState) {
        let allowed: Bool
        switch (state, next) {
        case (.off, .work), (.work, .rest), (.rest, .work), (.work, .off):
            allowed = true
        default:
            allowed = false
        }
        guard allowed else { return }

        let label: String
        switch (state, next) {
        case (.off, .work): label = "開始上班"
        case (.work, .rest): label = "開始休息"
        case (.rest, .work): label = "結束休息"
        case (.work, .off): label = "下班打卡"
        default: return
        }
        entries.append(ShiftEntry(date: Date(), state: next, title: label))
        save()
    }

    func duration(on targetDay: Date, now: Date = Date()) -> ShiftDuration {
        let all = entries.sorted { $0.date < $1.date }
        let cal = Calendar.current
        var result = ShiftDuration()

        for index in all.indices {
            let entry = all[index]
            let end = index + 1 < all.count ? all[index + 1].date : now
            guard end > entry.date, entry.state != .off else { continue }

            var cursor = entry.date
            while cursor < end {
                let startOfDay = cal.startOfDay(for: cursor)
                guard let nextDay = cal.date(byAdding: .day, value: 1, to: startOfDay) else { break }
                let segmentEnd = min(end, nextDay)
                if cal.isDate(startOfDay, inSameDayAs: targetDay) {
                    let seconds = segmentEnd.timeIntervalSince(cursor)
                    if entry.state == .work { result.work += seconds }
                    if entry.state == .rest { result.rest += seconds }
                }
                cursor = segmentEnd
            }
        }
        return result
    }

    func monthlyDuration(_ month: Date) -> ShiftDuration {
        guard let interval = Calendar.current.dateInterval(of: .month, for: month) else {
            return ShiftDuration()
        }
        var result = ShiftDuration()
        var day = interval.start
        while day < interval.end {
            let daily = duration(on: day)
            result.work += daily.work
            result.rest += daily.rest
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    func updateToday(id: UUID, time: Date) {
        let cal = Calendar.current
        guard cal.isDateInToday(time), time <= Date(),
              let index = entries.firstIndex(where: { $0.id == id }),
              cal.isDateInToday(entries[index].date) else { return }
        entries[index].date = time
        entries.sort { $0.date < $1.date }
        save()
    }

    func deleteToday(id: UUID) {
        guard let entry = entries.first(where: { $0.id == id }),
              Calendar.current.isDateInToday(entry.date) else { return }
        entries.removeAll { $0.id == id }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

func durationText(_ interval: TimeInterval) -> String {
    let total = max(0, Int(interval))
    return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}
