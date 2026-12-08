import SwiftUI

struct ProjectEditor: View {
    @ObservedObject var store: TrackerStore
    let projectID: UUID?
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var client = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 7) {
                Text(projectID == nil ? "New Project" : "Edit Project").font(.system(size: 23, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 9) {
                Text("Project name").font(.system(size: 12, weight: .medium))
                TextField("e.g. Website redesign", text: $name).textFieldStyle(.roundedBorder).focused($focused)
            }
            VStack(alignment: .leading, spacing: 9) {
                Text("Client or description (optional)").font(.system(size: 12, weight: .medium))
                TextField("e.g. Studio North", text: $client).textFieldStyle(.roundedBorder)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(TrackerButtonStyle())
                Button(projectID == nil ? "Create Project" : "Save Changes") {
                    store.saveProject(id: projectID, name: name, client: client)
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(TrackerButtonStyle(primary: true))
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.padding(.top, 4)
        }.padding(28).frame(width: 420).background(Theme.card).preferredColorScheme(.dark)
            .onAppear {
                if let id = projectID, let project = store.project(id) { name = project.name; client = project.client }
                focused = true
            }
    }
}

struct ManualTimeEditor: View {
    @ObservedObject var store: TrackerStore
    let projectID: UUID
    @Environment(\.dismiss) var dismiss
    @State private var hours = "0"
    @State private var minutes = "0"
    @State private var endedAt = ManualEndTime.rounded(Date())
    @State private var note = ""
    @FocusState private var focused: Bool

    private var duration: TimeInterval? {
        guard let h = Int(hours), let m = Int(minutes), h >= 0, h <= 99999, m >= 0, m < 60, h + m > 0 else { return nil }
        return Double(h * 3600 + m * 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Add Time").font(.system(size: 23, weight: .semibold))
                Text(store.project(projectID)?.name ?? "Project").font(.system(size: 13)).foregroundStyle(Theme.secondary)
            }
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Hours").font(.system(size: 12, weight: .medium))
                    TextField("0", text: $hours).textFieldStyle(.roundedBorder).focused($focused)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Minutes").font(.system(size: 12, weight: .medium))
                    TextField("0", text: $minutes).textFieldStyle(.roundedBorder)
                }
            }
            DatePicker("Ended at", selection: Binding(get: { endedAt }, set: { endedAt = ManualEndTime.rounded($0) }), in: ...ManualEndTime.latest(Date()), displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 12))
            VStack(alignment: .leading, spacing: 8) {
                Text("Note (optional)").font(.system(size: 12, weight: .medium))
                TextField("What did you work on?", text: $note).textFieldStyle(.roundedBorder)
            }
            if duration == nil {
                Text("Enter hours and 0–59 minutes, with a total greater than zero.")
                    .font(.system(size: 11)).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(TrackerButtonStyle()).keyboardShortcut(.cancelAction)
                Button("Add Time") {
                    if let duration { store.addTime(projectID, duration: duration, endedAt: endedAt, note: note); dismiss() }
                }.buttonStyle(TrackerButtonStyle(primary: true)).keyboardShortcut(.defaultAction)
                    .disabled(duration == nil || endedAt > ManualEndTime.latest(Date()))
            }
        }.padding(28).frame(width: 420).background(Theme.card).preferredColorScheme(.dark)
            .onAppear { focused = true }
    }
}

struct SessionList: View {
    @ObservedObject var store: TrackerStore
    let project: Project
    let showingAll: Bool
    @State private var deleting: UUID?
    @State private var monthOverrides: [Date: Bool] = [:]
    @State private var atTop = true
    @State private var atBottom = false
    private let rowHeight: CGFloat = 58

    private func row(_ session: WorkSession, compact: Bool) -> some View {
        HistorySessionRow(session: session, compact: compact) { deleting = session.id }
    }

