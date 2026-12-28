import SwiftUI
import QuibleeCore

/// What one day's sky was.
///
/// In plain logic:
/// - Today with drops still due is rain.
/// - Any day with at least one step done is clear.
/// - Every other day is fog: there is no record for it. Fog resets nothing.
enum DaySky: Equatable {
    case clear, rain, fog

    static func of(_ day: DayProgress, today: DayKey, dropsDueToday: Int) -> DaySky {
        if day.day == today && dropsDueToday > 0 { return .rain }
        return day.stepsDone > 0 ? .clear : .fog
    }

    var word: String {
        switch self {
        case .clear: return "Clear"
        case .rain: return "Rain"
        case .fog: return "Fog"
        }
    }

    var sky: QSky {
        switch self {
        case .clear: return .clear
        case .rain: return .rain
        case .fog: return .fog
        }
    }

    /// The picture on the tile: sun and cloud for clear, a cloud for rain, nothing in fog.
    var picture: String? {
        switch self {
        case .clear: return QArt.sunCloud.rawValue
        case .rain: return "QuibCloud"
        case .fog: return nil
        }
    }
}

/// The last seven days as seven small skies, oldest first, on one card. They rise in one
/// after another (they just appear with Reduce Motion).
struct WeekSkiesCard: View {
    let days: [DayProgress]
    let today: DayKey
    let calendar: Calendar
    let dropsDueToday: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    private static let tileHeight: CGFloat = 58
    private static let gap = 0.06

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            Text("Last 7 days").qText(.label, color: QColor.textSecondary)
            HStack(alignment: .top, spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.element.day) { index, day in
                    column(day, index: index)
                }
            }
            Text("Fog means no record for that day. Fog never resets anything.")
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .onAppear { risen = true }
    }

    private func column(_ day: DayProgress, index: Int) -> some View {
        let kind = DaySky.of(day, today: today, dropsDueToday: dropsDueToday)
        let date = day.day.date(calendar: calendar)
        let isToday = day.day == today
        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.narrow)))
                .qText(.label, color: isToday ? QColor.textPrimary : QColor.textMuted)
            SkyTile(kind: kind, isToday: isToday)
                .frame(height: Self.tileHeight)
                .offset(y: risen || reduceMotion ? 0 : 14)
                .opacity(risen ? 1 : 0)
                .animation(
                    QMotion.reduced(QMotion.bouncy.delay(Double(index) * Self.gap), reduceMotion: reduceMotion),
                    value: risen
                )
            Text(kind.word)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isToday ? QColor.textPrimary : QColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(Self.spoken(kind, day: day))
    }

    private static func spoken(_ kind: DaySky, day: DayProgress) -> String {
        let drops = day.stepsDone == 1 ? "1 drop done" : "\(day.stepsDone) drops done"
        switch kind {
        case .clear: return "Clear. \(drops)"
        case .rain: return "Rain. \(drops), more due"
        case .fog: return "Fog. No record"
        }
    }
}

/// One day's sky: a small tile filled with that sky, with its picture on it.
private struct SkyTile: View {
    let kind: DaySky
    let isToday: Bool

    private static let radius: CGFloat = 12

    var body: some View {
        RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
            .fill(kind.sky.gradient)
            .overlay {
                if let picture = kind.picture {
                    Image(picture)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .padding(5)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .strokeBorder(QColor.ink.opacity(isToday ? 0.7 : 0.08), lineWidth: isToday ? 2 : 1)
            }
            .accessibilityHidden(true)
    }
}
