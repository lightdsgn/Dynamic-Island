import Foundation

/// Chaves de preferências (UserDefaults / @AppStorage).
enum Prefs {
    static let openOnHover = "openOnHover"
    static let allScreens = "allScreens"
    static let rebuildNotification = Notification.Name("IlhaRebuildNotches")
    static let showMascot = "showMascot"
    static let mascotInClosed = "mascotInClosed"

    static let hudVolume = "hudVolume"
    static let hudBrightness = "hudBrightness"
    static let hudBattery = "hudBattery"
    static let hudAudioDevice = "hudAudioDevice"

    static let musicEnabled = "musicEnabled"
    static let calendarEnabled = "calendarEnabled"

    static let weatherEnabled = "weatherEnabled"
    static let weatherCity = "weatherCity"
    static let useFahrenheit = "useFahrenheit"

    static let clipboardEnabled = "clipboardEnabled"
    static let clipboardHistory = "clipboardHistory"

    static let focusMinutes = "focusMinutes"
    static let breakMinutes = "breakMinutes"
    static let timerCountDate = "timerCountDate"
    static let timerCount = "timerCount"

    static let converterFormat = "converterFormat"
    static let converterQuality = "converterQuality"
    static let converterMaxSize = "converterMaxSize"
    static let converterToDownloads = "converterToDownloads"

    static let shelfPaths = "shelfPaths"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            openOnHover: true,
            allScreens: true,
            showMascot: true,
            mascotInClosed: true,
            hudVolume: true,
            hudBrightness: true,
            hudBattery: true,
            hudAudioDevice: true,
            musicEnabled: true,
            calendarEnabled: true,
            weatherEnabled: true,
            weatherCity: "",
            useFahrenheit: false,
            clipboardEnabled: true,
            focusMinutes: 25,
            breakMinutes: 5,
            converterFormat: "png",
            converterQuality: 0.9,
            converterMaxSize: 0,
            converterToDownloads: false
        ])
    }

    static func bool(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }
}
