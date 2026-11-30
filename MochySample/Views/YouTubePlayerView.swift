import SwiftUI
import WebKit

/// Màn hình phát video YouTube bằng trình nhúng CHÍNH THỨC của YouTube (IFrame embed).
/// Dùng cho các bài từ nguồn YouTube: phát full bài dạng video, phải bật màn hình
/// (khóa màn hình là dừng — giới hạn của YouTube, đã thông báo với người dùng).
/// Có nút bài trước/bài tiếp để chạy trong danh sách kết quả đang mở.
struct YouTubePlayerView: View {
    let tracks: [Track]
    @State var currentIndex: Int
    @Environment(\.dismiss) private var dismiss

    private var track: Track? {
        tracks.indices.contains(currentIndex) ? tracks[currentIndex] : nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let track {
                    YouTubeWebView(videoID: track.id)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .background(Color.black)

                    VStack(spacing: 4) {
                        Text(track.title)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(track.artist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)

                    HStack(spacing: 44) {
                        Button {
                            if currentIndex > 0 { currentIndex -= 1 }
                        } label: {
                            Image(systemName: "backward.fill").font(.title2)
                        }
                        .disabled(currentIndex == 0)

                        Button {
                            if currentIndex + 1 < tracks.count { currentIndex += 1 }
                        } label: {
                            Image(systemName: "forward.fill").font(.title2)
                        }
                        .disabled(currentIndex + 1 >= tracks.count)
                    }

                    Text("Đang phát qua YouTube — cần bật màn hình, khóa màn hình video sẽ dừng.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                Spacer()
            }
            .padding(.top, 12)
            .background(Color.black)
            .navigationTitle("YouTube")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

/// WKWebView chứa trang nhúng youtube-nocookie với IFrame player chính thức.
private struct YouTubeWebView: UIViewRepresentable {
    let videoID: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.backgroundColor = .black
        load(webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.currentVideoID != videoID {
            context.coordinator.currentVideoID = videoID
            load(webView)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(currentVideoID: videoID)
    }

    private func load(_ webView: WKWebView) {
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>body{margin:0;background:#000}iframe{position:absolute;top:0;left:0;width:100%;height:100%;border:0}</style>
        </head>
        <body>
            <iframe src="https://www.youtube-nocookie.com/embed/\(videoID)?autoplay=1&playsinline=1&rel=0"
                    allow="autoplay; encrypted-media; picture-in-picture"
                    allowfullscreen></iframe>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
    }

    final class Coordinator {
        var currentVideoID: String
        init(currentVideoID: String) { self.currentVideoID = currentVideoID }
    }
}
