import Foundation

/// User interface language only. The text being edited is always kept in its original language.
enum AppLanguage: String, CaseIterable {
    case english = "en"
    case chinese = "zh-Hans"
    func callAsFunction(_ english: String, _ chinese: String) -> String {
        self == .english ? english : chinese
    }
    static func detect(_ text: String) -> Self {
        text.range(of: #"\p{Han}"#,options:.regularExpression) == nil ? .english : .chinese
    }
}
