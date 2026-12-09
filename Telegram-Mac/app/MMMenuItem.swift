import Cocoa
import Localization

private let applicationMenuItemIdentifiers: Set<String> = ["5kV-Vb-QxS", "Cag-YX-WT6", "4sb-4s-VLi"]

private func applicationMenuItemTitle(_ title: String, identifier: String) -> String {
    guard applicationMenuItemIdentifiers.contains(identifier), let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String, !name.isEmpty else {
        return title
    }
    return title.replacingOccurrences(of: "Telegram", with: name)
}

class MMMenuItem: NSMenuItem {
    override var title: String {
        get {
            if let identifier = identifier?.rawValue {
                return applicationMenuItemTitle(_NSLocalizedString("\(identifier).title"), identifier: identifier)
            }
            return super.title
        }
        set {
            super.title = newValue
        }
    }
}


class MMMenu : NSMenu {
    override var title: String {

        get {
            if let identifier = identifier?.rawValue {
                return _NSLocalizedString("\(identifier).title")
            }
            return super.title
        }
        set {
            super.title = newValue
        }

    }
}
