# Habits (watchOS) — Notes

This prototype implements a simple, in-memory habit tracker optimized for watchOS:

- Up to four habits are displayed on the main screen in a 2x2 grid.
- Tapping a habit opens a calendar view for the current month.
- The current day can be marked "Done" or "Undo". When done, the day tile fills with the habit’s color.

## Implementation
- `HabitsStore`: ObservableObject managing habits and a dictionary of per-habit completion dates (normalized to start of day).
- `Habit`: Lightweight model with `id`, `name`, and `color`.
- `ContentView` + `HabitsGridView`: Home grid and navigation.
- `HabitCalendarView`: Month header, month grid, and day cells.

## Future work
- Persistence (SwiftData or AppStorage) to keep history across launches.
- Month navigation (previous/next month) and week labels.
- Complications / Live Activity integration.
- Haptics on mark done/undo.
- iCloud sync.
