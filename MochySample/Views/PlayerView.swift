import SwiftUI

/// Thanh phát nhạc thu nhỏ ở dưới màn hình chính.
struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerViewModel

    var body: some View {
        if let track = player.currentTrack {
            HStack(spacing: 12) {
                AsyncImage(url: track.artworkURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.secondary.opacity(0.2)
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 6))

                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                }
                Button {
                    player.next()
                } label: {
                    Image(systemName: "forward.fill")
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
    }
}

/// Trình phát toàn màn hình: ảnh bìa, thanh tua, nút điều khiển và lời bài hát.
struct PlayerView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var isSeeking = false
    @State private var seekValue: TimeInterval = 0

    var body: some View {
        NavigationStack {
            if let track = player.currentTrack {
                ScrollView {
                    VStack(spacing: 20) {
                        AsyncImage(url: track.artworkURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color.secondary.opacity(0.2)
                        }
                        .frame(width: 260, height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 12, y: 6)
                        .padding(.top)

                        VStack(spacing: 4) {
                            Text(track.title)
                                .font(.title3.weight(.bold))
                                .multilineTextAlignment(.center)
                            Text(track.artist)
                                .foregroundStyle(.secondary)
                        }

                        // Thanh tua
                        VStack(spacing: 4) {
                            Slider(
                                value: Binding(
                                    get: { isSeeking ? seekValue : player.currentTime },
                                    set: { seekValue = $0 }
                                ),
                                in: 0...max(player.duration, 1),
                                onEditingChanged: { editing in
                                    isSeeking = editing
                                    if !editing { player.seek(to: seekValue) }
                                }
                            )
                            HStack {
                                Text(formatTime(isSeeking ? seekValue : player.currentTime))
                                Spacer()
                                Text(formatTime(player.duration))
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)

                        // Nút điều khiển
                        HStack(spacing: 36) {
                            Button { player.previous() } label: {
                                Image(systemName: "backward.fill").font(.title2)
                            }
                            Button { player.togglePlayPause() } label: {
                                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                    .font(.system(size: 56))
                            }
                            Button { player.next() } label: {
                                Image(systemName: "forward.fill").font(.title2)
                            }
                        }

                        // Yêu thích + Tải xuống (lưu vào Thư viện trên máy)
                        HStack(spacing: 34) {
                            Button {
                                library.toggleFavorite(track)
                            } label: {
                                Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                                    .font(.title3)
                                    .foregroundStyle(library.isFavorite(track) ? Color.pink : .primary)
                            }
                            if library.isDownloading(track) {
                                ProgressView()
                            } else {
                                Button {
                                    Task { await library.download(track) }
                                } label: {
                                    Image(systemName: library.isDownloaded(track) ? "arrow.down.circle.fill" : "arrow.down.circle")
                                        .font(.title3)
                                        .foregroundStyle(library.isDownloaded(track) ? Color.pink : .primary)
                                }
                                .disabled(track.streamURL == nil || library.isDownloaded(track))
                            }
                        }

                        Divider().padding(.horizontal)

                        LyricsView()
                            .padding(.horizontal)
                    }
                    .padding(.bottom, 32)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Đóng") { dismiss() }
                    }
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
