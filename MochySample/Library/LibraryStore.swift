import Foundation

/// Một playlist do người dùng tự tạo (lưu ngay trên máy).
struct Playlist: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var tracks: [Track] = []
}

/// Thư viện cá nhân của app: Yêu thích, Lịch sử nghe, Playlist, Bài đã tải.
/// Tất cả lưu bằng UserDefaults (JSON) + file nhạc trong Documents — không cần tài khoản,
/// không máy chủ. PlayerViewModel tự ghi lịch sử vào cùng kho UserDefaults này.
@MainActor
final class LibraryStore: ObservableObject {
    @Published var favorites: [Track] = []
    @Published var history: [Track] = []
    @Published var playlists: [Playlist] = []
    @Published var downloads: [Track] = []
    @Published var downloadingIDs: Set<String> = []

    private let defaults = UserDefaults.standard
    private enum Key {
        static let favorites = "library.favorites"
        static let history = "library.history"
        static let playlists = "library.playlists"
        static let downloads = "library.downloads"
    }

    init() {
        favorites = Self.decode([Track].self, defaults, Key.favorites) ?? []
        history = Self.decode([Track].self, defaults, Key.history) ?? []
        playlists = Self.decode([Playlist].self, defaults, Key.playlists) ?? []
        downloads = Self.decode([Track].self, defaults, Key.downloads) ?? []
    }

    static func trackKey(_ track: Track) -> String { "\(track.sourceID):\(track.id)" }

    // MARK: - Yêu thích

    func isFavorite(_ track: Track) -> Bool {
        favorites.contains { Self.trackKey($0) == Self.trackKey(track) }
    }

    func toggleFavorite(_ track: Track) {
        if isFavorite(track) {
            favorites.removeAll { Self.trackKey($0) == Self.trackKey(track) }
        } else {
            favorites.insert(track, at: 0)
        }
        Self.encode(favorites, defaults, Key.favorites)
    }

    // MARK: - Lịch sử nghe (PlayerViewModel ghi, màn Thư viện đọc lại)

    func reloadHistory() {
        history = Self.decode([Track].self, defaults, Key.history) ?? []
    }

    func removeFromHistory(_ track: Track) {
        history.removeAll { Self.trackKey($0) == Self.trackKey(track) }
        Self.encode(history, defaults, Key.history)
    }

    func clearHistory() {
        history = []
        Self.encode(history, defaults, Key.history)
    }

    // MARK: - Playlist

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed))
        Self.encode(playlists, defaults, Key.playlists)
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        Self.encode(playlists, defaults, Key.playlists)
    }

    func playlist(id: UUID) -> Playlist? { playlists.first { $0.id == id } }

    func add(_ track: Track, toPlaylist id: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        if !playlists[index].tracks.contains(where: { Self.trackKey($0) == Self.trackKey(track) }) {
            playlists[index].tracks.append(track)
            Self.encode(playlists, defaults, Key.playlists)
        }
    }

    func remove(_ track: Track, fromPlaylist id: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].tracks.removeAll { Self.trackKey($0) == Self.trackKey(track) }
        Self.encode(playlists, defaults, Key.playlists)
    }

    // MARK: - Tải xuống (lưu file nhạc thật trong máy để nghe offline)

    private var downloadsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("NuDownloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func localFileURL(for track: Track) -> URL {
        let safeID = track.id.replacingOccurrences(of: "/", with: "_")
        return downloadsDirectory.appendingPathComponent("\(track.sourceID)-\(safeID).mp3")
    }

    func isDownloaded(_ track: Track) -> Bool {
        downloads.contains { Self.trackKey($0) == Self.trackKey(track) }
            && FileManager.default.fileExists(atPath: localFileURL(for: track).path)
    }

    func isDownloading(_ track: Track) -> Bool {
        downloadingIDs.contains(Self.trackKey(track))
    }

    /// Bản sao của bài hát nhưng trỏ vào file đã tải trong máy (để phát offline).
    func downloadedPlayable(_ track: Track) -> Track {
        var copy = track
        copy.streamURL = localFileURL(for: track)
        return copy
    }

    func download(_ track: Track) async {
        guard let remoteURL = track.streamURL, !isDownloaded(track), !isDownloading(track) else { return }
        let key = Self.trackKey(track)
        downloadingIDs.insert(key)
        defer { downloadingIDs.remove(key) }
        do {
            let (tempURL, _) = try await URLSession.shared.download(from: remoteURL)
            let dest = localFileURL(for: track)
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tempURL, to: dest)
            downloads.insert(track, at: 0)
            Self.encode(downloads, defaults, Key.downloads)
        } catch {
            // Tải lỗi thì thôi, người dùng bấm tải lại được
        }
    }

    func deleteDownload(_ track: Track) {
        try? FileManager.default.removeItem(at: localFileURL(for: track))
        downloads.removeAll { Self.trackKey($0) == Self.trackKey(track) }
        Self.encode(downloads, defaults, Key.downloads)
    }

    // MARK: - JSON helpers

    private static func decode<T: Decodable>(_ type: T.Type, _ defaults: UserDefaults, _ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func encode<T: Encodable>(_ value: T, _ defaults: UserDefaults, _ key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
