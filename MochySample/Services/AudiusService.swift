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
        return mapTracks(decoded.data)
    }

    /// Map dữ liệu thô của Audius về model Track dùng chung.
    /// Bỏ qua bài bị khóa stream (is_streamable = false) để tránh bấm vào mà không phát được.
    private func mapTracks(_ items: [AudiusTrackDTO]) -> [Track] {
        items.filter { $0.isStreamable != false }.map { item in
            Track(
                id: item.id,
                sourceID: id,
                title: item.title,
                artist: item.user.name,
                album: nil,
                duration: TimeInterval(item.duration),
                artworkURL: item.artwork?.large.flatMap(URL.init(string:)),
                artworkLargeURL: item.artwork?.x1000.flatMap(URL.init(string:)),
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

    /// Bài đang thịnh hành trên Audius — dùng cho Trang chủ (thẻ hero + các hàng ngang).
    /// Truyền `genre` (ví dụ "Electronic", "Hip-Hop/Rap") để lấy thịnh hành theo thể loại.
    func trending(genre: String? = nil, limit: Int = 20) async throws -> [Track] {
        var components = URLComponents(string: "\(baseURL)/tracks/trending")
        var items = [
            URLQueryItem(name: "app_name", value: appName),
            URLQueryItem(name: "limit", value: String(limit)),
        ]
        if let genre { items.append(URLQueryItem(name: "genre", value: genre)) }
        components?.queryItems = items
        guard let url = components?.url else { throw MusicServiceError.badResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MusicServiceError.badResponse
        }
        let decoded = try JSONDecoder().decode(AudiusSearchResponse.self, from: data)
        return mapTracks(decoded.data)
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
        let x1000: String?

        enum CodingKeys: String, CodingKey {
            case large = "480x480"
            case x1000 = "1000x1000"
        }
    }
}
