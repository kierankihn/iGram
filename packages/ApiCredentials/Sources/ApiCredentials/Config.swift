import Cocoa
import Security

public final class ApiEnvironment {
    public static var apiId:Int32 {
        return localCredentials?.apiId ?? 9
    }
    public static var apiHash:String {
        return localCredentials?.apiHash ?? "3975f648bb682ee889f35483bc618d1c"
    }

    private static let localCredentials: (apiId: Int32, apiHash: String)? = {
        let hexDigits = CharacterSet(charactersIn: "0123456789abcdefABCDEF")
        guard let idValue = Bundle.main.object(forInfoDictionaryKey: "TGApiId") as? String,
              let apiId = Int32(idValue.trimmingCharacters(in: .whitespaces)), apiId > 0,
              let apiHash = (Bundle.main.object(forInfoDictionaryKey: "TGApiHash") as? String)?.trimmingCharacters(in: .whitespaces),
              apiHash.count == 32, apiHash.unicodeScalars.allSatisfy({ hexDigits.contains($0) }) else {
            return nil
        }
        return (apiId, apiHash)
    }()
    
    public static var bundleId: String {
        return "me.kieko.igram"
    }
    public static var teamId: String {
        return ""
    }
    
    
    
    public static var containerURL: URL? {
        guard let containerUrl = containerRootURL?.appendingPathComponent(prefix) else {
            return nil
        }
        try? FileManager.default.createDirectory(at: containerUrl, withIntermediateDirectories: true, attributes: nil)
        return containerUrl
    }

    private static var usesSharedGroupContainer: Bool {
        return !teamId.isEmpty && signingTeamIdentifier == teamId
    }

    private static let containerRootURL: URL? = {
        if usesSharedGroupContainer {
            return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent(group, isDirectory: true)
    }()

    private static let signingTeamIdentifier: String? = {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code = code else {
            return nil
        }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode = staticCode else {
            return nil
        }
        var information: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess, let signing = information as? [String: Any] else {
            return nil
        }
        return signing[kSecCodeInfoTeamIdentifier as String] as? String
    }()
    
    public static func migrate() {
        if isolatedTestProfile != nil {
            return
        }
        if let containerURL = containerURL, let legacy = legacyContainerURL, let sequence = FileManager.default.enumerator(atPath: legacy.path) {
            let contents = try? FileManager.default.contentsOfDirectory(at: containerURL, includingPropertiesForKeys: nil, options: [])
            if let contents = contents, !contents.isEmpty {
                return
            }
            for value in sequence {
                if let value = value as? String {
                    if !prefixList.contains(value) && !value.hasPrefix("debug-") {
                        try? FileManager.default.moveItem(at: legacy.appendingPathComponent(value), to: containerURL.appendingPathComponent(value))
                    }
                }
            }
        }
    }
    
    public static var legacyContainerURL: URL? {
        return containerRootURL
    }
    
    public static var group: String {
        return teamId.isEmpty ? bundleId : teamId + "." + bundleId
    }
    
    public static var appData: Data {
        let apiData = evaluateApiData() ?? ""
        let dict:[String: String] = ["bundleId": bundleId, "data": apiData]
        return try! JSONSerialization.data(withJSONObject: dict, options: [])
    }
    public static var language: String {
        return "macos"
    }
    
    public static var isolatedTestProfile: String? {
        guard Configuration.value(for: .source) == "DEBUG", let value = ProcessInfo.processInfo.environment["TG_ISOLATED_PROFILE"], !value.isEmpty, value.count <= 32 else {
            return nil
        }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        guard value.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }
        return value
    }

    public static var keychainScope: String? {
        let prefix = ApiEnvironment.prefix
        return prefix == "debug" || prefix.hasPrefix("debug-") ? prefix : nil
    }

    public static var prefixList:[String] {
        return ["debug", "stable", "appstore", "beta"]
    }
    
    public static var prefix: String {
        var prefix: String = ""
        switch Configuration.value(for: .source) {
        case "DEBUG":
            if let profile = isolatedTestProfile {
                prefix = "debug-" + profile
            } else {
                prefix = "debug"
            }
        case "STABLE":
            prefix = "stable"
        case "APP_STORE":
            prefix = "appstore"
        default:
            prefix = "beta"
        }
        return prefix
    }
    
    public static var version: String {
        var suffix: String = ""
        
        suffix = Configuration.value(for: .source) ?? "DEBUG"
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? ""
        return "\(shortVersion) \(suffix)"
    }
    
}



