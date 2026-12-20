import SwiftUI

/// How Quib stands. Each posture is one whole piece of artwork in `Mascot.xcassets`; some
/// postures share a picture.
public enum QMascotPose: String, CaseIterable, Sendable {
    case idle, wave, cheer, think, proud, sleepy, point, shy

    /// The image set drawn for this posture. Idle and proud share the proud picture; sleepy
    /// and shy share the shy one.
    public var artName: String {
        switch self {
        case .idle, .proud: return "QuibProud"
        case .sleepy, .shy: return "QuibShy"
        case .wave: return "QuibWave"
        case .cheer: return "QuibCheer"
        case .think: return "QuibThink"
        case .point: return "QuibPoint"
        }
    }

    /// Spoken after "Quib" when he is a button, for example "Quib, waving".
    public var accessibilityDescription: String {
        switch self {
        case .idle: return "calm"
        case .wave: return "waving"
        case .cheer: return "cheering"
        case .think: return "thinking"
        case .proud: return "proud"
        case .sleepy: return "sleepy"
        case .point: return "pointing"
        case .shy: return "shy"
        }
    }
}

/// Which way Quib looks. The artwork faces the trailing side; `.leading` mirrors him.
/// In a right-to-left layout both are mirrored again, so `.trailing` always means "toward
/// the end of the line".
public enum QMascotFacing: Sendable {
    case trailing
    case leading
}

/// The older mood names, kept so screens can describe a feeling and get a posture.
public enum QMascotMood: String, CaseIterable, Sendable {
    case idle, happy, curious, proud, sleepy, cheering, thinking

    public var pose: QMascotPose {
        switch self {
        case .idle: return .idle
        case .happy: return .wave
        case .curious: return .point
        case .proud: return .proud
        case .sleepy: return .sleepy
        case .cheering: return .cheer
        case .thinking: return .think
        }
    }
}
