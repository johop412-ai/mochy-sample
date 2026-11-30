import Foundation

/// Một bài hát thống nhất cho mọi nguồn nhạc.
/// Nguồn nào (Deezer, SoundCloud, Spotify...) cũng phải map về model này
/// thì Player và giao diện không cần biết bài đến từ đâu.
struct Track: Identifiable, Equatable, Codable {
    let id: String            // id của bài tại nguồn, ví dụ "3135556" (Deezer)
    let sourceID: String      // nguồn phát, ví dụ "deezer"
    let title: String
    let artist: String
    let album: String?
    let duration: TimeInterval
    let artworkURL: URL?
    var artworkLargeURL: URL? = nil  // ảnh bìa cỡ lớn (1000x1000) cho thẻ hero ở Trang chủ
    var streamURL: URL?       // link phát trực tiếp (Deezer: preview 30 giây; bài đã tải: file trong máy)
}
