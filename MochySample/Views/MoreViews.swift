import SwiftUI

// MARK: - Thư viện

/// Tab Thư viện kiểu Mochy: Yêu thích / Đã tải xuống / Lịch sử nghe / Hàng đợi + Playlist tự tạo.
/// Mọi dữ liệu nằm trong LibraryStore (lưu trên máy).
struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerViewModel
    @State private var showNewPlaylist = false
    @State private var newPlaylistName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    libraryRow(icon: "heart.fill", color: .red, title: "Yêu thích",
                               subtitle: "\(library.favorites.count) bài") {
                        TrackListView(title: "Yêu thích", tracks: library.favorites,
                                      onRemove: { library.toggleFavorite($0) })
                    }
                    libraryRow(icon: "arrow.down", color: .blue, title: "Đã tải xuống",
                               subtitle: "\(library.downloads.count) bài") {
                        TrackListView(title: "Đã tải xuống", tracks: library.downloads,
                                      transform: { library.downloadedPlayable($0) },
                                      onRemove: { library.deleteDownload($0) })
                    }
                    libraryRow(icon: "clock", color: .purple, title: "Lịch sử nghe",
                               subtitle: "\(library.history.count) lượt nghe") {
                        TrackListView(title: "Lịch sử nghe", tracks: library.history,
                                      onRemove: { library.removeFromHistory($0) })
                    }
                    libraryRow(icon: "list.bullet", color: .gray, title: "Hàng đợi",
                               subtitle: player.queue.isEmpty ? "Chưa có bài nào" : "\(player.queue.count) bài đang chờ") {
                        TrackListView(title: "Hàng đợi", tracks: player.queue)
                    }
                }

                Section("Playlist") {
                    if library.playlists.isEmpty {
                        Text("Chưa có playlist nào. Bấm \"Playlist mới\" để tạo.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(library.playlists) { playlist in
                        NavigationLink {
                            PlaylistDetailView(playlistID: playlist.id)
                        } label: {
                            HStack(spacing: 12) {
                                playlistCover(playlist)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(playlist.name)
                                        .font(.body.weight(.semibold))
                                        .lineLimit(1)
                                    Text("\(playlist.tracks.count) bài")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .swipeActions {
                            Button("Xoá", role: .destructive) { library.deletePlaylist(playlist) }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
            .navigationTitle("Thư viện")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Playlist mới") { showNewPlaylist = true }
                        .fontWeight(.semibold)
                }
            }
            .alert("Playlist mới", isPresented: $showNewPlaylist) {
                TextField("Tên playlist", text: $newPlaylistName)
                Button("Tạo") {
                    library.createPlaylist(name: newPlaylistName)
                    newPlaylistName = ""
                }
                Button("Huỷ", role: .cancel) { newPlaylistName = "" }
            }
            .onAppear { library.reloadHistory() }
        }
    }

    private func libraryRow<Destination: View>(icon: String, color: Color, title: String,
                                               subtitle: String,
                                               @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(color, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body.weight(.semibold))
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func playlistCover(_ playlist: Playlist) -> some View {
        Group {
            if let url = playlist.tracks.first?.artworkURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.secondary.opacity(0.2)
                }
            } else {
                ZStack {
                    Color.secondary.opacity(0.2)
                    Image(systemName: "music.note")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Danh sách bài dùng chung

/// Danh sách bài hát: chạm để phát (cả danh sách thành hàng đợi), vuốt để xoá khỏi danh sách.
struct TrackListView: View {
    let title: String
    let tracks: [Track]
    var transform: (Track) -> Track = { $0 }
    var onRemove: ((Track) -> Void)? = nil

    @EnvironmentObject private var player: PlayerViewModel
    @State private var showYouTubePlayer = false
    @State private var youtubeIndex = 0

    var body: some View {
        Group {
            if tracks.isEmpty {
                ContentUnavailableView("Chưa có bài nào", systemImage: "music.note",
                                       description: Text("Danh sách này đang trống."))
            } else {
                List(Array(tracks.enumerated()), id: \.offset) { index, track in
                    Button {
                        if track.sourceID == "youtube" {
                            youtubeIndex = index
                            showYouTubePlayer = true
                        } else {
                            player.play(tracks: tracks.map(transform), startingAt: index)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: track.artworkURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Color.secondary.opacity(0.2)
                            }
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 1) {
                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if player.currentTrack?.id == track.id,
                               player.currentTrack?.sourceID == track.sourceID {
                                Image(systemName: "speaker.wave.2.fill")
                                    .foregroundStyle(.pink)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        if let onRemove {
                            Button("Xoá", role: .destructive) { onRemove(track) }
                        }
                    }
                }
                .listStyle(.plain)
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showYouTubePlayer) {
            YouTubePlayerView(tracks: tracks, currentIndex: youtubeIndex)
        }
    }
}

// MARK: - Chi tiết playlist

struct PlaylistDetailView: View {
    let playlistID: UUID
    @EnvironmentObject private var library: LibraryStore
    @State private var showAddTracks = false

    var body: some View {
        Group {
            if let playlist = library.playlist(id: playlistID) {
                TrackListView(title: playlist.name, tracks: playlist.tracks,
                              onRemove: { library.remove($0, fromPlaylist: playlistID) })
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                showAddTracks = true
                            } label: {
                                Label("Thêm bài", systemImage: "plus")
                            }
                        }
                    }
                    .sheet(isPresented: $showAddTracks) {
                        AddTracksSheet(playlistID: playlistID)
                    }
            } else {
                ContentUnavailableView("Playlist đã bị xoá", systemImage: "music.note.list")
            }
        }
    }
}

/// Chọn bài từ Yêu thích + Lịch sử để thêm vào playlist.
struct AddTracksSheet: View {
    let playlistID: UUID
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    private var candidates: [Track] {
        var seen = Set<String>()
        return (library.favorites + library.history).filter {
            seen.insert(LibraryStore.trackKey($0)).inserted
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if candidates.isEmpty {
                    ContentUnavailableView(
                        "Chưa có bài để thêm",
                        systemImage: "music.note",
                        description: Text("Hãy nghe hoặc thích vài bài trước,\nrồi quay lại đây để thêm vào playlist.")
                    )
                } else {
                    List(candidates, id: \.id) { track in
                        let inPlaylist = library.playlist(id: playlistID)?.tracks.contains {
                            LibraryStore.trackKey($0) == LibraryStore.trackKey(track)
                        } ?? false
                        Button {
                            if !inPlaylist { library.add(track, toPlaylist: playlistID) }
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: track.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.secondary.opacity(0.2)
                                }
                                .frame(width: 42, height: 42)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: inPlaylist ? "checkmark.circle.fill" : "plus.circle")
                                    .foregroundStyle(inPlaylist ? .pink : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Thêm bài vào playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Cài đặt

/// Tab Cài đặt kiểu Mochy: thẻ tài khoản, các mục có tiêu đề đỏ,
/// chọn chế độ giao diện và nguồn nhạc, công tắc lời bài hát.
struct SettingsView: View {
    @AppStorage("selectedSourceID") private var selectedSourceID = "audius"
    @AppStorage("appearanceMode") private var appearanceMode = "dark"
    @AppStorage("lyricsEnabled") private var lyricsEnabled = true
    @AppStorage("jamendoClientID") private var jamendoClientID = ""
    @AppStorage("youtubeAPIKey") private var youtubeAPIKey = ""

    private func note(for serviceID: String) -> String {
        switch serviceID {
        case "audius": return "Phát FULL bài, miễn phí, không cần tài khoản"
        case "jamendo": return "Phát FULL bài + nghe khi tắt màn hình; cần Client ID miễn phí (mục Jamendo bên dưới)"
        case "youtube": return "Đúng bài thịnh hành, FULL bài qua video; phải bật màn hình; cần API key miễn phí (mục YouTube bên dưới)"
        case "deezer": return "Chỉ nghe thử 30 giây mỗi bài (giới hạn của Deezer)"
        default: return ""
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tài khoản Nu Sample")
                                .font(.body.weight(.semibold))
                            Text("Không cần đăng nhập")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("! Nu")
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Yêu thích, playlist, lịch sử nghe và bài đã tải chỉ lưu trên máy này, không đồng bộ lên máy chủ.")
                }

                Section {
                    Picker("Chế độ", selection: $appearanceMode) {
                        Text("Tự động").tag("auto")
                        Text("Sáng").tag("light")
                        Text("Tối").tag("dark")
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Giao diện").foregroundStyle(.pink).font(.headline)
                }

                Section {
                    ForEach(ServiceRegistry.all, id: \.id) { service in
                        Button {
                            selectedSourceID = service.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(service.displayName)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(note(for: service.id))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedSourceID == service.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.pink)
                                        .fontWeight(.bold)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Nguồn nhạc").foregroundStyle(.pink).font(.headline)
                } footer: {
                    Text("Áp dụng cho tìm kiếm. Trang chủ luôn dùng Audius (full bài).")
                }

                Section {
                    TextField("Client ID", text: $jamendoClientID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Jamendo").foregroundStyle(.pink).font(.headline)
                } footer: {
                    Text("Lấy Client ID miễn phí: vào devportal.jamendo.com, đăng ký tài khoản, tạo 1 app rồi copy Client ID dán vào đây. Chỉ cần làm 1 lần.")
                }

                Section {
                    TextField("API key", text: $youtubeAPIKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("YouTube").foregroundStyle(.pink).font(.headline)
                } footer: {
                    Text("Lấy API key miễn phí: vào console.cloud.google.com, tạo project, bật \"YouTube Data API v3\", tạo API key rồi dán vào đây. Chỉ cần làm 1 lần. Key chỉ lưu trên máy này.")
                }

                Section {
                    Toggle("Hiện lời bài hát", isOn: $lyricsEnabled)
                        .tint(.pink)
                } header: {
                    Text("Âm thanh & lời").foregroundStyle(.pink).font(.headline)
                }

                Section {
                    LabeledContent("Tên app", value: "Nu Sample")
                    LabeledContent("Lời bài hát", value: "LRCLIB (đồng bộ)")
                } header: {
                    Text("Giới thiệu").foregroundStyle(.pink).font(.headline)
                }
            }
            .navigationTitle("Cài đặt")
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
        }
    }
}
