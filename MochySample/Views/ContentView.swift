import SwiftUI

/// Màn hình gốc kiểu Mochy: 4 tab (Trang chủ, Thư viện, Cài đặt, Tìm kiếm)
/// với thanh tab nổi hình viên thuốc ở đáy; mini player nằm ngay trên thanh tab.
/// Chạm vào mini player sẽ mở trình phát toàn màn hình.
struct ContentView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @AppStorage("appearanceMode") private var appearanceMode = "dark"
    @State private var selectedTab = 0
    @State private var showFullPlayer = false

    private var colorScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil // Tự động theo hệ thống
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView()
                    .tag(0)
                    .toolbar(.hidden, for: .tabBar)
                LibraryView()
                    .tag(1)
                    .toolbar(.hidden, for: .tabBar)
                SettingsView()
                    .tag(2)
                    .toolbar(.hidden, for: .tabBar)
                SearchView()
                    .tag(3)
                    .toolbar(.hidden, for: .tabBar)
            }

            VStack(spacing: 10) {
                if player.currentTrack != nil {
                    MiniPlayerView()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                        .padding(.horizontal, 14)
                        .onTapGesture { showFullPlayer = true }
                }
                FloatingTabBar(selectedTab: $selectedTab)
                    .padding(.horizontal, 16)
            }
            .padding(.bottom, 10)
        }
        .preferredColorScheme(colorScheme)
        .sheet(isPresented: $showFullPlayer) {
            PlayerView()
        }
    }
}

/// Thanh tab nổi: nền xám đậm hình viên thuốc, icon đang chọn màu đỏ hồng
/// giống giao diện Mochy trong ảnh mẫu.
private struct FloatingTabBar: View {
    @Binding var selectedTab: Int

    private let tabs: [(icon: String, label: String)] = [
        ("house.fill", "Trang chủ"),
        ("music.note", "Thư viện"),
        ("slider.horizontal.3", "Cài đặt"),
        ("magnifyingglass", "Tìm kiếm"),
    ]

    var body: some View {
        HStack {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                Button {
                    selectedTab = index
                } label: {
                    ZStack {
                        if selectedTab == index {
                            Capsule()
                                .fill(Color.black.opacity(0.55))
                                .frame(width: 70, height: 44)
                        }
                        Image(systemName: tab.icon)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(selectedTab == index
                                             ? Color(red: 0.98, green: 0.22, blue: 0.33)
                                             : Color.white.opacity(0.85))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
            }
        }
        .background(Color(white: 0.13), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }
}
