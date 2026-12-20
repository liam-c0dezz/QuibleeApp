import SwiftUI
import QuibleeCore

/// Every sheet the map can open. Only one is open at a time; asking for another while one is
/// open closes it first and opens the new one once it has gone.
enum MapSheet: Identifiable, Equatable {
    case capture
    case settings
    case today
    case progress
    case reel(UUID)
    case focus(stepId: UUID)
    case paywall(PaywallContext)

    var id: String {
        switch self {
        case .capture: return "capture"
        case .settings: return "settings"
        case .today: return "today"
        case .progress: return "progress"
        case .reel(let id): return "reel-\(id.uuidString)"
        case .focus(let id): return "focus-\(id.uuidString)"
        case .paywall(let context): return "paywall-\(context.id)"
        }
    }

    var isPaywall: Bool {
        if case .paywall = self { return true }
        return false
    }
}

/// What the map can open: a sheet, or the quiz as a full-screen cover.
enum MapRoute: Equatable {
    case sheet(MapSheet)
    case quiz(UUID)
}

/// Which reel's quiz is showing.
struct ReelSelection: Identifiable, Equatable {
    let id: UUID
}

/// The content of each sheet the map opens.
@MainActor
struct MapSheetContent: View {
    let sheet: MapSheet
    let onSaved: (Reel) -> Void
    let onClose: () -> Void
    let onOpenProgress: () -> Void
    let onUnlocked: (PaywallContext) -> Void

    var body: some View {
        switch sheet {
        case .capture:
            CaptureSheet(onSaved: onSaved)
        case .settings:
            SettingsView()
        case .today:
            TodayView(isExpanded: true, onClose: onClose)
                .background(QGround())
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(QRadius.card)
                .presentationBackground(QGradient.ground)
        case .progress:
            ProgressScreen()
        case .reel(let reelId):
            ReelDetailView(reelId: reelId)
        case .focus(let stepId):
            StepFocusSheet(stepId: stepId)
                .environment(\.focusOpenProgress, onOpenProgress)
        case .paywall(let context):
            PaywallView(context: context, onUnlocked: { onUnlocked(context) })
        }
    }
}
