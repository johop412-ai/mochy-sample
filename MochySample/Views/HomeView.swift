import SwiftUI

/// Trang chủ kiểu Mochy: thẻ hero "Gợi ý hôm nay" + các hàng bài thịnh hành cuộn ngang.
/// Dữ liệu lấy từ mục Trending của Audius (phát full bài).
struct HomeView: View {
    @EnvironmentObject private var player: PlayerViewModel

    @State private var trending: [Track] = []
    @State private var electronic: [Track] = []
    @State private var hiphop: [Track] = []
    @State private var isLoading = true
    @State private var loadFailed = false

    private let audius = AudiusService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header

                    if isLoading {
                        ProgressView("Đang tải nhạc thịnh hành...")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else if loadFailed && trending.isEmpty {
                        ContentUnavailableView(
                            "Không tải được nhạc",
                            systemImage: "wifi.exclamationmark",
                            description: Text("Kiểm tra mạng rồi mở lại app để thử lại.")
                        )
                    } else {
                        if let hero = heroTrack, let heroIndex = trending.firstIndex(of: hero) {
                            heroCard(hero: hero, index: heroIndex)
                        }
                        section(title: "Đang thịnh hành", tracks: trending)
                        section(title: "Electronic", tracks: electronic)
                        section(title: "Hip-Hop/Rap", tracks: hiphop)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 110) // chừa chỗ cho mini player + thanh tab nổi
            }
            .background(Color.black)
            .task { await load() }
        }
    }

    // MARK: - Phần đầu trang

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ZStack {
                    Circle().fill(Color.white.opacity(0.12))
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)

                Spacer()

                ZStack {
                    Circle().fill(
                        LinearGradient(colors: [.purple, .indigo],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    Text("Nu")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)
            }

            Text("Trang chủ")
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Thẻ hero

    private var heroTrack: Track? {
        trending.first { $0.artworkLargeURL != nil } ?? trending.first
    }

    private func heroCard(hero: Track, index: Int) -> some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: hero.artworkLargeURL ?? hero.artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.white.opacity(0.08)
            }
            .frame(height: 380)
            .frame(maxWidth: .infinity)
            .clipped()

            LinearGradient(colors: [.clear, .black.opacity(0.55), .black.opacity(0.85)],
                           startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 5) {
                Text("GỢI Ý HÔM NAY")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.75))
                Text(hero.title)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(hero.artist)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)

                Button {
                    player.play(tracks: trending, startingAt: index)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "play.fill")
                        Text("Phát")
                    }
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Color.white, in: Capsule())
                }
                .padding(.top, 8)
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .onTapGesture { player.play(tracks: trending, startingAt: index) }
    }

    // MARK: - Hàng ngang theo mục

    @ViewBuilder
    private func section(title: String, tracks: [Track]) -> some View {
        if !tracks.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.system(size: 21, weight: .heavy))
                    .foregroundStyle(.white)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                            Button {
                                player.play(tracks: tracks, startingAt: index)
                            } label: {
                                trackCard(track)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func trackCard(_ track: Track) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: track.artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.white.opacity(0.08)
            }
            .frame(width: 148, height: 148)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(track.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(track.artist)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
        }
        .frame(width: 148)
    }

    // MARK: - Tải dữ liệu

    private func load() async {
        if !trending.isEmpty { return }
        isLoading = true
        loadFailed = false
        do {
            async let t = audius.trending(limit: 20)
            async let e = audius.trending(genre: "Electronic", limit: 15)
            async let h = audius.trending(genre: "Hip-Hop/Rap", limit: 15)
            trending = try await t
            electronic = (try? await e) ?? []
            hiphop = (try? await h) ?? []
        } catch {
            loadFailed = true
        }
        isLoading = false
    }
}
