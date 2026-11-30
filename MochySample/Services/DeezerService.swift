import Foundation

/// Nguồn nhạc mẫu: Deezer API công khai.
/// - Không cần API key, không cần đăng nhập.
/// - Giới hạn: link `preview` chỉ dài 30 giây. Đây là bản nghe thử chính thức
///   mà Deezer cho phép dùng công khai — đủ để học kiến trúc và chạy thử.
/// - Muốn phát full bài phải có tài khoản Deezer và đi qua luồng đăng nhập
///   chính thức của Deezer; đừng dùng các API nội bộ của web (dễ bị khóa).
struct DeezerService: MusicService {
    let id = "deezer"
    let displayName = "Deezer"

    func search(query: String) async throws -> [Track] {
        var components = URLComponents(string: "https://api.deezer.com/search")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "25"),
        ]
        guard let url = components?.url else { throw MusicServiceError.badResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MusicServiceError.badResponse
        }

        let decoded = try JSONDecoder().decode(DeezerSearchResponse.self, from: data)
        return decoded.data.map { item in
            Track(
                id: String(item.id),
                sourceID: id,
                title: item.title,
                artist: item.artist.name,
                album: item.album.title,
                duration: TimeInterval(item.duration),
                artworkURL: URL(string: item.album.coverMedium ?? item.album.cover ?? ""),
                streamURL: URL(string: item.preview)
            )
        }
    }

    func streamURL(for track: Track) async throws -> URL? {
        // Deezer trả sẵn link preview ngay trong kết quả tìm kiếm.
        track.streamURL
    }
}

// MARK: - Cấu trúc JSON của Deezer API

private struct DeezerSearchResponse: Decodable {
    let data: [DeezerTrackDTO]
}

private struct DeezerTrackDTO: Decodable {
    let id: Int
    let title: String
    let duration: Int
    let preview: String
    let artist: ArtistDTO
    let album: AlbumDTO

    struct ArtistDTO: Decodable {
        let name: String
    }

    struct AlbumDTO: Decodable {
        let title: String
        let cover: String?
        let coverMedium: String?

        enum CodingKeys: String, CodingKey {
            case title
            case cover
            case coverMedium = "cover_medium"
        }
    }
}
