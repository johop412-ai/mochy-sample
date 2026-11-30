import SwiftUI

/// Tab Hàng đợi: danh sách các bài đang chờ phát, chạm để nhảy tới bài đó.
struct QueueView: View {
    @EnvironmentObject private var player: PlayerViewModel

    var body: some View {
        NavigationStack {
            Group {
                if player.queue.isEmpty {
                    ContentUnavailableView(
                        "Hàng đợi trống",
                        systemImage: "music.note.list",
                        description: Text("Phát một bài ở Trang chủ hoặc Tìm kiếm,\ncả danh sách sẽ thành hàng đợi.")
                    )
                } else {
                    List(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                        Button {
                            player.play(tracks: player.queue, startingAt: index)
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: track.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.secondary.opacity(0.2)
                                }
                                .frame(width: 44, height: 44)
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
                                if index == player.currentIndex {
                                    Image(systemName: "speaker.wave.2.fill")
                                        .foregroundStyle(.pink)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Hàng đợi")
        }
    }
}

/// Tab Nguồn nhạc: chọn nguồn phát mặc định cho tìm kiếm + ghi chú từng nguồn.
/// Lựa chọn lưu bằng AppStorage, dùng chung với bộ chọn ở màn hình Tìm kiếm.
struct SourceSettingsView: View {
    @AppStorage("selectedSourceID") private var selectedSourceID = "audius"

    private func note(for serviceID: String) -> String {
        switch serviceID {
        case "audius": return "Phát FULL bài, miễn phí, không cần tài khoản"
        case "deezer": return "Chỉ nghe thử 30 giây mỗi bài (giới hạn của Deezer)"
        default: return ""
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Nguồn phát cho tìm kiếm") {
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
                }

                Section("Giới thiệu") {
                    LabeledContent("Tên app", value: "Nu Sample")
                    LabeledContent("Lời bài hát", value: "LRCLIB (đồng bộ theo nhạc)")
                    Text("Trang chủ lấy nhạc thịnh hành từ Audius nên luôn phát full bài. Deezer chỉ còn giữ làm nguồn phụ để tra cứu.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Nguồn nhạc")
        }
    }
}
