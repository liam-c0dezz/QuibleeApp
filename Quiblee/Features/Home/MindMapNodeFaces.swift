import SwiftUI
import QuibleeCore

// What each node of the sky map looks like. The cloud is the `QuibCloud` picture; the drop
// and the rain button are plain cards.

/// A saved reel: the cloud picture with the reel's name on it. A holding cloud (no plan yet)
/// is dimmed and carries a lock. Clouds bob gently, each at its own pace.
struct SkyCloudFace: View {
    let title: String
    let detail: String
    let isHolding: Bool
    let showsLock: Bool
    /// Any number that differs between neighbours, so they do not bob in step.
    let seed: Int

    private static let basePeriod = 5.0

    var body: some View {
        ZStack {
            Image("QuibCloud")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .grayscale(isHolding ? 0.5 : 0)
                .opacity(isHolding ? 0.66 : 1)
                .shadow(color: QColor.ink.opacity(0.2), radius: 10, x: 0, y: 8)
                .accessibilityHidden(true)
            words
                .padding(.horizontal, 40)
                .offset(y: 16)
        }
        .qFloat(amplitude: 4, period: Self.basePeriod + Double(seed % 3))
    }

    private var words: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(QColor.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            HStack(spacing: 4) {
                if showsLock {
                    QIconView(.lockClosed, size: 11)
                        .accessibilityHidden(true)
                }
                Text(detail)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(QColor.textSecondary)
        }
    }
}

/// One step of a plan, hanging under its cloud: a rounded card with a check bead. A finished
/// drop is sun yellow; a drop that is not next yet is quieter.
struct SkyDropFace: View {
    let title: String
    let detail: String
    let isDone: Bool
    let isLater: Bool

    private static let radius: CGFloat = 26
    private static let bead: CGFloat = 26

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(isDone ? QColor.ink : QColor.mist.opacity(0.4))
                .frame(width: Self.bead, height: Self.bead)
                .overlay {
                    QIconView(.check, size: 14)
                        .foregroundStyle(QColor.white)
                        .opacity(isDone ? 1 : 0)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(QColor.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(detail)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(QColor.ink.opacity(0.68))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                .fill(isDone ? QGradient.bright : QGradient.white)
                .shadow(color: QColor.ink.opacity(0.18), radius: 10, x: 0, y: 6)
        }
        .opacity(isLater ? 0.78 : 1)
    }
}

/// "Make it rain", under a holding cloud. It shows a lock while a plan needs a pass.
struct SkyRainFace: View {
    let isLocked: Bool

    var body: some View {
        HStack(spacing: 8) {
            QIconView(isLocked ? .lockClosed : .sparkles, size: 16)
                .accessibilityHidden(true)
            Text("Make it rain")
                .font(.system(size: 15, weight: .heavy))
                .lineLimit(1)
        }
        .foregroundStyle(QColor.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Capsule(style: .continuous)
                .fill(QGradient.white)
                .shadow(color: QColor.ink.opacity(0.18), radius: 10, x: 0, y: 6)
        }
    }
}
