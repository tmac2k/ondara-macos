import Foundation
import OndaraMenuCore

/// The Omarchy integration's one entry point: discovery, installs, updates,
/// removal, and the cached appearances the launcher applies. Network and Git
/// work is async or blocking and must be called off the main thread; reading
/// an installed theme's appearance only reads its metadata file.
public struct OmarchyThemeService: Sendable {
    public let library: OmarchyLibrary
    public var endpoints: OmarchyEndpoints
    var http = OmarchyHTTP(maxBytes: 25 * 1024 * 1024)

    public init(library: OmarchyLibrary = OmarchyLibrary(), endpoints: OmarchyEndpoints = OmarchyEndpoints()) {
        self.library = library
        self.endpoints = endpoints
    }

    // MARK: Applying

    /// The last validated appearance of an installed theme. No parsing of
    /// theme files, no network.
    public func appearance(id: String) -> Result<ThemeAppearance, ExternalThemeError> {
        guard let record = library.record(id: id) else {
            return .failure(ExternalThemeError("it is not installed, or its metadata is unreadable"))
        }
        let problems = record.appearance.validate()
        guard problems.isEmpty else { return .failure(ExternalThemeError("its cached colors are unusable: \(problems.joined(separator: "; "))")) }
        return .success(record.appearance)
    }

    // MARK: Discovery

    public func loadCache() -> OmarchyCatalogCache { OmarchyCatalogCache.load(library.catalogCacheFile) }

    /// The official repository's themes at its current default branch.
    public func discoverOfficialThemes() async throws(OmarchyInstallError) -> OmarchyOfficialListing {
        let repo = "\(endpoints.githubAPI)/repos/\(endpoints.officialOwner)/\(endpoints.officialRepo)"
        let json = "application/vnd.github+json"
        let branch = try OmarchyCatalogFormat.defaultBranch(try await http.require(repo, accept: json))
        let sha = try OmarchyCatalogFormat.commit(try await http.require("\(repo)/commits/\(branch)", accept: json))
        let names = try OmarchyCatalogFormat.themeFolders(try await http.require("\(repo)/contents/\(endpoints.officialThemesPath)?ref=\(sha)", accept: json))
        let listing = OmarchyOfficialListing(branch: branch, revision: sha, themes: names, fetchedAt: Date())
        var cache = loadCache()
        cache.official = listing
        try? cache.save(library.catalogCacheFile)
        return listing
    }

    /// The third-party community catalog. Optional infrastructure: when it is
    /// down or changes shape, the last good listing stays cached.
    public func discoverCommunityThemes() async throws(OmarchyInstallError) -> OmarchyCommunityListing {
        let themes = OmarchyCatalogFormat.withBundled(try OmarchyCatalogFormat.community(try await http.require(endpoints.communityCatalog, accept: "application/json")))
        let listing = OmarchyCommunityListing(themes: themes, fetchedAt: Date())
        var cache = loadCache()
        cache.community = listing
        try? cache.save(library.catalogCacheFile)
        return listing
    }

    // MARK: Installing

