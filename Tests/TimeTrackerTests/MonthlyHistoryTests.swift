import Foundation
import Testing
@testable import TimeTracker

struct MonthlyHistoryTests {
    private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test func groupsByMonthAndYearWithNewestSessionsFirst() {
        let olderYear = WorkSession(spans: [TimeSpan(start: date("2025-12-15T12:00:00Z"), duration: 3600)])
        let november = WorkSession(spans: [TimeSpan(start: date("2026-11-15T12:00:00Z"), duration: 7200)])
        let earlyDecember = WorkSession(spans: [TimeSpan(start: date("2026-12-01T00:00:00Z"), duration: 1800)], manual: true)
        let lateDecember = WorkSession(spans: [TimeSpan(start: date("2026-12-20T12:00:00Z"), duration: 3600)])
        let months = SessionMonth.make(from: [olderYear, lateDecember, november, earlyDecember], calendar: calendar)

        #expect(months.map(\.interval.start) == [date("2026-12-01T00:00:00Z"), date("2026-11-01T00:00:00Z"), date("2025-12-01T00:00:00Z")])
        #expect(months[0].sessions.map(\.id) == [lateDecember.id, earlyDecember.id])
        #expect(months.map(\.duration) == [5400, 7200, 3600])
        #expect(SessionMonth.make(from: [], calendar: calendar).isEmpty)
    }

    @Test func monthBoundariesUseLocalTimeIncludingDaylightSaving() {
        var localCalendar = calendar
        localCalendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let october = WorkSession(spans: [TimeSpan(start: date("2026-11-01T06:30:00Z"), duration: 600)])
        let november = WorkSession(spans: [TimeSpan(start: date("2026-11-01T07:00:00Z"), duration: 600)])
        let months = SessionMonth.make(from: [october, november], calendar: localCalendar)

        #expect(months.count == 2)
        #expect(months[0].interval.start == date("2026-11-01T07:00:00Z"))
        #expect(months[0].interval.end == date("2026-12-01T08:00:00Z"))
        #expect(months[0].sessions.map(\.id) == [november.id])
        #expect(months[1].sessions.map(\.id) == [october.id])
    }

    @Test func monthlyExportMatchesWholeSessionsAndExcludesCurrentTimer() {
        let crossing = WorkSession(spans: [
            TimeSpan(start: date("2026-01-31T23:00:00Z"), duration: 7200),
            TimeSpan(start: date("2026-02-01T02:00:00Z"), duration: 3600)
        ], note: "Review, \"final\"")
        let february = WorkSession(spans: [TimeSpan(start: date("2026-02-01T00:00:00Z"), duration: 1800)], manual: true)
        let december = WorkSession(spans: [TimeSpan(start: date("2025-12-31T23:00:00Z"), duration: 1800)])
        var project = Project(name: "=Design", client: "Client")
        project.sessions = [december, crossing, february]
        project.start(at: date("2026-01-15T12:00:00Z"))
        let original = project
        let january = SessionMonth.make(from: project.sessions, calendar: calendar)[1]
        let csv = CSVExport.make(projects: [project], now: date("2026-02-01T03:00:00Z"), month: january.interval)

        #expect(january.sessions.map(\.id) == [crossing.id])
        #expect(january.duration == 10800)
        #expect(csv.components(separatedBy: "\r\n").count == 4) // Header, two working intervals, trailing newline.
        #expect(csv.contains("\"2.000000\""))
        #expect(csv.contains("\"1.000000\""))
        #expect(csv.contains("\"'=Design\""))
        #expect(csv.contains("\"Review, \"\"final\"\"\""))
        #expect(!csv.contains(february.id.uuidString))
        #expect(!csv.contains(december.id.uuidString))
        #expect(!csv.contains("Unfinished"))
        #expect(project == original)

        let allCSV = CSVExport.make(projects: [project], now: date("2026-02-01T03:00:00Z"))
        #expect(allCSV.contains("Unfinished"))
        #expect(allCSV.contains(february.id.uuidString))
        #expect(allCSV.contains(december.id.uuidString))
    }

    @Test func monthlyExportIncludesManualEntriesOnlyInTheirOwnMonth() {
        var project = Project(name: "Manual work")
        let entry = WorkSession(spans: [TimeSpan(start: date("2026-02-01T00:00:00Z"), duration: 5400)], note: "Workshop", manual: true)
        project.sessions = [entry]
        let month = SessionMonth.make(from: project.sessions, calendar: calendar)[0]
        let csv = CSVExport.make(projects: [project], now: date("2026-03-01T00:00:00Z"), month: month.interval)
        #expect(csv.contains("\"1.500000\",\"Manual\",\"Workshop\""))
        #expect(csv.contains(entry.id.uuidString))
        #expect(month.duration == 5400)
    }

    @Test @MainActor func deletingSessionsUpdatesMonthlyTotalsAndRemovesEmptyMonths() {
        let store = TrackerStore()
        store.saveProject(id: nil, name: "History", client: "")
        let id = store.projects[0].id
        store.addTime(id, duration: 3600, endedAt: date("2025-01-15T12:00:00Z"), note: "First")
        store.addTime(id, duration: 1800, endedAt: date("2025-01-20T12:00:00Z"), note: "Second")
        store.addTime(id, duration: 7200, endedAt: date("2025-02-15T12:00:00Z"), note: "Next month")
        let ids = store.projects[0].sessions.map(\.id)
        store.deleteSession(id, sessionID: ids[0])
        var months = SessionMonth.make(from: store.projects[0].sessions, calendar: calendar)
        #expect(months.map(\.duration) == [7200, 1800])
        store.deleteSession(id, sessionID: ids[1])
        months = SessionMonth.make(from: store.projects[0].sessions, calendar: calendar)
        #expect(months.count == 1)
        #expect(months[0].sessions.map(\.id) == [ids[2]])
    }
}
