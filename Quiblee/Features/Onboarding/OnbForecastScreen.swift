import SwiftUI
import QuibleeCore

/// Slide 6: the forecast, on a storm sky. The weekly number counts up beside Quib, one line
/// says what the answers suggest, and three readings put it in weather words.
@MainActor
struct OnbForecastScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.qSky) private var sky

    private static let readingArtSize: CGFloat = 46

    var body: some View {
        let forecast = OnbForecast(picks: model.picks)
        VStack(spacing: 0) {
            Color.clear.frame(height: OnbLayout.headerHeight)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: QSpace.m) {
                    top(week: model.read.weekSaved)
                    OnbHeadline(forecast.line)
                    ForEach(Array(forecast.readings.enumerated()), id: \.offset) { index, reading in
                        row(reading)
                            .qAppear(index: index + 2)
                    }
                    Text("Estimates from your four answers, not measurements.")
                        .qText(.caption, color: sky.onSky.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                        .qAppear(index: 5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, QSpace.margin)
                .padding(.vertical, QSpace.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            OnbActions {
                OnbContinue("See how rain works")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The weekly number on the leading side and Quib on the trailing side.
    private func top(week: Int) -> some View {
        HStack(alignment: .top, spacing: QSpace.m) {
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text("Reels gathering each week")
                    .qText(.bodyStrong, color: sky.onSky.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
                OnbCountUp(week)
                    .qText(.monument, color: sky.onSky)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            OnbQuibSpot(.shy, size: OnbLayout.askQuibSize, entrance: .peekTrailing, facing: .leading)
        }
    }

    private func row(_ reading: OnbReading) -> some View {
        HStack(spacing: QSpace.m) {
            QArtView(reading.art, size: Self.readingArtSize)
            VStack(alignment: .leading, spacing: QSpace.xxs) {
                Text(reading.title)
                    .qText(.bodyStrong, color: QColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(reading.detail)
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(QSpace.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onbCard()
        .accessibilityElement(children: .combine)
    }
}
