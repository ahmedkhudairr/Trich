import Cocoa

/// Whether the lock screen, or a switched-away user session, is up.
///
/// `CGSessionCopyCurrentDictionary` can report `CGSSessionScreenIsLocked`, but that
/// dictionary is undocumented. Both the camera pause and the reminder's focus
/// restore read this flag instead. It is fed by public notifications:
/// `com.apple.screenIsLocked` / `com.apple.screenIsUnlocked`, plus the NSWorkspace
/// session notifications.
///
/// There is no public call that answers "is the screen locked right now", so the
/// flag starts unlocked. Trich is opened by the person, or as a login item after
/// they sign in. Waking the display does not clear the flag: a Mac often wakes
/// onto the lock screen. A missed unlock clears when this session becomes active,
/// or when a Trich menu is about to open, which only happens once someone is there.
@MainActor
enum ScreenLock {
    private(set) static var isLocked = false
    /// StatusBarController sets this so a change pauses and resumes the camera.
    static var onChange: ((Bool) -> Void)?
    private static var tokens: [NSObjectProtocol] = []

    static func start() {
        guard tokens.isEmpty else { return }

        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { setLocked(true) }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { setLocked(false) }

        let workspace = NSWorkspace.shared.notificationCenter
        // Fast user switching and the login window. This session is not usable,
        // so focus must not be handed back and the camera stays paused.
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { setLocked(true) }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { setLocked(false) }
    }

    /// A Trich menu is opening, so the lock screen is not up.
    static func noteUserPresent() {
        setLocked(false)
    }

    private static func setLocked(_ locked: Bool) {
        guard isLocked != locked else { return }
        isLocked = locked
        onChange?(locked)
    }

    private static func observe(_ center: NotificationCenter, _ name: Notification.Name, _ update: @escaping @MainActor () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { update() }
        }
        tokens.append(token)
    }
}
