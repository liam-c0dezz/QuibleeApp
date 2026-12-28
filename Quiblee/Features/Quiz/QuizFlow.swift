import SwiftUI
import QuibleeCore

/// The importance quiz ("how heavy is this cloud"), shown as a full-screen cover for one reel.
///
/// It sits on a light overcast sky while the questions are asked and turns to a rain sky while
/// the plan is written (a plan is the rain that falls from a cloud). Answers are frosted cards;
/// the picked one is sky blue. The scoring and the questions are unchanged.
///
/// In plain logic:
/// 1. If the reel has no caption and no note, ask for one line first (optional).
/// 2. Ask the six questions in order, one per screen. Every question starts on a middle answer,
///    so "Next question" always works; tapping an answer changes it (one selection haptic).
/// 3. While answering, the importance number counts to its new value and the plan size
///    changes, with one line of text answering each pick. No mascot here.
/// 4. After the last question, `AppState.submitQuiz` asks for the plan while the "writing your
///    plan" moment plays (a cloud under rain). Then one of three things happens:
///    - a plan came back: the quiz closes and the map shows the new steps. The map opens the
///      plan-ready sheet after the first plan ever (it watches `freshPlanReelId`);
///    - the pass refused it (`PlanLockReason`): no plan is shown. AppState has kept the reel
///      waiting and set `paywallContext`; the quiz closes so the map can open the paywall;
///    - it failed: the last question comes back with the reason. Answers are kept.
/// 5. "Later" closes early and keeps the reel saved, unanswered.
@MainActor
struct QuizFlow: View {
    private let reelId: UUID

    init(reelId: UUID) {
        self.reelId = reelId
    }

    private enum Stage: Equatable {
        case asking
        case writing
    }

    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var answers: [String: Int] = [:]
    /// -1 is the optional note page; 0 ... 5 are the questions.
    @State private var page = 0
    @State private var forward = true
    @State private var stage: Stage = .asking
    @State private var note = ""
    @State private var askedForNote = false
    @State private var failure: String?

    private static let minimumWritingSeconds = 2.1
    private static let minimumWritingSecondsReduced = 0.6
    private static let fallbackFailure = "Could not write the plan. Your answers are saved. Try again."

    private let questions = QuizScoring.questions
    private var result: QuizResult { QuizScoring.score(answers) }
    private var reel: Reel? { app.reel(id: reelId) }
    private var lowestPage: Int { askedForNote ? -1 : 0 }
    private var sky: QSky { stage == .writing ? .rain : .overcast }

    var body: some View {
        ZStack {
            QSkyBackground(sky, clouds: 4)
            switch stage {
            case .asking:
                asking
                    .transition(.opacity)
            case .writing:
                QuizWritingView()
                    .transition(.opacity)
            }
        }
        .environment(\.qSky, sky)
        .qAnimation(QMotion.monument, value: stage, reduceMotion: reduceMotion)
        .onAppear(perform: start)
    }

    // MARK: Asking

