import Foundation

/// Chuẩn chung cho MỌI nguồn nhạc.
///
/// Muốn thêm nguồn mới (SoundCloud, Spotify, YouTube Music...), bạn chỉ cần
/// tạo 1 struct/class tuân theo protocol này rồi đăng ký vào `ServiceRegistry`.
/// Player, màn hình tìm kiếm và màn hình lời KHÔNG phải sửa gì cả.
protocol MusicService {
    /// Mã nguồn duy nhất, ví dụ "deezer"
    var id: String { get }
    /// Tên hiển thị, ví dụ "Deezer"
    var displayName: String { get }

    /// Tìm bài hát theo từ khóa
    func search(query: String) async throws -> [Track]

    /// Lấy link phát cho 1 bài.
    /// Có nguồn trả link ngay trong kết quả tìm kiếm (Deezer preview) thì
    /// hàm này chỉ việc trả lại `track.streamURL`.
    /// Có nguồn phải gọi thêm 1 API nữa thì gọi tại đây.
    func streamURL(for track: Track) async throws -> URL?
}

/// Nơi đăng ký tất cả nguồn nhạc đang có trong app.
enum ServiceRegistry {
    static let all: [any MusicService] = [
        AudiusService(),   // phát full bài, miễn phí — nguồn mặc định
        JamendoService(),  // phát full bài + nghe khi tắt màn hình; cần Client ID miễn phí của người dùng
        YouTubeService(),  // đúng bài thịnh hành, full bài qua video nhúng; phải bật màn hình; cần API key miễn phí của người dùng
        DeezerService(),   // chỉ nghe thử 30 giây (giới hạn API công khai)
        // Thêm nguồn mới ở đây, ví dụ:
        // SoundCloudService(),
        // SpotifyService(),
    ]

    static var `default`: any MusicService { all[0] }

    static func service(id: String) -> any MusicService {
        all.first { $0.id == id } ?? all[0]
    }
}

enum MusicServiceError: LocalizedError {
    case badResponse
    case noStreamURL
    case needsSetup(message: String)

    var errorDescription: String? {
        switch self {
        case .badResponse: return "Máy chủ nguồn nhạc trả về dữ liệu không hợp lệ."
        case .noStreamURL: return "Không lấy được link phát cho bài này."
        case .needsSetup(let message): return message
        }
    }
}
