import SwiftUI
import MagHueCore

enum Language: String, CaseIterable {
    case chinese = "zh-Hans", english = "en", system
    var chineseUI: Bool {
        self == .chinese || (self == .system && Locale.preferredLanguages.first?.hasPrefix("zh") == true)
    }
}

final class UIStrings: ObservableObject {
    static let shared = UIStrings()
    @Published var language = Language(rawValue: UserDefaults.standard.string(forKey:"interfaceLanguage") ?? "") ?? .chinese {
        didSet { if !ScreenshotMode.isActive {UserDefaults.standard.set(language.rawValue,forKey:"interfaceLanguage")} }
    }
}
func tr(_ en: String,_ zh: String) -> String {
    UIStrings.shared.language.chineseUI ? zh : en
}
extension Stage {
    var title: String {
        switch self {
        case .working: return tr("Working",rawValue)
        case .attention: return tr("Awaiting approval",rawValue)
        case .done: return tr("Completed",rawValue)
        case .error: return tr("Error",rawValue)
        case .idle: return tr("Idle",rawValue)
        }
    }
}
extension Light {
    var title: String {
        switch self {
        case .base: return tr("Follow MagHue",rawValue)
        case .dark: return tr("Off",rawValue)
        case .orange: return tr("Amber",rawValue)
        case .green: return tr("Green",rawValue)
        case .both: return tr("Alternate colors",rawValue)
        }
    }
}
extension ScheduleAction {
    var title: String {
        switch self {
        case .off: return tr(displayName,"熄灭")
        case .green: return tr(displayName,"绿色")
        case .amber: return tr(displayName,"橙色")
        case .system: return tr(displayName,"跟随系统")
        case .automatic: return tr(displayName,"自定义")
        }
    }
}
