import SwiftUI

struct HomeScreen: View {
    @EnvironmentObject private var store: WorkStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        durationCard(now: context.date)
                    }
                    buttons
                    todayRecords
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationBarHidden(true)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(.green.gradient, in: RoundedRectangle(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 3) {
                Text("工時紀錄").font(.title2.bold())
                Text(Date.now.formatted(.dateTime.year().month().day().weekday(.wide)))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(statusText)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(statusColor.opacity(0.14), in: Capsule())
                .foregroundStyle(statusColor)
        }
        .padding(.top, 8)
    }

    private var statusText: String {
        switch store.state {
        case .work: return "上班中"
        case .rest: return "休息中"
        case .off: return "尚未上班"
        }
    }

    private var statusColor: Color {
        switch store.state {
        case .work: return .green
        case .rest: return .orange
        case .off: return .secondary
        }
    }

    private func durationCard(now: Date) -> some View {
        let value = store.duration(on: now, now: now)
        return VStack(spacing: 16) {
            Text("今日累計上班時間")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(durationText(value.work))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Label("累計休息", systemImage: "cup.and.saucer")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(durationText(value.rest)).font(.headline.monospacedDigit())
                }
                Spacer()
                VStack(alignment: .leading, spacing: 5) {
                    Label("目前狀態", systemImage: "hourglass")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(statusText).font(.headline)
                }
            }
        }
        .padding(22).frame(maxWidth: .infinity)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
    }

    private var buttons: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            action("開始上班", icon: "play.fill", color: .green, enabled: store.state == .off) {
                store.record(.work)
            }
            action("開始休息", icon: "cup.and.saucer.fill", color: .orange, enabled: store.state == .work) {
                store.record(.rest)
            }
            action("結束休息", icon: "arrow.clockwise", color: .blue, enabled: store.state == .rest) {
                store.record(.work)
            }
            action("下班打卡", icon: "stop.fill", color: .red, enabled: store.state == .work) {
                store.record(.off)
            }
        }
    }

    private func action(_ title: String, icon: String, color: Color, enabled: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(.white)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 15))
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.38)
    }

    private var todayRecords: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("今日打卡紀錄").font(.headline)
                Spacer()
                Text("\(store.entries(on: Date()).count) 筆")
                    .font(.caption).foregroundStyle(.secondary)
            }
            let records = Array(store.entries(on: Date()).reversed())
            if records.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("尚無打卡紀錄")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("開始上班後，紀錄會顯示在這裡。")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, minHeight: 130)
            } else {
                ForEach(records) { entry in
                    HStack {
                        Label(entry.title, systemImage: entry.state == .work ? "briefcase.fill" : entry.state == .rest ? "cup.and.saucer.fill" : "stop.fill")
                            .font(.subheadline)
                        Spacer()
                        Text(entry.date.formatted(date: .omitted, time: .shortened))
                            .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                }
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }
}
