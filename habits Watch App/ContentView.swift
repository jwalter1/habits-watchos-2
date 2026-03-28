//
//  ContentView.swift
//  habits Watch App
//
//  Created by user294856 on 3/25/26.
//

import SwiftUI
import Combine
import WidgetKit

// MARK: - In-memory storage for demo
final class HabitsStore: ObservableObject {
    @Published var habits: [Habit]
    @Published var completions: [UUID: Set<Date>] // habit.id : set of normalized dates
    @AppStorage("completionsStore") private var completionsData: Data = Data()
    @AppStorage("habitsStore") private var habitsData: Data = Data()
    private var cancellables = Set<AnyCancellable>()

    init(habits: [Habit] = Habit.sample) {
        self.habits = Array(habits.prefix(4))
        self.completions = [:]

        // Load persisted habits (if any) then completions
        loadHabits()
        loadCompletions()
        
        // Populate sample data if this is first launch (no completions exist)
        if completionsData.isEmpty {
            populateSampleData()
            saveCompletions()
        }

        // Observe changes and persist
        $completions
            .sink { [weak self] _ in
                self?.saveCompletions()
            }
            .store(in: &cancellables)

        $habits
            .sink { [weak self] _ in
                self?.saveHabits()
            }
            .store(in: &cancellables)
    }

    private func loadCompletions() {
        guard !completionsData.isEmpty else { return }
        do {
            let decoded = try JSONDecoder().decode([String: [Date]].self, from: completionsData)
            var result: [UUID: Set<Date>] = [:]
            for (key, dates) in decoded {
                if let uuid = UUID(uuidString: key) {
                    result[uuid] = Set(dates.map { $0.startOfDay() })
                }
            }
            self.completions = result
        } catch {
            // If decoding fails, start fresh
            self.completions = [:]
        }
    }

    private func saveCompletions() {
        let map: [String: [Date]] = completions.reduce(into: [:]) { partialResult, pair in
            partialResult[pair.key.uuidString] = Array(pair.value).sorted()
        }
        do {
            completionsData = try JSONEncoder().encode(map)
            if #available(watchOS 9.0, *) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            // Ignore write errors for now in this prototype
        }
    }

    private func loadHabits() {
        guard !habitsData.isEmpty else { return }
        do {
            let decoded = try JSONDecoder().decode([CodableHabit].self, from: habitsData)
            self.habits = Array(decoded.prefix(4)).map { Habit(id: $0.id, name: $0.name, color: Color($0.color)) }
        } catch {
            // If decoding fails, keep current (sample) habits
        }
    }

    private func saveHabits() {
        let codable = habits.map { h in
            CodableHabit(id: h.id, name: h.name, color: h.color.toRGBA())
        }
        do {
            habitsData = try JSONEncoder().encode(codable)
            if #available(watchOS 9.0, *) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            // Ignore write errors in this prototype
        }
    }

    func isDone(_ habit: Habit, on day: Date, calendar: Calendar = .current) -> Bool {
        let key = habit.id
        let normalized = day.startOfDay(calendar: calendar)
        return completions[key, default: []].contains(normalized)
    }

    func markDone(_ habit: Habit, on day: Date, calendar: Calendar = .current) {
        let key = habit.id
        let normalized = day.startOfDay(calendar: calendar)
        var set = completions[key, default: []]
        set.insert(normalized)
        completions[key] = set
    }

    func undo(_ habit: Habit, on day: Date, calendar: Calendar = .current) {
        let key = habit.id
        let normalized = day.startOfDay(calendar: calendar)
        var set = completions[key, default: []]
        set.remove(normalized)
        completions[key] = set
    }

    func renameHabit(_ habit: Habit, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[idx].name = trimmed
    }
    
