import SwiftUI

/// Màn hình tìm kiếm kiểu Mochy: tiêu đề lớn, ô tìm bo tròn,
/// bên dưới là "Tìm gần đây" khi chưa có kết quả.
/// Chạm vào bài để phát; nguồn phát chọn ở góc phải trên (Audius full bài / Deezer 30 giây).
struct SearchView: View {
    @EnvironmentObject private var player: PlayerViewModel
    // Dùng chung với tab Cài đặt qua AppStorage
    @AppStorage("selectedSourceID") private var selectedSourceID = "audius"
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var isSearching = false
    @State private var errorMessage: String?
    @State private var recents: [String] = []
    // Phát video YouTube (bài nguồn YouTube không đi qua AVPlayer)
    @State private var showYouTubePlayer = false
    @State private var youtubeTracks: [Track] = []
    @State private var youtubeIndex = 0

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                header
                searchBar
                content
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .background(Color.black)
            .onAppear { recents = Self.loadRecents() }
            .sheet(isPresented: $showYouTubePlayer) {
                YouTubePlayerView(tracks: youtubeTracks, currentIndex: youtubeIndex)
            }
        }
    }

    // MARK: - Đầu trang + chọn nguồn

    private var header: some View {
        HStack(alignment: .center) {
            Text("Tìm kiếm")
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(.white)
            Spacer()
            Menu {
                ForEach(ServiceRegistry.all, id: \.id) { service in
                    Button {
                        selectedSourceID = service.id
                        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                            runSearch()
                        }
                    } label: {
                        if service.id == selectedSourceID {
                            Label(service.displayName, systemImage: "checkmark")
                        } else {
                            Text(service.displayName)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(ServiceRegistry.service(id: selectedSourceID).displayName)
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.10), in: Capsule())
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.5))
            TextField("Bài hát, nghệ sĩ", text: $query)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit { runSearch() }
            if !query.isEmpty {
                Button {
                    query = ""
                    results = []
                    errorMessage = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.white.opacity(0.10), in: Capsule())
    }

    // MARK: - Nội dung

    @ViewBuilder
    private var content: some View {
        if isSearching {
            ProgressView("Đang tìm...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage {
            ContentUnavailableView(
                "Không tìm được",
                systemImage: "wifi.exclamationmark",
                description: Text(errorMessage)
            )
        } else if !results.isEmpty {
            List(Array(results.enumerated()), id: \.element.id) { index, track in
                Button {
                    if track.sourceID == "youtube" {
                        youtubeTracks = results
                        youtubeIndex = index
                        showYouTubePlayer = true
                    } else {
                        player.play(tracks: results, startingAt: index)
                    }
                } label: {
                    TrackRow(track: track, isCurrent: player.currentTrack?.id == track.id)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
        } else {
            recentsView
        }
    }

    private var recentsView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tìm gần đây")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(.white)
                Spacer()
                if !recents.isEmpty {
                    Button("Xoá tất cả") {
                        recents = []
                        Self.saveRecents(recents)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.pink)
                }
            }
            if recents.isEmpty {
                Text("Chưa có tìm kiếm nào gần đây.\nGõ tên bài hoặc ca sĩ ở ô trên rồi nhấn Tìm.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.top, 4)
                Spacer()
            } else {
                List {
                    ForEach(recents, id: \.self) { term in
                        Button {
                            query = term
                            runSearch()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock")
                                    .foregroundStyle(.white.opacity(0.45))
                                Text(term)
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .swipeActions {
                            Button("Xoá", role: .destructive) {
                                recents.removeAll { $0 == term }
                                Self.saveRecents(recents)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
            }
        }
    }

    // MARK: - Tìm kiếm + lịch sử tìm

    private func runSearch() {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else { return }
        saveRecent(keyword)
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

    private func saveRecent(_ keyword: String) {
        recents.removeAll { $0.lowercased() == keyword.lowercased() }
        recents.insert(keyword, at: 0)
        recents = Array(recents.prefix(10))
        Self.saveRecents(recents)
    }

    private static let recentsKey = "search.recents"

    private static func loadRecents() -> [String] {
        guard let data = UserDefaults.standard.data(forKey: recentsKey),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return decoded
    }

    private static func saveRecents(_ recents: [String]) {
        if let data = try? JSONEncoder().encode(recents) {
            UserDefaults.standard.set(data, forKey: recentsKey)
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
                    .foregroundStyle(isCurrent ? Color.pink : .primary)
                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if isCurrent {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Color.pink)
            }
        }
        .contentShape(Rectangle())
    }
}
