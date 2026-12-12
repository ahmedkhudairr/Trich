import AppIntents

// Shortcuts actions, so a Focus mode or an automation can turn Trich on, off, or pause it.
// They act on the running app's StatusBarController and never open a window.

enum TrichIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady
    case detectionOff

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notReady: return "Trich is still starting. Try again in a moment."
        case .detectionOff: return "Detection is off, so there is nothing to pause."
        }
    }
}

@MainActor
private func runningController() throws -> StatusBarController {
    guard let controller = StatusBarController.current else { throw TrichIntentError.notReady }
    return controller
}

struct TurnOnDetectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn On Detection"
    static let description = IntentDescription("Starts watching for a hand at the areas you chose in Trich.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let controller = try runningController()
        controller.setDetection(true)
        controller.resumeNow()
        return .result()
    }
}

struct TurnOffDetectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn Off Detection"
    static let description = IntentDescription("Stops Trich watching and turns the camera off.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        try runningController().setDetection(false)
        return .result()
    }
}

struct PauseDetectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause Detection"
    static let description = IntentDescription("Pauses Trich for a while. Detection comes back on by itself.")
    static let openAppWhenRun = false

    @Parameter(title: "Minutes", default: 60, inclusiveRange: (1, 720))
    var minutes: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Pause detection for \(\.$minutes) minutes")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let controller = try runningController()
        guard controller.detectionIsOn else { throw TrichIntentError.detectionOff }
        controller.pause(for: TimeInterval(minutes) * 60)
        return .result()
    }
}

struct ResumeDetectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Resume Detection"
    static let description = IntentDescription("Ends a pause, so Trich watches again now.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        try runningController().resumeNow()
        return .result()
    }
}

struct TrichShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TurnOnDetectionIntent(),
                    phrases: ["Turn on \(.applicationName)", "Start \(.applicationName)"],
                    shortTitle: "Turn On", systemImageName: "eye")
        AppShortcut(intent: TurnOffDetectionIntent(),
                    phrases: ["Turn off \(.applicationName)", "Stop \(.applicationName)"],
                    shortTitle: "Turn Off", systemImageName: "eye.slash")
        AppShortcut(intent: PauseDetectionIntent(),
                    phrases: ["Pause \(.applicationName)"],
                    shortTitle: "Pause", systemImageName: "pause.circle")
        AppShortcut(intent: ResumeDetectionIntent(),
                    phrases: ["Resume \(.applicationName)"],
                    shortTitle: "Resume", systemImageName: "play.circle")
    }
}