    /// Downloads one official theme's files (no clone of the whole repository)
    /// at a pinned commit, then installs it through staging.
    @discardableResult
    /// `pinned` is an Omarchy release (a tag such as `v4.0.6`) to take the
    /// theme from: for official themes that later releases no longer ship. A
    /// pinned theme stays at that release. `fallback` is such a release to try
    /// when the current one has no theme of that name.
    public func installOfficial(_ name: String, revision: String? = nil, pinned: String? = nil,
                                fallback: String? = nil) async throws(OmarchyInstallError) -> OmarchyThemeRecord {
        guard OmarchyNames.isValid(name) else { throw OmarchyInstallError("'\(name)' is not an official theme name") }
        if pinned == nil, let fallback {
            do { return try await installOfficial(name, revision: revision) } catch {
                guard error.message.contains("has no theme") else { throw error }
                return try await installOfficial(name, pinned: fallback)
            }
        }
        if let pinned, !OmarchyNames.isReleaseTag(pinned) { throw OmarchyInstallError("'\(pinned)' is not an Omarchy release") }
        // The revision goes into URL paths, and can come from the cache file.
        if let revision, !Self.isCommit(revision) { throw OmarchyInstallError("'\(revision.prefix(60))' is not a commit") }
        let sha: String
        if let pinned { sha = try releaseRevision(pinned) } else if let revision { sha = revision } else { sha = try await headRevision(of: endpoints.officialRepo) }
        let download = library.stagingDirectory + "/download-" + UUID().uuidString
        defer { try? FileManager.default.removeItem(atPath: download) }
        try? FileManager.default.createDirectory(atPath: download, withIntermediateDirectories: true)
        let base = "\(endpoints.raw)/\(endpoints.officialOwner)/\(endpoints.officialRepo)/\(sha)/\(endpoints.officialThemesPath)/\(name)/"
        guard let colors = try await fileHTTP(maxBytes: OmarchyPalette.maxBytes).get(base + "colors.toml") else {
            throw OmarchyInstallError("Omarchy \(pinned ?? "today") has no theme '\(name)' with a colors.toml")
        }
        try write(colors, download + "/colors.toml")
        for file in ["shell.toml", "light.mode", "preview.png", "btop.theme", "vscode.json"] {
            let limit = SafeThemeCopy.limits[file] ?? SafeThemeCopy.maxImageBytes
            if let data = try? await fileHTTP(maxBytes: limit).get(base + file) { try write(data, download + "/" + file) }
        }
        // Its wallpapers, at pinned commits: the theme's own backgrounds/ (where
        // Omarchy kept them until November 2026, and where a pinned release
        // still has them), then the stills repository they moved to, which
        // never replaces a file the theme ships. A failure is recorded, not
        // swallowed: the theme installs, is marked incomplete, and the next
        // update (or applying it) fetches it again.
        var complete = true, notes: [String] = []
        let api = "\(endpoints.githubAPI)/repos/\(endpoints.officialOwner)"
        var budget = WallpaperBudget()
        do {
            var missed = try await fetchBackgrounds(
                listing: "\(api)/\(endpoints.officialRepo)/contents/\(endpoints.officialThemesPath)/\(name)/backgrounds?ref=\(sha)",
                from: base + "backgrounds/", into: download + "/backgrounds", budget: &budget)
            let stillsSHA = try await headRevision(of: endpoints.officialBackgroundsRepo, deadline: budget.deadline)
            missed += try await fetchBackgrounds(
                listing: "\(api)/\(endpoints.officialBackgroundsRepo)/contents/\(name)?ref=\(stillsSHA)",
                from: "\(endpoints.raw)/\(endpoints.officialOwner)/\(endpoints.officialBackgroundsRepo)/\(stillsSHA)/\(name)/",
                into: download + "/backgrounds", budget: &budget)
            if missed > 0 { complete = false; notes.append("\(missed) wallpaper\(missed == 1 ? "" : "s") could not be downloaded; Update tries again") }
        } catch {
            complete = false
            notes.append("wallpapers not fetched (\(error.message)); Update tries again")
        }
        return try library.install(from: download, source: OmarchySource(kind: .official, location: name, ref: pinned),
                                   name: OmarchyNames.display(name), revision: sha, author: pinned.map { "Omarchy \($0)" } ?? "Omarchy",
                                   complete: complete, notes: notes)
    }

    static func isCommit(_ text: String) -> Bool { text.count == 40 && text.allSatisfy { $0.isASCII && $0.isHexDigit } }

    /// The commit a release tag of the official repository points at, so the
    /// tag is known to be Omarchy's own. Without Git the tag itself is used.
    private func releaseRevision(_ tag: String) throws(OmarchyInstallError) -> String {
        let location = OmarchyGitLocation(repository: "\(endpoints.github)/\(endpoints.officialOwner)/\(endpoints.officialRepo)", ref: nil, subpath: nil)
        let found: String?
        do { found = try OmarchyGit.tagRevision(location, tag: tag) } catch { return tag }
        guard let found else { throw OmarchyInstallError("Omarchy has no release '\(tag)'") }
        return found
    }

    /// The commit an official repository's default branch is at. Asked of Git,
    /// which GitHub does not count against the API's 60 requests an hour; of
    /// the API only where Git is missing or fails.
    private func headRevision(of repo: String, deadline: TimeInterval? = nil) async throws(OmarchyInstallError) -> String {
        func remaining(_ maximum: TimeInterval) throws(OmarchyInstallError) -> TimeInterval {
            guard let deadline else { return maximum }
            let time = deadline - ProcessInfo.processInfo.systemUptime
            guard time > 0 else { throw OmarchyInstallError("wallpaper download limit reached") }
            return min(maximum, time)
        }
        let location = OmarchyGitLocation(repository: "\(endpoints.github)/\(endpoints.officialOwner)/\(repo)", ref: nil, subpath: nil)
        let gitTimeout = try remaining(OmarchyGit.timeout)
        if let sha = try? OmarchyGit.remoteRevision(location, timeout: gitTimeout), Self.isCommit(sha) { return sha }
        let head = "\(endpoints.githubAPI)/repos/\(endpoints.officialOwner)/\(repo)/commits/HEAD"
        var transfer = http
        transfer.maxSeconds = try remaining(http.maxSeconds)
        return try OmarchyCatalogFormat.commit(try await transfer.require(head, accept: "application/vnd.github+json"))
    }