    var body: some View {
        Group {
            if project.sessions.isEmpty {
                Text("No time entries yet").font(.callout).foregroundStyle(Theme.secondary)
            } else if showingAll {
                let months = SessionMonth.make(from: project.sessions)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(months) { month in
                        if month.id != months.first?.id { Divider().overlay(Color.white.opacity(0.18)) }
                        let open = monthOverrides[month.id] ?? month.interval.contains(store.now)
                        HStack {
                            Button { monthOverrides[month.id] = !open } label: {
                                HStack {
                                    Image(systemName: open ? "chevron.down" : "chevron.right").frame(width: 14)
                                    Text(month.title)
                                    Spacer()
                                    Text(TimeText.hours(month.duration)).monospacedDigit()
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).clickCursor()
                            Button("Export CSV…") { store.exportCSV(projectID: project.id, month: month.interval) }
                                .buttonStyle(TrackerButtonStyle(compact: true))
                        }
                        if open { ForEach(month.sessions) { row($0, compact: false) } }
                    }
                }
            } else {
                let recent = project.sessions.sorted { $0.end > $1.end }
                let rows = LazyVStack(spacing: 4) {
                    ForEach(recent) { row($0, compact: true).frame(height: rowHeight) }
                }
                if recent.count > 2 {
                    let height = rowHeight * 2.5 + 8
                    ScrollView {
                        rows.background(PreviewScrollObserver { top, bottom in
                            atTop = top
                            atBottom = bottom
                        })
                    }
                    .frame(height: height)
                    .mask(LinearGradient(stops: [
                        .init(color: atTop ? .black : .clear, location: 0),
                        .init(color: .black, location: 0.14),
                        .init(color: .black, location: 0.84),
                        .init(color: atBottom ? .black : .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
                } else { rows }
            }
        }
            .alert("Delete this time entry?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
                Button("Cancel", role: .cancel) { deleting = nil }
                Button("Delete Entry", role: .destructive) {
                    if let deleting { store.deleteSession(project.id, sessionID: deleting) }
                    deleting = nil
                }
            } message: { Text("This time will be removed from the project’s total.") }
    }
}

private struct PreviewScrollObserver: NSViewRepresentable {
    let changed: (Bool, Bool) -> Void

    final class Probe: NSView {
        var changed: ((Bool, Bool) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard window != nil, let clip = enclosingScrollView?.contentView else { return }
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(report),
                                                   name: NSView.boundsDidChangeNotification, object: clip)
            report()
        }

        @objc func report() {
            guard let scroll = enclosingScrollView, let document = scroll.documentView else { return }
            let visible = scroll.documentVisibleRect
            let low = visible.minY <= document.bounds.minY + 1
            let high = visible.maxY >= document.bounds.maxY - 1
            let top = document.isFlipped ? low : high
            let bottom = document.isFlipped ? high : low
            DispatchQueue.main.async { [weak self] in self?.changed?(top, bottom) }
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        view.changed = changed
        view.report()
    }
}

private struct HistorySessionRow: View {
    let session: WorkSession
    let compact: Bool
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: session.manual ? "plus.circle" : "stopwatch").foregroundStyle(Theme.secondary).padding(.top, 3)
            VStack(alignment: .leading, spacing: 6) {
                Text(compact && !session.note.isEmpty ? session.note : session.start.formatted(date: .abbreviated, time: .shortened)).lineLimit(1).font(.system(size: 12, weight: .medium))
                Text("\(session.manual ? "Added manually" : "Tracked") · Ended \(session.end.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 10)).foregroundStyle(Theme.secondary)
                if !compact && !session.note.isEmpty { Text(session.note).font(.system(size: 12)).textSelection(.enabled) }
            }
            Spacer()
            Text(TimeText.clock(session.duration)).font(.system(size: 14, weight: .medium)).monospacedDigit()
            Button(action: delete) { Image(systemName: "trash").foregroundStyle(Theme.secondary) }
                .buttonStyle(.plain).clickCursor().help("Delete this entry").accessibilityLabel("Delete time entry")
        }.padding(.horizontal, 12).padding(.vertical, compact ? 6 : 12).frame(minHeight: compact ? 58 : nil).background(Theme.canvas, in: RoundedRectangle(cornerRadius: 12))
    }
}
