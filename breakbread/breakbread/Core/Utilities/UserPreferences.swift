import Foundation
import SwiftUI

/// Persisted user preferences (AppStorage-backed keys).
enum UserPreferences {
    static let defaultTipPercentKey = "breakbread.defaultTipPercent"
    static let hapticEnabledKey = "breakbread.hapticEnabled"

    static var defaultTipPercent: Double {
        get {
            let stored = UserDefaults.standard.object(forKey: defaultTipPercentKey) as? Double
            return stored ?? TipPreset.twenty.rawValue
        }
        set {
            UserDefaults.standard.set(newValue, forKey: defaultTipPercentKey)
        }
    }

    static var hapticEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: hapticEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: hapticEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: hapticEnabledKey)
        }
    }

    static var defaultTipPreset: TipPreset {
        TipPreset(rawValue: defaultTipPercent) ?? .twenty
    }
}
