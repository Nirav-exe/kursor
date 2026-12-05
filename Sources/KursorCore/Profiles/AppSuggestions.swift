import Foundation

/// Apps worth suggesting for auto-switch, picked from a profile's icon and name.
/// The app shows only the ones installed on the Mac.
public enum AppSuggestions {
    public enum Category: CaseIterable, Sendable {
        case coding, gaming, music, design, video, reading, work
    }

    public static let apps: [Category: [String]] = [
        .coding: ["com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92",
                  "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable",
                  "com.jetbrains.intellij", "com.sublimetext.4", "com.github.GitHubClient",
                  "com.anthropic.claudefordesktop"],
        .gaming: ["com.valvesoftware.steam", "com.epicgames.EpicGamesLauncher", "com.hnc.Discord",
                  "com.codeweavers.CrossOver", "org.openemu.OpenEmu", "com.mojang.minecraftlauncher"],
        .music: ["com.apple.Music", "com.spotify.client", "com.apple.GarageBand10", "com.apple.logic10",
                 "com.image-line.flstudio", "com.apple.podcasts"],
        .design: ["com.figma.Desktop", "com.bohemiancoding.sketch3", "com.pixelmatorteam.pixelmator.x",
                  "com.adobe.Photoshop", "com.apple.Preview"],
        .video: ["com.apple.TV", "org.videolan.vlc", "com.apple.FinalCut", "com.apple.QuickTimePlayerX",
                 "com.apple.iMovieApp"],
        .reading: ["com.apple.iBooksX", "md.obsidian", "notion.id", "com.apple.Notes"],
        .work: ["com.apple.mail", "com.tinyspeck.slackmacgap", "us.zoom.xos", "com.microsoft.teams2",
                "com.apple.iCal", "com.microsoft.Word"],
    ]

    /// Which kinds of app fit a profile, from its icon first, then words in its name.
    public static func categories(name: String, symbol: String) -> [Category] {
        let bySymbol: [String: Category] = [
            "chevron.left.forwardslash.chevron.right": .coding, "keyboard": .coding,
            "gamecontroller": .gaming, "flame": .gaming,
            "music.note": .music, "headphones": .music,
            "paintbrush": .design, "film": .video, "book": .reading, "briefcase": .work,
        ]
        let byWord: [(String, Category)] = [
            ("cod", .coding), ("dev", .coding), ("program", .coding),
            ("gam", .gaming), ("play", .gaming),
            ("music", .music), ("song", .music), ("listen", .music),
            ("design", .design), ("art", .design), ("draw", .design),
            ("movie", .video), ("video", .video), ("film", .video), ("watch", .video),
            ("read", .reading), ("study", .reading), ("note", .reading),
            ("work", .work), ("office", .work), ("meet", .work),
        ]
        var result: [Category] = []
        if let c = bySymbol[symbol] { result.append(c) }
        let lower = name.lowercased()
        for (word, c) in byWord where lower.contains(word) && !result.contains(c) { result.append(c) }
        return result
    }

    /// Suggested bundle IDs for a profile, best fit first, minus ones already added.
    /// With no match, every category is suggested.
    public static func recommended(name: String, symbol: String, excluding taken: [String]) -> [String] {
        let fit = categories(name: name, symbol: symbol)
        let order = fit.isEmpty ? Category.allCases : fit
        let takenSet = Set(taken.map { $0.lowercased() })
        var seen = Set<String>()
        return order.flatMap { apps[$0] ?? [] }.filter {
            !takenSet.contains($0.lowercased()) && seen.insert($0.lowercased()).inserted
        }
    }
}
