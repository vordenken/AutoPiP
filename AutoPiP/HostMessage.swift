import Foundation

struct OnboardingSettings: Decodable, Equatable {
    let autoCheck: Bool?
    let autoDownload: Bool?
    let beta: Bool?

    private enum CodingKeys: String, CodingKey {
        case autoCheck, autoDownload, beta
    }

    init?(jsonString: String) {
        guard let settings = try? JSONDecoder().decode(Self.self, from: Data(jsonString.utf8)) else {
            return nil
        }
        self = settings
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // Keep valid fields even when another field is missing or has the wrong type.
        autoCheck = try? values.decode(Bool.self, forKey: .autoCheck)
        autoDownload = try? values.decode(Bool.self, forKey: .autoDownload)
        beta = try? values.decode(Bool.self, forKey: .beta)
    }
}

enum HostMessage: Equatable {
    case openPreferences
    case openURL(URL)
    case onboardingDone(OnboardingSettings)
    case checkForUpdates
    case setAutoCheck(Bool)
    case setAutoDownload(Bool)
    case setBeta(Bool)

    init?(body: String) {
        switch body {
        case "open-preferences": self = .openPreferences
        case "check-for-updates": self = .checkForUpdates
        case "set-auto-check:true": self = .setAutoCheck(true)
        case "set-auto-check:false": self = .setAutoCheck(false)
        case "set-auto-download:true": self = .setAutoDownload(true)
        case "set-auto-download:false": self = .setAutoDownload(false)
        case "set-beta:true": self = .setBeta(true)
        case "set-beta:false": self = .setBeta(false)
        default:
            if body.hasPrefix("open-url:") {
                guard let url = URL(string: String(body.dropFirst("open-url:".count))) else { return nil }
                self = .openURL(url)
            } else if body.hasPrefix("onboarding-done:") {
                guard let settings = OnboardingSettings(jsonString: String(body.dropFirst("onboarding-done:".count))) else {
                    return nil
                }
                self = .onboardingDone(settings)
            } else {
                return nil
            }
        }
    }
}
