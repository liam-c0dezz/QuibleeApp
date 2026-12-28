import SwiftUI
import UIKit
import QuibleeCore

/// Settings, on a clear sky, as a stack of evenly spaced frosted cards with ink text.
/// No mascot and no mascot options.
///
/// In plain logic: your name; the daily nudge (permission asked only when switched on) and its
/// time, and habit reminders; haptics; the pass ("Downpour is on", "Drizzle is on" with the
/// plans left this month, or "See passes"), which opens the paywall; Climate, Widgets and
/// Acknowledgements; manage subscription, restore purchases, privacy and terms; an erase that
/// asks first and deletes the person's data on the server before it clears the phone; and the
/// app version.
@MainActor
struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(StoreService.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var reminders = ReminderService()
    @State private var name = ""
    @State private var restoring = false
    @State private var confirmReset = false
    @State private var erasing = false
    @State private var eraseFailed = false
    @State private var page: SettingsPage?
    @AppStorage("reminders.steps.on") private var stepRemindersOn = false
    @AppStorage("haptics.on") private var hapticsOn = true

    private static let maxName = 40
    private static let nudgeStep = 15
    private static let sheetHandOff: UInt64 = 350_000_000
    private static let sky = QSky.clear
    private static let eraseConfirmation = "This permanently deletes your saved reels, plans and history "
        + "from this phone and from Quiblee\u{2019}s servers. It cannot be undone. "
        + "It does not cancel a subscription: to cancel, use Manage subscription, which opens the App Store."
    private static let eraseFailure = "Could not reach Quiblee\u{2019}s server, so nothing was erased. "
        + "Your reels, plans and history are still here. Check your connection and try again."

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                HStack {
                    Text("Settings")
                        .qText(.title, color: Self.sky.onSky)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    QCircleButton(.xMark, label: "Close") { dismiss() }
                }
                nameCard
                remindersCard
                hapticsCard
                passCard
                pagesCard
                accountCard
                eraseSection
                versionLine
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .qSky(Self.sky, clouds: 3)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(Self.sky.gradient)
        .task {
            name = app.displayName
            await reminders.refreshPermission()
        }
        .interactiveDismissDisabled(erasing)
        .sheet(item: $page) { page in
            switch page {
            case .progress: ProgressScreen()
            case .widgets: WidgetsGalleryView()
            case .acknowledgements: AcknowledgementsView()
            }
        }
        .confirmationDialog("Erase everything?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { erase() }
            Button("Keep everything", role: .cancel) {}
        } message: {
            Text(Self.eraseConfirmation)
        }
    }

    // MARK: Cards

    private var nameCard: some View {
        SettingsCard(label: "Your name", index: 1) {
            TextField("", text: $name, prompt: Text("What should Quiblee call you?").foregroundColor(QColor.textMuted))
                .font(QType.body)
                .foregroundStyle(QColor.textPrimary)
                .tint(QColor.blueDeep)
                .submitLabel(.done)
                .onSubmit(saveName)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(QColor.slabRaised))
                .onChange(of: name) { _, value in
                    if value.count > Self.maxName { name = String(value.prefix(Self.maxName)) }
                }
                .accessibilityLabel("Your name")
        }
    }

    /// What the pass allows. Tapping it opens the paywall to buy, change or see the passes.
    private var passCard: some View {
        SettingsCard(index: 4) {
            SettingsRow(title: passTitle, detail: passDetail) { openPaywall() }
            Text(BackendFactory.isConfigured
                 ? "Plans are written by Quiblee\u{2019}s server."
                 : "Plans are written on this phone.")
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var passTitle: String {
        switch app.passTier {
        case .unlimited: return "\(PassName.unlimited) is on"
        case .starter: return "\(PassName.starter) is on"
        case .free: return "See passes"
        }
    }

    private var passDetail: String {
        switch app.passTier {
        case .unlimited:
            return "Every reel gets a plan"
        case .starter:
            let left = app.plansLeftThisMonth ?? 0
            return left == 1 ? "1 plan left this month" : "\(left) plans left this month"
        case .free:
            return "Saving is free. Plans need a pass."
        }
    }

    private var pagesCard: some View {
        SettingsCard(index: 5) {
            SettingsRow(title: "Climate", detail: "Your week and what you acted on") { page = .progress }
            SettingsRow(title: "Widgets", detail: "Three for the Home and Lock Screen") { page = .widgets }
            SettingsRow(title: "Acknowledgements", detail: "Open-source licences") { page = .acknowledgements }
        }
    }

    private var remindersCard: some View {
        SettingsCard(index: 2) {
            SettingsToggleRow(
                title: "A daily nudge",
                detail: reminders.isDailyOn ? "Every day at \(DayPlanner.clock(reminders.dailyMinute))" : "Off",
                isOn: Binding(
                    get: { reminders.isDailyOn },
                    set: { on in Task { await reminders.setDaily(on, stepsToday: app.agenda.count) } }
                )
            )
            if reminders.isDailyOn {
                nudgeTime
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            SettingsToggleRow(
                title: "Habit reminders",
                detail: "One at each habit\u{2019}s time",
                isOn: Binding(get: { stepRemindersOn }, set: { on in setStepReminders(on) })
            )
            if reminders.permission == .denied {
                SettingsRow(
                    title: "Notifications are off for Quiblee", detail: "Open iOS Settings to turn them on",
                    icon: .arrowTopRightOnSquare
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .transition(.opacity)
            }
        }
        .qAnimation(QMotion.heavy, value: reminders.isDailyOn, reduceMotion: reduceMotion)
    }

    /// The nudge time, moved a quarter hour at a time with the two round buttons.
    private var nudgeTime: some View {
        HStack(spacing: QSpace.m) {
            nudgeButton(-Self.nudgeStep)
            Text(DayPlanner.clock(reminders.dailyMinute))
                .qText(.title, color: QColor.textPrimary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(reminders.dailyMinute)))
                .qAnimation(QMotion.snap, value: reminders.dailyMinute, reduceMotion: reduceMotion)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Nudge time")
                .accessibilityValue(DayPlanner.clock(reminders.dailyMinute))
            nudgeButton(Self.nudgeStep)
        }
    }

    private func nudgeButton(_ minutes: Int) -> some View {
        QCircleButton(
            minutes < 0 ? .minus : .plus,
            label: minutes < 0 ? "15 minutes earlier" : "15 minutes later"
        ) {
            Task { await reminders.setDailyMinute(reminders.dailyMinute + minutes, stepsToday: app.agenda.count) }
        }
    }

    private var hapticsCard: some View {
        SettingsCard(index: 3) {
            SettingsToggleRow(
                title: "Haptics",
                detail: "Taps and thumps",
                isOn: Binding(
                    get: { hapticsOn },
                    set: { on in
                        hapticsOn = on
                        QHaptics.shared.isEnabled = on
                    }
                )
            )
        }
    }

    private var accountCard: some View {
        SettingsCard(label: "Subscription and legal", index: 6) {
            link("Manage subscription", to: "https://apps.apple.com/account/subscriptions")
            SettingsRow(title: restoring ? "Restoring..." : "Restore purchases", icon: .arrowPath) { restore() }
                .disabled(restoring)
            if let message = store.message {
                Text(message)
                    .qText(.caption, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            link("Privacy", to: "https://quiblee.app/privacy")
            link("Terms", to: "https://quiblee.app/terms")
        }
        .qAnimation(QMotion.spring, value: store.message, reduceMotion: reduceMotion)
    }

    @ViewBuilder
    private func link(_ title: String, to address: String) -> some View {
        if let url = URL(string: address) {
            SettingsRow(title: title, icon: .arrowTopRightOnSquare) { openURL(url) }
                .accessibilityHint("Opens outside the app")
        }
    }

    /// The erase button, with the reason under it when the last try did not go through.
    private var eraseSection: some View {
        VStack(spacing: QSpace.s) {
            QPillButton(
                erasing ? "Erasing..." : "Erase everything and start over",
                icon: .arrowPath, style: .secondary
            ) {
                confirmReset = true
            }
            .disabled(erasing)
            .accessibilityHint("Asks before erasing")
            if eraseFailed {
                Text(Self.eraseFailure)
                    .qText(.caption, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(QSpace.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .qSlabBackground(.slab, radius: 16)
                    .transition(.opacity)
            }
        }
        .qAnimation(QMotion.spring, value: eraseFailed, reduceMotion: reduceMotion)
        .qAppear(index: 7)
    }

    @ViewBuilder
    private var versionLine: some View {
        if let version = Self.versionText {
            Text(version)
                .qText(.caption, color: Self.sky.onSky.opacity(0.7))
                .frame(maxWidth: .infinity)
                .qAppear(index: 8)
        }
    }

    /// "Quiblee 1.0 (3)": the version and build this copy of the app was made from.
    private static var versionText: String? {
        let info = Bundle.main.infoDictionary
        guard let version = info?["CFBundleShortVersionString"] as? String else { return nil }
        guard let build = info?["CFBundleVersion"] as? String else { return "Quiblee \(version)" }
        return "Quiblee \(version) (\(build))"
    }

    // MARK: Actions

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // AppState has one setter for the name; onboarding is already done, so this only renames.
        app.completeOnboarding(name: trimmed)
        QHaptics.shared.play(.success)
    }

    private func openPaywall() {
        dismiss()
        Task {
            try? await Task.sleep(nanoseconds: Self.sheetHandOff)
            app.paywallContext = .settings
        }
    }

    private func restore() {
        restoring = true
        Task {
            await store.restore()
            restoring = false
            QHaptics.shared.play(app.hasActivePass ? .success : .tap)
        }
    }

    private func setStepReminders(_ on: Bool) {
        stepRemindersOn = on
        Task {
            if on, await reminders.requestPermission() {
                let steps = app.snapshot.plans.flatMap(\.steps)
                await reminders.scheduleSteps(steps)
            } else {
                stepRemindersOn = false
                await reminders.cancelSteps()
            }
        }
    }

    /// Deletes the server copy first. Only when that is confirmed are the reminders
    /// and the phone's own data cleared; otherwise everything stays and we say so.
    private func erase() {
        guard !erasing else { return }
        erasing = true
        eraseFailed = false
        Task {
            let erased = await app.eraseEverything()
            erasing = false
            guard erased else {
                eraseFailed = true
                QHaptics.shared.play(.warning)
                AccessibilityNotification.Announcement(Self.eraseFailure).post()
                return
            }
            reminders.cancelAll()
            stepRemindersOn = false
            // A purchase belongs to the Apple ID, not to the erased data, so read it again.
            await store.refreshEntitlement()
            QHaptics.shared.play(.success)
            dismiss()
        }
    }
}

/// The pages Settings opens in a sheet.
private enum SettingsPage: String, Identifiable {
    case progress, widgets, acknowledgements

    var id: String { rawValue }
}
