import SwiftUI

/// Màn hình tìm kiếm: gõ từ khóa -> gọi MusicService -> chạm vào bài để phát.
struct SearchView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var isSearching = false
    @State private var errorMessage: String?
    // Dùng chung với tab Nguồn nhạc qua AppStorage
    @AppStorage("selectedSourceID") private var selectedSourceID = "audius"

    var body: some View {
        NavigationStack {
            Group {
                if isSearching {
                    ProgressView("Đang tìm...")
                } else if let errorMessage {
                    ContentUnavailableView(
                        "Không tìm được",
                        systemImage: "wifi.exclamationmark",
                        description: Text(errorMessage)
                    )
                } else if results.isEmpty {
                    ContentUnavailableView(
                        "Tìm bài hát",
                        systemImage: "music.note.list",
                        description: Text("Nhập tên bài hoặc ca sĩ rồi nhấn Tìm.\nAudius: phát full bài. Deezer: nghe thử 30 giây.")
                    )
                } else {
                    List(Array(results.enumerated()), id: \.element.id) { index, track in
                        Button {
                            player.play(tracks: results, startingAt: index)
                        } label: {
                            TrackRow(track: track, isCurrent: player.currentTrack?.id == track.id)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Tìm kiếm")
            .searchable(text: $query, prompt: "Tên bài, ca sĩ...")
            .onSubmit(of: .search) { runSearch() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("Nguồn nhạc", selection: $selectedSourceID) {
                        ForEach(ServiceRegistry.all, id: \.id) { service in
                            Text(service.displayName).tag(service.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedSourceID) { _, _ in
                        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                            runSearch()
                        }
                    }
                }
            }
        }
    }

    private func runSearch() {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else { return }
        isSearching = true
        errorMessage = nil
        Task {
            do {
                results = try await ServiceRegistry.service(id: selectedSourceID).search(query: keyword)
            } catch {
                errorMessage = error.localizedDescription
                results = []
            }
            isSearching = false
        }
    }
}

private struct TrackRow: View {
    let track: Track
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: track.artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.secondary.opacity(0.2)
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if isCurrent {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Color.accentColor)
            }
        }
        .contentShape(Rectangle())
    }
}
