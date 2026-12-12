import Cocoa

/// The languages Trich ships, and the in-app choice of one.
///
/// Trich follows the Mac's language order by default (System Settings → General → Language & Region,
/// which also has a per-app list). Choosing a language here writes `AppleLanguages` into Trich's own
/// defaults only, the same key that per-app setting uses, and takes effect when Trich opens again.
enum AppLanguage {
    /// Codes match the .lproj folders the String Catalogs build. English first, then by English name.
    static let supported = ["en", "ar", "zh-Hans", "fr", "de", "it", "ja", "ko", "pt-BR", "ru", "es"]

    private static let key = "AppleLanguages"
    /// Passed to the copy that a language change opens, so it waits for this one to quit.
    static let relaunchArgument = "--trich-relaunch"

    /// The language Trich shows right now.
    static var current: String { Bundle.main.preferredLocalizations.first ?? "en" }

    /// True when the language Trich shows is written right to left.
    static var isRightToLeft: Bool { Locale.Language(identifier: current).characterDirection == .rightToLeft }

    /// The locale for lists, numbers and dates that sit inside translated text.
    static var locale: Locale { Locale(identifier: current) }

    /// The language picked in Trich, or nil when Trich follows the Mac.
    static var chosen: String? {
        guard let domain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? ""),
              let list = domain[key] as? [String], let first = list.first else { return nil }
        return Bundle.preferredLocalizations(from: supported, forPreferences: [first]).first
    }

    /// A language's name, written in that language: "Deutsch", "日本語".
    static func name(of code: String) -> String {
        let locale = Locale(identifier: code)
        let name = locale.localizedString(forIdentifier: code) ?? code
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    /// Joins words the way the current language lists them: "beard, eyebrows and scalp".
    static func list(_ words: [String]) -> String {
        guard words.count > 1 else { return words.first ?? "" }
        if current == "en" {
            // Trich's English has no serial comma.
            return words.dropLast().joined(separator: ", ") + " and " + (words.last ?? "")
        }
        let formatter = ListFormatter()
        formatter.locale = locale
        return formatter.string(from: words) ?? words.joined(separator: ", ")
    }

    /// The shipped language the Mac's own language order picks.
    static var systemLanguage: String {
        let global = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?[key] as? [String]
            ?? Locale.preferredLanguages
        return Bundle.preferredLocalizations(from: supported, forPreferences: global).first ?? "en"
    }

    // MARK: Choosing

    /// "Language" with "Same as Mac" and every shipped language, for the Detection menus.
    @MainActor
    static func menuItem() -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: "Language"), action: nil, keyEquivalent: "")
        let menu = NSMenu()
        let chosen = self.chosen
        let system = NSMenuItem(title: String(localized: "Same as Mac"), action: #selector(Target.choose(_:)), keyEquivalent: "")
        system.target = Target.shared
        system.state = chosen == nil ? .on : .off
        menu.addItem(system)
        menu.addItem(.separator())
        for code in supported {
            let row = NSMenuItem(title: name(of: code), action: #selector(Target.choose(_:)), keyEquivalent: "")
            row.target = Target.shared
            row.representedObject = code
            row.state = chosen == code ? .on : .off
            menu.addItem(row)
        }
        item.submenu = menu
        return item
    }

    /// A pop-up for the welcome step. Picking a language reopens Trich in it straight away.
    @MainActor
    static func popUpButton() -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.addItem(withTitle: String(localized: "Same as Mac (\(name(of: current)))",
                                         comment: "Language pop-up. The argument is the language Trich shows now"))
        button.menu?.addItem(.separator())
        for code in supported {
            button.addItem(withTitle: name(of: code))
            button.lastItem?.representedObject = code
        }
        if let chosen, let index = supported.firstIndex(of: chosen) { button.selectItem(at: index + 2) }
        button.target = Target.shared
        button.action = #selector(Target.popUpChanged(_:))
        button.setAccessibilityLabel(String(localized: "Language"))
        return button
    }

    /// Saves the choice. Returns true if it changes what Trich shows.
    @discardableResult
    @MainActor
    static func choose(_ code: String?) -> Bool {
        let before = current
        if let code {
            UserDefaults.standard.set([code], forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
        return (code ?? systemLanguage) != before
    }

    /// Opens a fresh copy of Trich and quits this one.
    @MainActor
    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [relaunchArgument]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if error == nil { NSApp.terminate(nil) }
            }
        }
    }

    /// Menu and pop-up actions need an object to call.
    @MainActor
    final class Target: NSObject {
        static let shared = Target()

        @objc func choose(_ sender: NSMenuItem) {
            let code = sender.representedObject as? String
            guard AppLanguage.choose(code) else { return }
            let name = AppLanguage.name(of: code ?? AppLanguage.systemLanguage)
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = String(localized: "Restart Trich in \(name)?",
                                       comment: "The argument is a language name, written in that language")
            alert.informativeText = String(localized: "Trich switches language when it opens again. Detection picks up where it left off.")
            alert.addButton(withTitle: String(localized: "Restart Now"))
            alert.addButton(withTitle: String(localized: "Later")).keyEquivalent = "\u{1b}"
            if alert.runModal() == .alertFirstButtonReturn { AppLanguage.relaunch() }
        }

        @objc func popUpChanged(_ sender: NSPopUpButton) {
            if AppLanguage.choose(sender.selectedItem?.representedObject as? String) { AppLanguage.relaunch() }
        }
    }
}