    /// Downloads the still images a GitHub folder listing names into `folder`,
    /// skipping names already there. A folder that does not exist has none.
    /// Returns how many could not be downloaded.
    private struct WallpaperBudget {
        var bytes = SafeThemeCopy.maxBackgroundBytes
        var attempts = 2 * SafeThemeCopy.maxBackgrounds
        let deadline = ProcessInfo.processInfo.systemUptime + 300

        func httpLimits(_ http: OmarchyHTTP, maxBytes: Int) throws(OmarchyInstallError) -> OmarchyHTTP {
            let timeLeft = deadline - ProcessInfo.processInfo.systemUptime
            guard timeLeft > 0, maxBytes > 0, attempts > 0 else { throw OmarchyInstallError("wallpaper download limit reached") }
            return OmarchyHTTP(maxBytes: min(http.maxBytes, maxBytes), maxSeconds: min(http.maxSeconds, timeLeft))
        }
    }

    private func fetchBackgrounds(listing: String, from base: String, into folder: String,
                                  budget: inout WallpaperBudget) async throws(OmarchyInstallError) -> Int {
        let listingHTTP = try budget.httpLimits(http, maxBytes: 4 * 1024 * 1024)
        guard let data = try await listingHTTP.get(listing, accept: "application/vnd.github+json") else { return 0 }
        let fm = FileManager.default
        var have = Set((try? fm.contentsOfDirectory(atPath: folder)) ?? [])
        var missed = 0
        for file in OmarchyCatalogFormat.backgroundFiles(data) where !have.contains(file) && have.count < SafeThemeCopy.maxBackgrounds {
            let downloadHTTP = try budget.httpLimits(http, maxBytes: min(SafeThemeCopy.maxImageBytes, budget.bytes))
            budget.attempts -= 1
            let encoded = file.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file
            guard let image = try? await downloadHTTP.get(base + encoded, accountForBody: { budget.bytes -= $0 }) else {
                missed += 1
                continue
            }
            guard SafeThemeCopy.isImage(image) else { missed += 1; continue }
            try? fm.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try write(image, folder + "/" + file)
            have.insert(file)
        }
        return missed
    }

    /// Clones a public HTTPS repository (or a folder in one) and installs it.
    @discardableResult
    public func installFromGit(_ url: String, name: String? = nil, author: String? = nil, summary: String? = nil) throws(OmarchyInstallError) -> OmarchyThemeRecord {
        let location = try OmarchyGitLocation.parse(url)
        if location.repository.lowercased() == "https://github.com/\(endpoints.officialOwner)/\(endpoints.officialRepo)",
           let sub = location.subpath, sub.hasPrefix(endpoints.officialThemesPath + "/") {
            throw OmarchyInstallError("that is an official theme; install it from Official Themes (ondara-menu omarchy install \((sub as NSString).lastPathComponent))")
        }
        let clone = library.stagingDirectory + "/clone-" + UUID().uuidString
        defer { try? FileManager.default.removeItem(atPath: clone) }
        try? FileManager.default.createDirectory(atPath: library.stagingDirectory, withIntermediateDirectories: true)
        let sha = try OmarchyGit.clone(location, into: clone)
        let folder = clone + "/theme-files"
        let notes = try OmarchyGit.exportTheme(from: clone, subpath: location.subpath, into: folder)
        let source = OmarchySource(kind: .git, location: location.repository, ref: location.ref, subpath: location.subpath)
        return try library.install(from: folder, source: source, name: name ?? location.themeName, revision: sha,
                                   author: author, summary: summary, notes: notes)
    }

    /// Installs a community catalog entry: official ones from the official
    /// repository, the rest from their Git repository.
    @discardableResult
    public func installCommunity(_ theme: OmarchyCommunityTheme) async throws(OmarchyInstallError) -> OmarchyThemeRecord {
        if theme.builtin {
            return try await installOfficial(theme.slug, revision: loadCache().official?.revision, fallback: officialRelease(of: theme))
        }
        return try installFromGit(theme.repository, name: theme.name, author: theme.author, summary: theme.description)
    }

    /// The Omarchy release a catalog entry for an official theme points at
    /// (`.../omarchy/tree/v4.0.6/themes/<name>`), if it does. Only a release
    /// tag: the catalog is someone else's, and must not pick the commit.
    public func officialRelease(of theme: OmarchyCommunityTheme) -> String? {
        guard theme.builtin, let loc = try? OmarchyGitLocation.parse(theme.repository),
              loc.repository.lowercased() == "https://github.com/\(endpoints.officialOwner)/\(endpoints.officialRepo)",
              loc.subpath == "\(endpoints.officialThemesPath)/\(theme.slug)", let ref = loc.ref, OmarchyNames.isReleaseTag(ref) else { return nil }
        return ref
    }

