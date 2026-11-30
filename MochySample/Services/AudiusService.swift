import Foundation

/// Nguồn nhạc: Audius — nền tảng nhạc miễn phí, API công khai.
/// - Không cần API key, không cần đăng nhập (chỉ cần khai báo `app_name`).
/// - Phát FULL bài qua endpoint stream chính thức của Audius.
/// - Tài liệu: https://docs.audius.org/developers/api/get/search-tracks
///
/// Lưu ý kho nhạc: mạnh về indie/EDM/quốc tế, ít nhạc Việt thịnh hành.
struct AudiusService: MusicService {
    let id = "audius"
    let displayName = "Audius"

    /// Tên app khai báo với Audius API (bắt buộc theo tài liệu của Audius).
    private let appName = "NuSample"
    private let baseURL = "https://api.audius.co/v1"

    func search(query: String) async throws -> [Track] {
        var components = URLComponents(string: "\(baseURL)/tracks/search")
        components?.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "app_name", value: appName),
            URLQueryItem(name: "limit", value: "25"),
        ]
        guard let url = components?.url else { throw MusicServiceError.badResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MusicServiceError.badResponse
        }

        let decoded = try JSONDecoder().decode(AudiusSearchResponse.self, from: data)
        // Bỏ qua bài bị khóa stream (is_streamable = false) để tránh bấm vào mà không phát được
        return decoded.data.filter { $0.isStreamable != false }.map { item in
            Track(
                id: item.id,
                sourceID: id,
                title: item.title,
                artist: item.user.name,
                album: nil,
                duration: TimeInterval(item.duration),
                artworkURL: item.artwork?.large.flatMap(URL.init(string:)),
                // Ưu tiên link stream TRỰC TIẾP tới máy chứa nhạc mà API trả kèm
                // (đã ký sẵn, phát full bài). Endpoint /stream qua cổng chung
                // api.audius.co từng khiến AVPlayer chỉ phát ~30 giây đầu,
                // nên chỉ dùng nó làm phương án dự phòng.
                streamURL: item.stream?.url.flatMap(URL.init(string:))
                    ?? streamEndpoint(trackID: item.id)
            )
        }
    }

    func streamURL(for track: Track) async throws -> URL? {
        track.streamURL ?? streamEndpoint(trackID: track.id)
    }

    private func streamEndpoint(trackID: String) -> URL? {
        var components = URLComponents(string: "\(baseURL)/tracks/\(trackID)/stream")
        components?.queryItems = [URLQueryItem(name: "app_name", value: appName)]
        return components?.url
    }
}

// MARK: - Cấu trúc JSON của Audius API

private struct AudiusSearchResponse: Decodable {
    let data: [AudiusTrackDTO]
}

private struct AudiusTrackDTO: Decodable {
    let id: String
    let title: String
    let duration: Int
    let user: UserDTO
    let artwork: ArtworkDTO?
    let isStreamable: Bool?
    let stream: StreamDTO?

    enum CodingKeys: String, CodingKey {
        case id, title, duration, user, artwork, stream
        case isStreamable = "is_streamable"
    }

    struct StreamDTO: Decodable {
        let url: String?
    }

    struct UserDTO: Decodable {
        let name: String
    }

    struct ArtworkDTO: Decodable {
        let large: String?

        enum CodingKeys: String, CodingKey {
            case large = "480x480"
        }
    }
}
