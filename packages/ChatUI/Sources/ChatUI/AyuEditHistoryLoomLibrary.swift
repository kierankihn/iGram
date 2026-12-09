import Cocoa
import InputDataUI
import LoomCore
import LoomTelegram
import Postbox
import TelegramCore
import TGUIKit

enum AyuEditHistoryLoomLibrary {
    static func make(arguments: LoomScreenArguments) -> LoomLibraries? {
        guard let message = arguments.native("message", as: Message.self) else {
            return nil
        }
        let libraries = LoomLibraries([LoomTelegramLibraries.ayuEditHistory])
        libraries.implementSource("ayuEditHistory.entries") { _, _, update in
            update(record(for: message))
            return {}
        }
        libraries.implementAction("ayuEditHistory.copy") { args, _ in
            copyToClipboard(args[0].text)
        }
        return libraries
    }

    private static func record(for message: Message) -> Value {
        let entries: [Value] = message.ayuEditHistory.enumerated().map { index, entry in
            .record([
                "id": .int(index),
                "text": .string(entry.text),
                "date": .int(Int(entry.date)),
            ])
        }
        let currentDate = message.editedAttribute?.date ?? message.timestamp
        return .record([
            "entries": .list(entries),
            "currentText": .string(message.text),
            "currentDate": .int(Int(currentDate)),
        ])
    }
}