    private var asking: some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            QuizTopBar(page: page, count: questions.count, onBack: back, onLater: close)
            if page < 0 {
                QuizNotePage(
                    text: $note, platform: reel?.platform ?? .other,
                    onDone: saveNoteAndContinue, onSkip: { go(to: 0) }
                )
                .transition(pageTransition)
            } else if questions.indices.contains(page) {
                questionPage(questions[page])
            }
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .padding(.bottom, QSpace.m)
    }

    private func questionPage(_ question: QuizQuestion) -> some View {
        let answer = answers[question.id] ?? question.fallback
        let isLast = page == questions.count - 1
        return VStack(alignment: .leading, spacing: QSpace.l) {
            ScrollView {
                VStack(alignment: .leading, spacing: QSpace.l) {
                    Text(QuizVoice.line(for: question, answer: answer, areaTitle: areaTitle(at: answer)))
                        .qText(.bodyStrong, color: sky.onSky.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                        .qSlideSwap(answer, from: .bottom)
                    Text(question.prompt)
                        .qText(.title, color: sky.onSky)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 74, alignment: .topLeading)
                    QuizMeter(importance: result.importance, intensity: result.intensity)
                    answerView(question, answer: answer)
                        .padding(.top, QSpace.s)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, QSpace.m)
                .id(page)
                .transition(pageTransition)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            if let failure {
                Text(failure)
                    .qText(.caption, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(QSpace.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .qSlabBackground(.slab, radius: 16)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
            QPillButton(
                isLast ? (failure == nil ? "Write my plan" : "Try again") : "Next question", icon: .arrowRight,
                style: isLast ? .primary : .secondary, haptic: .navigate
            ) {
                next()
            }
        }
        .qAnimation(QMotion.spring, value: failure, reduceMotion: reduceMotion)
    }

    @ViewBuilder
    private func answerView(_ question: QuizQuestion, answer: Int) -> some View {
        switch question.kind {
        case .scale(let low, let high):
            let ends = QuizVoice.scaleEnds(for: question, low: low, high: high)
            QuizScale(value: answer, range: question.range, low: ends.low, high: ends.high) { value in
                pick(value, for: question)
            }
            .padding(.top, QSpace.s)
        case .area:
            QuizOptions(options: areaTitles, selectedIndex: answer - question.range.lowerBound, columns: 2) { index in
                pick(question.range.lowerBound + index, for: question)
            }
        case .choice(let options):
            QuizOptions(
                options: options, selectedIndex: answer - question.range.lowerBound,
                columns: options.count > 4 ? 2 : 1
            ) { index in
                pick(question.range.lowerBound + index, for: question)
            }
        }
    }

    /// Forward slides the new page in from the trailing edge; back slides it in from the leading edge.
    private var pageTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: Areas

    /// The six life areas in quiz order, with the person's own titles where they have them.
    private var areaTitles: [String] {
        QuizScoring.areaKeys.enumerated().map { position, key in
            app.areas.first { $0.key == key }?.title ?? QColor.areaName(position)
        }
    }

    private func areaTitle(at position: Int) -> String {
        let titles = areaTitles
        return titles.indices.contains(position) ? titles[position] : QColor.areaName(position)
    }

    // MARK: Actions

    private func start() {
        guard let reel else { return }
        answers = QuizScoring.normalized(reel.quiz ?? [:])
        let hasWords = !(reel.caption ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !(reel.userNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if !hasWords {
            askedForNote = true
            page = -1
        }
    }

    private func saveNoteAndContinue() {
        app.setNote(note, forReel: reelId)
        go(to: 0)
    }

    private func pick(_ value: Int, for question: QuizQuestion) {
        guard answers[question.id] != value else { return }
        QHaptics.shared.play(.select)
        qWithAnimation(QMotion.spring, reduceMotion: reduceMotion) { answers[question.id] = value }
    }

    private func next() {
        if page < questions.count - 1 {
            go(to: page + 1)
        } else {
            finish()
        }
    }

    private func back() {
        if page > lowestPage {
            go(to: page - 1)
        } else {
            close()
        }
    }

    private func close() {
        app.quizReelId = nil
    }

    private func go(to target: Int) {
        let clamped = min(max(target, lowestPage), questions.count - 1)
        guard clamped != page else { return }
        forward = clamped > page
        failure = nil
        qWithAnimation(QMotion.heavy, reduceMotion: reduceMotion) { page = clamped }
    }

    // MARK: Writing

    private func finish() {
        guard stage == .asking else { return }
        let started = Date()
        failure = nil
        qWithAnimation(QMotion.monument, reduceMotion: reduceMotion) { stage = .writing }
        Task { await write(startedAt: started) }
    }

    private func write(startedAt started: Date) async {
        let plan = await app.submitQuiz(reelId: reelId, answers: QuizScoring.normalized(answers))
        guard plan != nil else {
            if case .allowanceReached(let lockedId) = app.paywallContext, lockedId == reelId {
                // Locked by the pass: no plan is shown. The map opens the paywall.
                QHaptics.shared.play(.warning)
                close()
            } else {
                showFailure()
            }
            return
        }
        // Let the writing moment land even when the plan was written instantly on the phone.
        let minimum = reduceMotion ? Self.minimumWritingSecondsReduced : Self.minimumWritingSeconds
        let remaining = minimum - Date().timeIntervalSince(started)
        if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
        QHaptics.shared.play(.planReady)
        close()
    }

    /// Writing failed (no connection, or the server said no for another reason). Back to the
    /// last question with the reason, so "Try again" is one tap.
    private func showFailure() {
        failure = app.toast ?? Self.fallbackFailure
        app.toast = nil
        QHaptics.shared.play(.error)
        qWithAnimation(QMotion.monument, reduceMotion: reduceMotion) { stage = .asking }
    }
}

/// Back, the sun-yellow progress bar that fills from question to question, and "Later".
private struct QuizTopBar: View {
    let page: Int
    let count: Int
    let onBack: () -> Void
    let onLater: () -> Void

    @Environment(\.qSky) private var sky

    var body: some View {
        HStack(spacing: QSpace.m) {
            QCircleButton(.arrowLeft, label: "Back", action: onBack)
            QProgressBar(value: Double(max(page, -1) + 1) / Double(max(count, 1)), tint: QColor.bright)
                .accessibilityLabel(page < 0 ? "Before the questions" : "Question \(page + 1) of \(count)")
            Button(action: onLater) {
                Text("Later")
                    .qText(.label, color: sky.onSky.opacity(0.8))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(QPressableStyle(haptic: .navigate))
            .accessibilityHint("Closes the questions. The reel stays saved.")
        }
    }
}
