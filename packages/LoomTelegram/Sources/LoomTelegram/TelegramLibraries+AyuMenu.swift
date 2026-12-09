import LoomCore

extension LoomTelegramLibraries {
    public static let ayuMessageDetails = LoomLibrary(name: "ayuMessageDetails", summary: "Inspection details for a single Telegram message: identifiers, timestamps, forwarding origin, counters, media metadata and deletion timestamp.", functions: [
        LoomFunction("details", kind: .source, access: .app, summary: "Source: a record containing raw message metadata fields (messageId, chatId, chatKind, senderId, senderKind, date, editDate, forwardName, forwardId, forwardKind, forwardDate, views, forwards, mediaType, fileName, fileSize, mimeType, width, height, duration, stickerSetName, stickerSetId, groupingKey, autoDeleteTimer, deletedAt)."),
        LoomFunction("copy", ["value"], kind: .action, access: .app, summary: "Copies the given string value to the system pasteboard."),
    ])

    public static let ayuEditHistory = LoomLibrary(name: "ayuEditHistory", summary: "Saved previous text revisions of an edited Telegram message together with its current text.", functions: [
        LoomFunction("entries", kind: .source, access: .app, summary: "Source: a record containing entries (a list of records with id, text and date in Unix seconds), currentText and currentDate."),
        LoomFunction("copy", ["value"], kind: .action, access: .app, summary: "Copies the given revision text to the system pasteboard."),
    ])
}
