import Foundation
import OndaraMenuCore

/// The Ondara theme manager (`theme-set`), which styles every app and the
/// wallpaper. Ondara Menu asks it to show an external provider's theme
/// (`theme-set --external`) and to go back to Ondara's own (`theme-set --native`).
/// Without the theme manager, an external theme styles only the launcher.
enum DesktopThemes {
    /// `$ONDARA_MENU_THEME_SET` (empty turns this off; tests point it at a
    /// stub), else the theme manager's `~/.local/bin/theme-set`.
    static var themeSet: String? {
        if let path = ProcessInfo.processInfo.environment["ONDARA_MENU_THEME_SET"] {
            return path.isEmpty ? nil : (FileManager.default.isExecutableFile(atPath: Paths.expand(path)) ? Paths.expand(path) : nil)
        }
        let path = NSHomeDirectory() + "/.local/bin/theme-set"
        return FileManager.default.isExecutableFile(atPath: path) ? path : nil
    }

    static var available: Bool { themeSet != nil }

    /// Another of the theme manager's commands, beside `theme-set`; nil when it is not installed
    /// (or too old to have it).
    static func command(_ name: String) -> String? {
        guard let bin = themeSet else { return nil }
        let path = (bin as NSString).deletingLastPathComponent + "/" + name
        return FileManager.default.isExecutableFile(atPath: path) ? path : nil
    }

    /// A theme's wallpapers, from `theme-bg-list`, in the background.
    static func wallpapers(_ args: [String], done: @escaping @MainActor ([Wallpaper], String?) -> Void) {
        guard let bin = command("theme-bg-list") else {
            done([], "The theme manager is too old to list wallpapers; run its ./install.sh again")
            return
        }
        Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: bin)
            process.arguments = args
            process.standardInput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            let output = Pipe()
            process.standardOutput = output
            var list: [Wallpaper] = []
            var error: String?
            do {
                try process.run()
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                list = Wallpaper.parse(String(decoding: data, as: UTF8.self))
                if process.terminationStatus != 0 { error = "Could not list the wallpapers (theme-bg-list exited with status \(process.terminationStatus))" }
            } catch let failure {
                error = "Could not list the wallpapers: \(failure.localizedDescription)"
            }
            let result = (list, error)
            await MainActor.run { done(result.0, result.1) }
        }
    }

    /// Styles every app with a theme folder kept by another provider. Runs in
    /// the background; `done` gets nil or what went wrong.
    /// `wallpaper`: one of its images to show in place of the one it starts on.
    static func applyExternal(folder: String, name: String, label: String, wallpaper: String? = nil, done: @escaping @MainActor (String?) -> Void) {
        guard let bin = themeSet else { done(nil); return }
        Executor.run(.exec(path: bin, args: ["--external", folder, name, label] + (wallpaper.map { ["--background", $0] } ?? [])), title: "Theme \(label)") { error in
            done(error.map { message in
                message.contains("not a theme name: '--external'")
                    ? "The theme manager is too old to show Omarchy themes on every app; run its ./install.sh again"
                    : message
            })
        }
    }

    /// The theme Ondara starts with, and goes back to when the theme in use is uninstalled.
    static let defaultTheme = "neon"

    /// Shows one of Ondara's own desktop themes (`theme-set <name>`).
    static func applyNative(_ name: String, done: @escaping @MainActor (String?) -> Void = { _ in }) {
        guard let bin = themeSet else { done(nil); return }
        Executor.run(.exec(path: bin, args: [name]), title: "Theme \(name)") { done($0) }
    }

    /// Back to the last of Ondara's own desktop themes. Does nothing when one
    /// is already showing.
    static func restoreNative(done: @escaping @MainActor (String?) -> Void = { _ in }) {
        guard let bin = themeSet else { done(nil); return }
        Executor.run(.exec(path: bin, args: ["--native"]), title: "Ondara theme") { done($0) }
    }
}
