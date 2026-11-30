import Foundation

/// Nguồn nhạc: YouTube — qua API chính thức (YouTube Data API v3) + trình phát nhúng chính thức.
/// - Đúng bài thịnh hành, phát FULL bài dưới dạng video trong app.
/// - Đánh đổi (giới hạn của YouTube): phải bật màn hình xem video, khóa màn hình là dừng.
/// - Cần API key miễn phí của chính người dùng (tạo ở Google Cloud Console),
///   dán vào tab Cài đặt (lưu ở UserDefaults, khóa "youtubeAPIKey").
/// - Bài YouTube KHÔNG phát qua AVPlayer nên streamURL luôn nil;
///   giao diện sẽ mở màn hình video riêng (YouTubePlayerView) cho các bài này.
struct YouTubeService: MusicService {
    let id = "youtube"
    let displayName = "YouTube"

    static let apiKeyKey = "youtubeAPIKey"

    private var apiKey: String {
        UserDefaults.standard.string(forKey: Self.apiKeyKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func search(query: String) async throws -> [Track] {
        let key = apiKey
        guard !key.isEmpty else {
            throw MusicServiceError.needsSetup(message: "Chưa có API key của YouTube. Vào tab Cài đặt, dán API key miễn phí của bạn vào mục YouTube rồi tìm lại nhé.")
        }

        var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/search")
        components?.queryItems = [
            URLQueryItem(name: "part", value: "snippet"),
            URLQueryItem(name: "type", value: "video"),
            URLQueryItem(name: "videoCategoryId", value: "10"), // 10 = Music
            URLQueryItem(name: "maxResults", value: "25"),
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "key", value: key),
        ]
        guard let url = components?.url else { throw MusicServiceError.badResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MusicServiceError.badResponse
        }

        let decoded = try JSONDecoder().decode(YouTubeSearchResponse.self, from: data)
        let items = decoded.items.filter { $0.id.videoId != nil }
        let durations = await fetchDurations(videoIDs: items.compactMap { $0.id.videoId }, key: key)

        return items.map { item in
            let videoID = item.id.videoId ?? ""
            return Track(
                id: videoID,
                sourceID: id,
                title: item.snippet.title.htmlDecoded,
                artist: item.snippet.channelTitle,
                album: nil,
                duration: durations[videoID] ?? 0,
                artworkURL: (item.snippet.thumbnails.high?.url ?? item.snippet.thumbnails.medium?.url)
                    .flatMap(URL.init(string:)),
                streamURL: nil // YouTube phát bằng trình nhúng riêng, không qua AVPlayer
            )
        }
    }

    func streamURL(for track: Track) async throws -> URL? {
        // Cố ý trả nil: bài YouTube được mở bằng YouTubePlayerView ở tầng giao diện.
        nil
    }

    /// Lấy thời lượng thật của các video (1 lần gọi cho cả danh sách).
    private func fetchDurations(videoIDs: [String], key: String) async -> [String: TimeInterval] {
        guard !videoIDs.isEmpty else { return [:] }
        var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/videos")
        components?.queryItems = [
            URLQueryItem(name: "part", value: "contentDetails"),
            URLQueryItem(name: "id", value: videoIDs.joined(separator: ",")),
            URLQueryItem(name: "key", value: key),
        ]
        guard let url = components?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(YouTubeVideosResponse.self, from: data)
        else { return [:] }

        var result: [String: TimeInterval] = [:]
        for item in decoded.items {
            result[item.id] = Self.parseISO8601Duration(item.contentDetails.duration)
        }
        return result
    }

    /// "PT3M24S" -> 204 giây
    static func parseISO8601Duration(_ string: String) -> TimeInterval {
        var total: TimeInterval = 0
        var number = ""
        for char in string.dropFirst(2) { // bỏ "PT"
            if char.isNumber {
                number.append(char)
            } else {
                let value = TimeInterval(number) ?? 0
                switch char {
                case "H": total += value * 3600
                case "M": total += value * 60
                case "S": total += value
                default: break
                }
                number = ""
            }
        }
        return total
    }
}

// MARK: - Cấu trúc JSON của YouTube Data API

private struct YouTubeSearchResponse: Decodable {
    let items: [Item]

    struct Item: Decodable {
        let id: ID
        let snippet: Snippet

        struct ID: Decodable {
            let videoId: String?
        }

        struct Snippet: Decodable {
            let title: String
            let channelTitle: String
            let thumbnails: Thumbnails

            struct Thumbnails: Decodable {
                let medium: Thumb?
                let high: Thumb?

                struct Thumb: Decodable {
                    let url: String
                }
            }
        }
    }
}

private struct YouTubeVideosResponse: Decodable {
    let items: [Item]

    struct Item: Decodable {
        let id: String
        let contentDetails: Details

        struct Details: Decodable {
            let duration: String
        }
    }
}

private extension String {
    /// YouTube API trả tiêu đề dạng HTML-escaped (&quot;, &amp;, &#39;...) — giải mã lại cho dễ đọc.
    var htmlDecoded: String {
        self
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}