    /// Copies a folder on this Mac. The copy is independent of the original.
    @discardableResult
    public func importLocalTheme(_ path: String) throws(OmarchyInstallError) -> OmarchyThemeRecord {
        let folder = (Paths.expand(path) as NSString).standardizingPath
        let name = OmarchyNames.display((folder as NSString).lastPathComponent.replacingOccurrences(of: "omarchy-", with: "")
            .replacingOccurrences(of: "-theme", with: ""))
        return try library.install(from: folder, source: OmarchySource(kind: .local, location: folder), name: name)
    }

    /// Checks whether a folder would install, without installing it.
    public func checkCompatibility(_ path: String) -> Result<(ThemeAppearance, [String]), OmarchyInstallError> {
        let stage = library.stagingDirectory + "/check-" + UUID().uuidString
        defer { try? FileManager.default.removeItem(atPath: stage) }
        do {
            try? FileManager.default.createDirectory(atPath: stage, withIntermediateDirectories: true)
            var warnings = try SafeThemeCopy.copy(from: (Paths.expand(path) as NSString).standardizingPath, to: stage)
            do {
                let (appearance, more) = try OmarchyAdapter.normalize(directory: stage, name: (path as NSString).lastPathComponent)
                warnings += more
                return .success((appearance, warnings))
            } catch { return .failure(OmarchyInstallError(error.message)) }
        } catch { return .failure(error) }
    }

    // MARK: Updating

    public enum UpdateResult: Sendable, Equatable {
        case upToDate
        case updated(OmarchyThemeRecord)
        /// Local imports are copies; there is nothing to fetch.
        case notApplicable
    }

    /// Fetches the source again and replaces the theme only if the new version
    /// validates. On failure the installed version stays in use and the error
    /// is recorded on it.
    public func updateTheme(id: String) async throws(OmarchyInstallError) -> UpdateResult {
        guard let record = library.record(id: id) else { throw OmarchyInstallError("no installed Omarchy theme '\(id)'") }
        do {
            switch record.source.kind {
            case .local:
                return .notApplicable
            case .official where record.source.ref != nil:
                // Pinned to an Omarchy release: only fetched again to complete it.
                guard (record.files ?? 1) < OmarchyLibrary.filesVersion else { return .upToDate }
                return .updated(try await installOfficial(record.source.location, pinned: record.source.ref))
            case .official:
                let revision = try await headRevision(of: endpoints.officialRepo)
                guard revision != record.sourceRevision || (record.files ?? 1) < OmarchyLibrary.filesVersion else { return .upToDate }
                let updated = try await installOfficial(record.source.location, revision: revision)
                let same = updated.appearance == record.appearance && updated.warnings == record.warnings && (record.files ?? 1) == OmarchyLibrary.filesVersion
                return same ? .upToDate : .updated(updated)
            case .git:
                let location = OmarchyGitLocation(repository: record.source.location, ref: record.source.ref, subpath: record.source.subpath)
                let remote = try OmarchyGit.remoteRevision(location)
                guard remote != record.sourceRevision || (record.files ?? 1) < OmarchyLibrary.filesVersion else { return .upToDate }
                let url = location.repository + (location.ref.map { r in "/tree/\(r)" + (location.subpath.map { "/\($0)" } ?? "") } ?? "")
                return .updated(try installFromGit(url, name: record.name, author: record.author, summary: record.summary))
            }
        } catch {
            library.noteFailure(id: id, "update failed: \(error.message)")
            throw error
        }
    }

    public func removeTheme(id: String) throws(OmarchyInstallError) { try library.remove(id: id) }

    /// Removes each theme, carrying on past failures. Returns "id: reason" for each that failed.
    public func removeThemes(ids: [String]) -> [String] {
        ids.compactMap { id -> String? in
            do { try library.remove(id: id); return nil } catch { return "\(id): \(error)" }
        }
    }

    private func write(_ data: Data, _ path: String) throws(OmarchyInstallError) {
        do { try data.write(to: URL(fileURLWithPath: path)) } catch { throw OmarchyInstallError("could not write \(path): \(error.localizedDescription)") }
    }

    private func fileHTTP(maxBytes: Int) -> OmarchyHTTP {
        OmarchyHTTP(maxBytes: min(http.maxBytes, maxBytes), maxSeconds: min(http.maxSeconds, 30))
    }
}
