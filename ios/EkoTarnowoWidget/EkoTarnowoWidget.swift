import WidgetKit
import SwiftUI

struct EkoTarnowoEntry: TimelineEntry {
    let date: Date
    let location: String
    let nextTitle: String
    let nextDate: String
    let nextCountdown: String
    let secondLine: String
    let thirdLine: String
}

struct EkoTarnowoProvider: TimelineProvider {
    let appGroupId = "group.pl.tarnowopodgorne.ekotarnowo"

    func placeholder(in context: Context) -> EkoTarnowoEntry {
        EkoTarnowoEntry(
            date: Date(),
            location: "Tarnowo Podgórne",
            nextTitle: "Segregowane + BIO",
            nextDate: "Pon, 19 stycznia · do 7:00",
            nextCountdown: "za 2 dni",
            secondLine: "Wt, 27 sty · Niesegregowane",
            thirdLine: "Pon, 2 lut · Choinki"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (EkoTarnowoEntry) -> ()) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EkoTarnowoEntry>) -> ()) {
        let entry = loadEntry()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> EkoTarnowoEntry {
        let prefs = UserDefaults(suiteName: appGroupId)
        return EkoTarnowoEntry(
            date: Date(),
            location: prefs?.string(forKey: "location_title") ?? "Tarnowo Podgórne",
            nextTitle: prefs?.string(forKey: "next_title") ?? "Otwórz EkoTarnowo",
            nextDate: prefs?.string(forKey: "next_date") ?? "Wybierz miejscowość w aplikacji",
            nextCountdown: prefs?.string(forKey: "next_countdown") ?? "",
            secondLine: prefs?.string(forKey: "second_line") ?? "",
            thirdLine: prefs?.string(forKey: "third_line") ?? ""
        )
    }
}

struct EkoTarnowoWidgetView: View {
    var entry: EkoTarnowoEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("EkoTarnowo")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(Color(red: 0.80, green: 0.98, blue: 0.95))
                Spacer()
                if !entry.nextCountdown.isEmpty {
                    Text(entry.nextCountdown)
                        .font(.caption2.weight(.bold))
                        .foregroundColor(Color(red: 0.99, green: 0.90, blue: 0.54))
                }
            }
            Text(entry.location)
                .font(.caption2)
                .foregroundColor(Color(red: 0.60, green: 0.96, blue: 0.89))
                .lineLimit(1)

            Spacer(minLength: 4)

            Text(entry.nextTitle)
                .font(.headline.weight(.bold))
                .foregroundColor(.white)
                .lineLimit(1)
            Text(entry.nextDate)
                .font(.caption)
                .foregroundColor(Color.white.opacity(0.9))
                .lineLimit(1)

            if family != .systemSmall && !entry.secondLine.isEmpty {
                Divider().background(Color.white.opacity(0.2)).padding(.vertical, 2)
                Text(entry.secondLine)
                    .font(.caption2)
                    .foregroundColor(Color(red: 0.80, green: 0.98, blue: 0.95))
                    .lineLimit(1)
                if !entry.thirdLine.isEmpty {
                    Text(entry.thirdLine)
                        .font(.caption2)
                        .foregroundColor(Color(red: 0.60, green: 0.96, blue: 0.89))
                        .lineLimit(1)
                }
            }
        }
        .padding(14)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.46, blue: 0.43),
                    Color(red: 0.07, green: 0.31, blue: 0.29)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

@main
struct EkoTarnowoWidget: Widget {
    let kind: String = "EkoTarnowoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EkoTarnowoProvider()) { entry in
            EkoTarnowoWidgetView(entry: entry)
        }
        .configurationDisplayName("EkoTarnowo")
        .description("Najbliższe terminy odbioru odpadów w Gminie Tarnowo Podgórne.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