    private func populateSampleData() {
        let calendar = Calendar.current
        let today = Date().startOfDay(calendar: calendar)
        
        // Create sample completion data for March 2026
        // Generate data for the past 28 days
        var sampleCompletions: [UUID: Set<Date>] = [:]
        
        for habit in habits {
            var completedDates: Set<Date> = []
            
            // Create different patterns for each habit
            switch habit.name {
            case "Drink Water":
                // Very consistent - 25 out of 28 days
                for i in 0..<28 {
                    if i % 7 != 6 { // Skip one day each week (Sunday)
                        if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                            completedDates.insert(date.startOfDay(calendar: calendar))
                        }
                    }
                }
                
            case "Walk":
                // Regular pattern - 4-5 days per week
                for i in 0..<28 {
                    let dayOfWeek = (i + 1) % 7
                    if dayOfWeek >= 1 && dayOfWeek <= 5 { // Mon-Fri
                        if i % 7 < 5 { // Skip some to vary
                            if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                                completedDates.insert(date.startOfDay(calendar: calendar))
                            }
                        }
                    }
                }
                
            case "Read":
                // Less consistent - 2-3 times per week, increasing trend
                for i in 0..<28 {
                    let week = i / 7
                    let dayOfWeek = i % 7
                    
                    // Increasing pattern: more completions as month progresses
                    let threshold = 3 + week // Week 0-1: complete on days 0-3, Week 2-3: days 0-5, etc.
                    if dayOfWeek < threshold && dayOfWeek >= 0 && dayOfWeek <= 5 {
                        if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                            completedDates.insert(date.startOfDay(calendar: calendar))
                        }
                    }
                }
                
            case "Meditate":
                // Building habit - starts sparse, gets more consistent
                for i in 0..<28 {
                    let week = i / 7
                    let dayOfWeek = i % 7
                    
                    // Progressive increase: Week 0: 1 day, Week 1: 2 days, Week 2: 3 days, Week 3: 4 days
                    let targetDays = min(week + 1, 4)
                    if dayOfWeek < targetDays {
                        if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                            completedDates.insert(date.startOfDay(calendar: calendar))
                        }
                    }
                }
                
            default:
                break
            }
            
            sampleCompletions[habit.id] = completedDates
        }
        
        self.completions = sampleCompletions
    }
}

// MARK: - Models
struct Habit: Identifiable, Hashable {
    let id: UUID
    var name: String
    var color: Color

    init(id: UUID = UUID(), name: String, color: Color) {
        self.id = id
        self.name = name
        self.color = color
    }

    static let sample: [Habit] = [
        Habit(name: "Drink Water", color: .blue),
        Habit(name: "Walk", color: .green),
        Habit(name: "Read", color: .orange),
        Habit(name: "Meditate", color: .purple)
    ]
}

// Codable representation for persistence
private struct CodableHabit: Codable {
    let id: UUID
    let name: String
    let color: RGBAColor
}

private struct RGBAColor: Codable {
    let r: Double
    let g: Double
    let b: Double
    let a: Double
}

private extension Color {
    init(_ rgba: RGBAColor) {
        self = Color(red: rgba.r, green: rgba.g, blue: rgba.b, opacity: rgba.a)
    }

    func toRGBA() -> RGBAColor {
        #if canImport(UIKit)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return RGBAColor(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
        #elseif canImport(AppKit)
        let nsColor = NSColor(self)
        let converted = nsColor.usingColorSpace(.deviceRGB) ?? nsColor
        return RGBAColor(r: Double(converted.redComponent), g: Double(converted.greenComponent), b: Double(converted.blueComponent), a: Double(converted.alphaComponent))
        #else
        // Fallback: assume system colors map to sRGB approximations
        return RGBAColor(r: 0, g: 0, b: 0, a: 1)
        #endif
    }
}

// MARK: - ContentView
struct ContentView: View {
    @StateObject private var store = HabitsStore()

    var body: some View {
        NavigationView {
            HabitsGridView()
                .environmentObject(store)
        }
    }
}

// MARK: - Grid of up to four habits
struct HabitsGridView: View {
    @EnvironmentObject private var store: HabitsStore

    private let columns = [
        GridItem(.flexible(minimum: 50, maximum: .infinity)),
        GridItem(.flexible(minimum: 50, maximum: .infinity))
    ]

