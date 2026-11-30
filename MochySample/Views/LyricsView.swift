import SwiftUI

/// Danh sách lời đồng bộ: dòng đang hát được tô đậm và tự cuộn tới.
struct LyricsView: View {
    @EnvironmentObject private var player: PlayerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Lời bài hát")
                .font(.headline)

            if player.isLoadingLyrics {
                ProgressView("Đang tải lời...")
            } else if player.lyrics.isEmpty {
                Text("Chưa có lời đồng bộ cho bài này trên LRCLIB.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(player.lyrics) { line in
                            Text(line.text.isEmpty ? "♪" : line.text)
                                .font(.body.weight(isCurrent(line) ? .bold : .regular))
                                .foregroundStyle(isCurrent(line) ? Color.primary : .secondary)
                                .id(line.id)
                        }
                    }
                    .onChange(of: player.currentLyricIndex) { _, newIndex in
                        guard let newIndex, player.lyrics.indices.contains(newIndex) else { return }
                        withAnimation {
                            proxy.scrollTo(player.lyrics[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func isCurrent(_ line: LyricLine) -> Bool {
        guard let index = player.currentLyricIndex,
              player.lyrics.indices.contains(index) else { return false }
        return player.lyrics[index].id == line.id
    }
}
