import SwiftUI
import WidgetKit

/// Today's four meals with their kcal, each with a "+" that opens Add Meal
/// for that meal. It reads the same App Group snapshot as the calorie
/// widget (`CalorieWidgetSnapshot` in Dart, which adds a `meals` object)
/// and the same language labels.
///
/// The "+" buttons are `Link`s to `opennutritracker://add-meal?meal=<name>&homeWidget`
/// (`MealWidgetLink` in Dart). The `homeWidget` query item is what the
/// home_widget plugin needs before it passes a URL on to Dart.
private enum MealsWidgetStore {
    static let appGroupId =
        Bundle.main.object(forInfoDictionaryKey: "ONTAppGroupId") as? String
        ?? "group.com.opennutritracker.ont.opennutritracker"
    static let snapshot = "ont_calorie_snapshot"
    static let labels = "ont_calorie_labels"

    static func decode<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard
            let json = UserDefaults(suiteName: appGroupId)?.string(forKey: key),
            let data = json.data(using: .utf8)
        else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

private struct StoredMeal: Decodable {
    var kcal: Int
    var target: Int
}

private struct StoredMeals: Decodable {
    var breakfast: StoredMeal?
    var lunch: StoredMeal?
    var dinner: StoredMeal?
    var snack: StoredMeal?
}

private struct StoredMealsSnapshot: Decodable {
    var hasData: Bool
    var day: String
    var offsetMinutes: Int
    var consumed: Int
    var goal: Int
    var meals: StoredMeals?
}

private struct StoredMealsLabels: Decodable {
    var unit: String?
    var openApp: String?
    var mealsTitle: String?
    var mealsDescription: String?
    var breakfast: String?
    var lunch: String?
    var dinner: String?
    var snack: String?
    var add: String?
}

/// Copy the app writes in its own language (`CalorieWidgetLabels` in Dart).
/// The English fallbacks only cover the time before the app's first write,
/// or an app version that did not write these keys yet.
private struct MealsLabels {
    var title: String
    var description: String
    var unit: String
    var openApp: String
    var add: String
    var names: [MealKind: String]

    static func load() -> MealsLabels {
        let stored = MealsWidgetStore.decode(
            StoredMealsLabels.self,
            forKey: MealsWidgetStore.labels
        )
        func pick(_ value: String?, _ fallback: String) -> String {
            guard let value = value, !value.isEmpty else { return fallback }
            return value
        }
        return MealsLabels(
            title: pick(stored?.mealsTitle, "Today's meals"),
            description: pick(
                stored?.mealsDescription,
                "Today's meals with their calories. Tap + to add to a meal."
            ),
            unit: pick(stored?.unit, "kcal"),
            openApp: pick(stored?.openApp, "Open the app"),
            add: pick(stored?.add, "Add"),
            names: [
                .breakfast: pick(stored?.breakfast, "Breakfast"),
                .lunch: pick(stored?.lunch, "Lunch"),
                .dinner: pick(stored?.dinner, "Dinner"),
                .snack: pick(stored?.snack, "Snack"),
            ]
        )
    }
}

/// The raw values are the meal names in the snapshot and in the links.
private enum MealKind: String, CaseIterable {
    case breakfast, lunch, dinner, snack

    var symbol: String {
        switch self {
        case .breakfast: return "sunrise"
        case .lunch: return "sun.max"
        case .dinner: return "moon.stars"
        case .snack: return "takeoutbag.and.cup.and.straw"
        }
    }

    var addURL: URL {
        URL(string: "opennutritracker://add-meal?meal=\(rawValue)&homeWidget")!
    }
}

private struct MealRow: Identifiable {
    var kind: MealKind
    var name: String
    var kcal: Int
    var target: Int
    var id: String { kind.rawValue }
}

private struct MealsEntry: TimelineEntry {
    var date: Date
    var rows: [MealRow]
    var consumed: Int
    var goal: Int
    /// False before the app's first write and once the logical day the
    /// snapshot was written for is over: the rows then show 0 kcal, and
    /// the "+" buttons still work.
    var isCurrent: Bool
    var labels: MealsLabels
}

private enum MealsDay {
    /// Dart's `DateTime` is always Gregorian, so the day id has to be too.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        return calendar
    }

    static func sanitised(_ minutes: Int) -> Int {
        if minutes < 0 || minutes >= 24 * 60 { return 0 }
        return minutes
    }

    static func start(of moment: Date, offsetMinutes: Int) -> Date {
        let shifted = moment.addingTimeInterval(TimeInterval(-sanitised(offsetMinutes) * 60))
        return calendar.startOfDay(for: shifted)
    }

    static func id(of moment: Date, offsetMinutes: Int) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: start(of: moment, offsetMinutes: offsetMinutes))
    }

    static func nextBoundary(after moment: Date, offsetMinutes: Int) -> Date {
        let offset = sanitised(offsetMinutes)
        let dayStart = start(of: moment, offsetMinutes: offset)
        let next = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? moment
        return next.addingTimeInterval(TimeInterval(offset * 60))
    }
}

