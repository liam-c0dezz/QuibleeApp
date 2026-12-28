import SwiftUI
import QuibleeCore

/// What the home sky looks like right now, worked out from the saved reels and today's steps.
///
/// In plain logic:
/// - A cloud is a saved reel. A holding cloud has no plan yet. A drop is one of today's steps.
/// - Sky cover runs from 0 to 8: with drops today it is the share of them still to do; with no
///   drops it is 8 when anything is saved and 0 when nothing is.
/// - The sky is rain while drops are due, clear once they are all done, overcast when clouds
///   are only holding, and clear when nothing is saved.
struct HomeWeather {
    static let fullCover = 8

    let clouds: Int
    let holding: Int
    let dropsToday: Int
    let dropsDue: Int

    @MainActor
    init(app: AppState) {
        let reels = app.visibleReels
        let agenda = app.agenda
        clouds = reels.count
        holding = reels.filter { app.plan(forReel: $0.id) == nil }.count
        dropsToday = agenda.count
        dropsDue = agenda.filter { !$0.isDone }.count
    }

    var cover: Int {
        guard dropsToday > 0 else { return clouds > 0 ? Self.fullCover : 0 }
        return Int((Double(Self.fullCover) * Double(dropsDue) / Double(dropsToday)).rounded())
    }

    var sky: QSky {
        if dropsDue > 0 { return .rain }
        if dropsToday > 0 { return .clear }
        return holding > 0 ? .overcast : .clear
    }

    var headline: String {
        if dropsDue > 0 { return "Rain today: \(dropsDue) \(dropsDue == 1 ? "drop" : "drops")." }
        if dropsToday > 0 { return "Cleared. Sun is out." }
        if holding > 0 { return "\(holding) \(holding == 1 ? "cloud" : "clouds") holding." }
        return clouds == 0 ? "Clear sky. Nothing saved yet." : "Clear sky. No drops due today."
    }
}
