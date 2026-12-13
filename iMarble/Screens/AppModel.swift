import SwiftUI
import Observation

struct MatchConfig: Identifiable, Equatable {
    let id = UUID()
    var mode: Mode
    var level: Level
    var decade: Decade
    var forKeeps: Bool
    var daily: DailyChallenge?
}

enum Route: Hashable {
    case modes
    case setup(ModeChoice)
    case collection
    case records
}

enum ModeChoice: Hashable {
    case mode(Mode)
    case daily
}

@MainActor
@Observable
final class AppModel {
    let store: Store
    let uiTesting: Bool

    var settings: SettingsData {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            applyFeedbackSettings()
        }
    }

    var progress: PlayerProgress
    var path: [Route] = []
    var activeMatch: MatchConfig?
    var showSettings = false
    var introFinished: Bool
    var saveFailedNotice = false
    private var saveFailedShown = false

    init() {
        let testing = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        uiTesting = testing
        store = Store.make(uiTesting: testing)
        var loaded = store.loadSettings()
        if testing { loaded = SettingsData(language: .en) }
        settings = loaded
        progress = store.loadProgress()
        introFinished = testing
        applyFeedbackSettings()
        #if DEBUG
        applyDebugArguments()
        #endif
    }

    #if DEBUG
    /// Debug builds only: lets the rival play both sides, and opens a screen directly.
    @ObservationIgnored private(set) var debugAutoplay = false
    /// `-seed N`: the same layout and toss every time, for store screenshots.
    @ObservationIgnored private(set) var debugSeed: UInt32?
    /// `-freezeAfter N`: the match stops at the start of the turn after the Nth shot.
    @ObservationIgnored private(set) var debugFreezeAfter: Int?

    private func applyDebugArguments() {
        let args = ProcessInfo.processInfo.arguments
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        debugAutoplay = args.contains("-autoplay")
        debugSeed = value("-seed").flatMap { UInt32($0) }
        debugFreezeAfter = value("-freezeAfter").flatMap { Int($0) }
        if let lang = value("-lang").flatMap(Language.init(rawValue:)) { settings.language = lang }
        if let look = value("-appearance").flatMap(Appearance.init(rawValue:)) { settings.appearance = look }
        if let d = value("-decade").flatMap(Int.init).flatMap(Decade.init(rawValue:)) { progress.decade = d }
        if args.contains("-skipIntro") { introFinished = true }
        if let m = value("-demo") {
            introFinished = true
            if m == "daily" {
                let d = daily
                activeMatch = MatchConfig(mode: d.mode, level: d.level, decade: d.decade, forKeeps: false, daily: d)
            } else if let mode = Mode(rawValue: m) {
                activeMatch = MatchConfig(mode: mode, level: .champion, decade: progress.decade, forKeeps: args.contains("-keeps"), daily: nil)
            }
        }
        switch value("-route") {
        case "modes": path = [.modes]
        case "setup": path = [.modes, .setup(.mode(.ring))]
        case "daily": path = [.modes, .setup(.daily)]
        case "collection": path = [.collection]
        case "records": path = [.records]
        case "settings": showSettings = true
        default: break
        }
    }
    #endif

    var lang: Language { settings.language }

    func t(_ key: L10n.Key) -> String { L10n.text(key, settings.language) }

    func t(_ key: L10n.Key, _ n: Int) -> String { String(format: L10n.text(key, settings.language), n) }

    var today: String { DayKey.string(from: Date()) }

    var daily: DailyChallenge { DailyChallenge(day: Date()) }

    var dailyWonToday: Bool { progress.records.lastDailyWin == today }

    func saveProgress() {
        if !store.save(progress) && !saveFailedShown {
            saveFailedShown = true
            saveFailedNotice = true
        }
    }

    func setDecade(_ d: Decade) {
        guard progress.decade != d else { return }
        progress.decade = d
        saveProgress()
    }

    private func applyFeedbackSettings() {
        SoundEngine.shared.enabled = settings.sound
        Haptics.shared.enabled = settings.haptics
    }

    /// "Play" on home: the last mode at the last level, or The Ring against the Rival.
    func quickPlay() {
        start(MatchConfig(mode: progress.lastMode ?? .ring, level: progress.lastMode == nil ? .rival : progress.lastLevel,
                          decade: progress.decade, forKeeps: false, daily: nil))
    }

    func start(_ config: MatchConfig) {
        var c = config
        if c.forKeeps && !progress.pouch.canStake { c.forKeeps = false }
        if c.daily == nil {
            progress.lastMode = c.mode
            progress.lastLevel = c.level
            saveProgress()
        }
        activeMatch = c
    }

    func goHome() {
        activeMatch = nil
        path = []
    }
}