private struct MealsProvider: TimelineProvider {
    func placeholder(in context: Context) -> MealsEntry {
        entry(at: Date(), snapshot: nil, labels: MealsLabels.load())
    }

    func getSnapshot(in context: Context, completion: @escaping (MealsEntry) -> Void) {
        let snapshot = MealsWidgetStore.decode(
            StoredMealsSnapshot.self,
            forKey: MealsWidgetStore.snapshot
        )
        completion(entry(at: Date(), snapshot: snapshot, labels: MealsLabels.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MealsEntry>) -> Void) {
        let snapshot = MealsWidgetStore.decode(
            StoredMealsSnapshot.self,
            forKey: MealsWidgetStore.snapshot
        )
        let labels = MealsLabels.load()
        let now = Date()
        let boundary = MealsDay.nextBoundary(
            after: now,
            offsetMinutes: snapshot?.offsetMinutes ?? 0
        )
        completion(
            Timeline(
                entries: [
                    entry(at: now, snapshot: snapshot, labels: labels),
                    entry(at: boundary, snapshot: snapshot, labels: labels),
                ],
                policy: .after(boundary)
            )
        )
    }

    private func entry(at moment: Date, snapshot: StoredMealsSnapshot?, labels: MealsLabels) -> MealsEntry {
        let isCurrent: Bool = {
            guard let snapshot = snapshot, snapshot.hasData, snapshot.goal > 0 else { return false }
            return snapshot.day == MealsDay.id(of: moment, offsetMinutes: snapshot.offsetMinutes)
        }()
        let stored = snapshot?.meals
        func meal(_ kind: MealKind) -> StoredMeal? {
            switch kind {
            case .breakfast: return stored?.breakfast
            case .lunch: return stored?.lunch
            case .dinner: return stored?.dinner
            case .snack: return stored?.snack
            }
        }
        let rows = MealKind.allCases.compactMap { kind -> MealRow? in
            let stored = meal(kind)
            let kcal = isCurrent ? (stored?.kcal ?? 0) : 0
            let target = stored?.target ?? 0
            // As on Home (#150): a meal with a 0 % share that holds nothing
            // is one the user opted out of. Without targets (no write yet)
            // every meal is shown.
            if stored != nil, target <= 0, kcal <= 0 { return nil }
            return MealRow(
                kind: kind,
                name: labels.names[kind] ?? kind.rawValue,
                kcal: kcal,
                target: target
            )
        }
        return MealsEntry(
            date: moment,
            rows: rows,
            consumed: isCurrent ? (snapshot?.consumed ?? 0) : 0,
            goal: snapshot?.goal ?? 0,
            isCurrent: isCurrent,
            labels: labels
        )
    }
}

private struct MealsWidgetView: View {
    var entry: MealsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 6) {
            header
            if family == .systemLarge {
                VStack(spacing: 8) {
                    ForEach(entry.rows) { row in
                        LargeMealRow(row: row, labels: entry.labels)
                    }
                }
                Spacer(minLength: 0)
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(entry.rows) { row in
                        MealTile(row: row, labels: entry.labels)
                    }
                }
            }
        }
        .padding(family == .systemLarge ? 4 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .mealsWidgetBackground()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Label(entry.labels.title, systemImage: "fork.knife")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 4)
            if entry.isCurrent {
                Text("\(entry.consumed) / \(entry.goal) \(entry.labels.unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text(entry.labels.openApp)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// The "+" button: a link into Add Meal for that meal.
private struct AddButton: View {
    var row: MealRow
    var labels: MealsLabels
    var size: CGFloat

    var body: some View {
        Link(destination: row.kind.addURL) {
            Image(systemName: "plus")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundColor(.white)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.accentColor))
        }
        .accessibilityLabel(Text("\(labels.add): \(row.name)"))
    }
}

private struct MealTile: View {
    var row: MealRow
    var labels: MealsLabels

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("\(row.kcal) \(labels.unit)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            AddButton(row: row, labels: labels, size: 26)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.secondary.opacity(0.12))
        )
    }
}

private struct LargeMealRow: View {
    var row: MealRow
    var labels: MealsLabels

    private var progress: Double {
        guard row.target > 0 else { return 0 }
        return min(max(Double(row.kcal) / Double(row.target), 0), 1)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: row.kind.symbol)
                .font(.body)
                .foregroundColor(.accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(row.target > 0
                        ? "\(row.kcal) / \(row.target) \(labels.unit)"
                        : "\(row.kcal) \(labels.unit)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.2))
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: proxy.size.width * progress)
                    }
                }
                .frame(height: 5)
            }
            .accessibilityElement(children: .combine)
            AddButton(row: row, labels: labels, size: 30)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.secondary.opacity(0.12))
        )
    }
}

private extension View {
    @ViewBuilder
    func mealsWidgetBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(.fill.tertiary, for: .widget)
        } else {
            padding(16).background(Color(.systemBackground))
        }
    }
}

struct MealsWidget: Widget {
    let kind = "MealsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MealsProvider()) { entry in
            MealsWidgetView(entry: entry)
        }
        .configurationDisplayName(MealsLabels.load().title)
        .description(MealsLabels.load().description)
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
