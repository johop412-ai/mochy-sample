import Foundation

/// Một dòng lời đã parse kèm mốc thời gian bắt đầu (giây).
struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

/// Lấy lời đồng bộ (synced lyrics) từ LRCLIB — miễn phí, không cần API key.
/// Trang chủ: https://lrclib.net — tài liệu: https://lrclib.net/docs
enum LyricsService {

    /// Tìm lời theo tên bài + nghệ sĩ. Trả về mảng rỗng nếu LRCLIB không có lời.
    static func syncedLyrics(trackTitle: String, artist: String) async -> [LyricLine] {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: trackTitle),
            URLQueryItem(name: "artist_name", value: artist),
        ]
        guard let url = components?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let dto = try? JSONDecoder().decode(LRCLIBResponse.self, from: data),
              let synced = dto.syncedLyrics, !synced.isEmpty
        else { return [] }

        return parseLRC(synced)
    }

    /// Parse định dạng LRC: mỗi dòng dạng "[mm:ss.xx] nội dung lời"
    static func parseLRC(_ raw: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        let pattern = #"\[(\d+):(\d+(?:\.\d+)?)\]\s?(.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        for rawLine in raw.split(separator: "\n") {
            let line = String(rawLine)
            let range = NSRange(line.startIndex..., in: line)
            guard let match = regex.firstMatch(in: line, range: range),
                  let minuteRange = Range(match.range(at: 1), in: line),
                  let secondRange = Range(match.range(at: 2), in: line),
                  let textRange = Range(match.range(at: 3), in: line),
                  let minutes = Double(line[minuteRange]),
                  let seconds = Double(line[secondRange])
            else { continue }

            let text = String(line[textRange]).trimmingCharacters(in: .whitespaces)
            lines.append(LyricLine(time: minutes * 60 + seconds, text: text))
        }
        return lines.sorted { $0.time < $1.time }
    }
}

private struct LRCLIBResponse: Decodable {
    let syncedLyrics: String?
    let plainLyrics: String?
}