    var body: some View {
        VStack(spacing: 6) {
            Text("Habits")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(store.habits.prefix(4)) { habit in
                    NavigationLink(destination: HabitCalendarView(habit: habit).environmentObject(store)) {
                        HabitButton(habit: habit, doneToday: store.isDone(habit, on: Date()))
                    }
                }
            }
        }
        .padding()
    }
}

struct HabitButton: View {
    let habit: Habit
    let doneToday: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 6) {
                Circle()
                    .fill(habit.color)
                    .frame(width: 36, height: 36)
                Text(habit.name)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.08))
            )

            if doneToday {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.white)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, habit.color)
                    .padding(4)
            }
        }
    }
}

// MARK: - Calendar View
struct HabitCalendarView: View {
    @EnvironmentObject private var store: HabitsStore
    let habit: Habit

    @State private var monthAnchor: Date = Date()
    @State private var today: Date = Date()
    @State private var showingRename = false

    var body: some View {
        VStack(spacing: 8) {
            Text(monthAnchor, format: .dateTime.month(.wide).year())
                .font(.callout)
                .frame(maxWidth: .infinity)

            MonthGrid(date: monthAnchor, habit: habit)
                .environmentObject(store)
                .padding(.bottom, 4)

            Spacer()
                .frame(height: 2)

            HStack(spacing: 3) {
                Button(action: { showingRename = true }) {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 22)

                Button(action: { previousMonth() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 22)

                Button(action: { store.undo(habit, on: today) }) {
                    Text("↶")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 22)

                Button("✓") { store.markDone(habit, on: today) }
                    .font(.system(size: 12, weight: .semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(habit.color)
                    .frame(maxWidth: .infinity, minHeight: 22)

                Button(action: { nextMonth() }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 22)
            }
            .frame(height: 32)
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 2)
        .navigationTitle(habit.name)
        .onAppear { today = Date() }
        .sheet(isPresented: $showingRename) {
            HabitRenameView(habit: habit)
                .environmentObject(store)
        }
    }

    private func previousMonth() {
        let calendar = Calendar.current
        if let newDate = calendar.date(byAdding: .month, value: -1, to: monthAnchor) {
            monthAnchor = newDate
        }
    }

    private func nextMonth() {
        let calendar = Calendar.current
        if let newDate = calendar.date(byAdding: .month, value: 1, to: monthAnchor) {
            monthAnchor = newDate
        }
    }
}



// MARK: - Rename View
struct HabitRenameView: View {
    @EnvironmentObject private var store: HabitsStore
    let habit: Habit

    @State private var draftName: String = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("Rename")
                .font(.headline)

            TextField("Habit name", text: $draftName)
                .multilineTextAlignment(.center)

            Button("Save") {
                store.renameHabit(habit, to: draftName)
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .onAppear { draftName = habit.name }
    }
}

struct MonthGrid: View {
    @EnvironmentObject private var store: HabitsStore
    let date: Date
    let habit: Habit

    private var daysInMonth: [Date] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: date),
              let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) else { return [] }
        return range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    private var leadingBlanks: Int {
        let calendar = Calendar.current
        let first = daysInMonth.first ?? date
        let weekday = calendar.component(.weekday, from: first)
        // Make week start on Sunday (1) and grid have 7 columns
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(0..<leadingBlanks, id: \.self) { _ in
                Color.clear.frame(height: 14)
            }
            ForEach(daysInMonth, id: \.self) { day in
                DayCell(day: day, habit: habit)
                    .environmentObject(store)
            }
        }
    }
}

struct DayCell: View {
    @EnvironmentObject private var store: HabitsStore
    let day: Date
    let habit: Habit

    var body: some View {
        let calendar = Calendar.current
        let dayNumber = calendar.component(.day, from: day)
        let done = store.isDone(habit, on: day)

        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(done ? habit.color.opacity(0.8) : Color.clear)
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            Text("\(dayNumber)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(done ? Color.white : Color.primary)
        }
        .frame(height: 14)
    }
}

private extension Date {
    func startOfDay(calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: self)
    }
}

#Preview {
    ContentView()
}

