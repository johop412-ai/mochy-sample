import Foundation

/// Nguồn nhạc: Jamendo — nền tảng nhạc indie quốc tế (bản quyền mở).
/// - Phát FULL bài và phát được khi tắt/khóa màn hình (vì phát bằng AVPlayer như Audius).
/// - API cần Client ID miễn phí của chính người dùng: đăng ký tại
///   https://devportal.jamendo.com, tạo 1 app là có Client ID,
///   dán vào tab Cài đặt trong app (lưu ở UserDefaults, khóa "jamendoClientID").
/// - Tài liệu: https://developer.jamendo.com/v3.0/tracks
struct JamendoService: MusicService {
    let id = "jamendo"
    let displayName = "Jamendo"

    static let clientIDKey = "jamendoClientID"

    private var clientID: String {
        UserDefaults.standard.string(forKey: Self.clientIDKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func search(query: String) async throws -> [Track] {
        let cid = clientID
        guard !cid.isEmpty else {
            throw MusicServiceError.needsSetup(message: "Chưa có Client ID của Jamendo. Vào tab Cài đặt, dán Client ID miễn phí của bạn vào mục Jamendo rồi tìm lại nhé.")
        }

        var components = URLComponents(string: "https://api.jamendo.com/v3.0/tracks/")
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: cid),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "search", value: query),
        ]
        guard let url = components?.url else { throw MusicServiceError.badResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MusicServiceError.badResponse
        }

        let decoded = try JSONDecoder().decode(JamendoResponse.self, from: data)
        return decoded.results.map { item in
            Track(
                id: String(item.id),
                sourceID: id,
                title: item.name,
                artist: item.artistName,
                album: item.albumName,
                duration: TimeInterval(item.duration),
                artworkURL: (item.albumImage ?? item.image).flatMap(URL.init(string:)),
                // Link "audio" của Jamendo là bản full bài, phát trực tiếp bằng AVPlayer.
                streamURL: URL(string: item.audio)
            )
        }
    }

    func streamURL(for track: Track) async throws -> URL? {
        track.streamURL
    }
}

// MARK: - Cấu trúc JSON của Jamendo API

private struct JamendoResponse: Decodable {
    let results: [JamendoTrackDTO]
}

private struct JamendoTrackDTO: Decodable {
    let id: Int
    let name: String
    let artistName: String
    let albumName: String?
    let duration: Int
    let image: String?
    let albumImage: String?
    let audio: String

    enum CodingKeys: String, CodingKey {
        case id, name, duration, image, audio
        case artistName = "artist_name"
        case albumName = "album_name"
        case albumImage = "album_image"
    }
}
