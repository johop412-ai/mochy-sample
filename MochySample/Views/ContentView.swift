import SwiftUI

/// Màn hình gốc: trên là tìm kiếm, dưới là thanh phát nhạc thu nhỏ.
/// Chạm vào thanh thu nhỏ sẽ mở trình phát toàn màn hình.
struct ContentView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @State private var showFullPlayer = false

    var body: some View {
        VStack(spacing: 0) {
            SearchView()
            if player.currentTrack != nil {
                MiniPlayerView()
                    .onTapGesture { showFullPlayer = true }
            }
        }
        .sheet(isPresented: $showFullPlayer) {
            PlayerView()
        }
    }
}
