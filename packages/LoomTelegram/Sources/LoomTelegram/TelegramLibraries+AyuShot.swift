import LoomCore

extension LoomTelegramLibraries {
    public static let ayuShot = LoomLibrary(name: "ayuShot", summary: "Message Shot preview state and export actions for rendering selected chat messages as a shareable image.", functions: [
        LoomFunction("state", kind: .source, access: .app, summary: "Source: a record with ready, loading, hasImage, previewImage, previewWidth, previewHeight, showBackground, showDate, showReactions, showHeaderDecorations, showColorfulReplies and revealSpoilers."),
        LoomFunction("toggle", ["id"], kind: .action, access: .app, summary: "Toggles a Message Shot rendering option (showBackground, showDate, showReactions, showHeaderDecorations, showColorfulReplies or revealSpoilers) and re-renders the preview."),
        LoomFunction("copy", kind: .action, access: .app, summary: "Copies the rendered Message Shot PNG image to the clipboard."),
        LoomFunction("save", kind: .action, access: .app, summary: "Opens a save panel to export the rendered Message Shot PNG image."),
        LoomFunction("sendToSaved", kind: .action, access: .app, summary: "Sends the rendered Message Shot PNG image to Saved Messages."),
    ])
}
