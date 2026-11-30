import SwiftUI

@main
struct MochySampleApp: App {
    // Player dùng chung cho toàn app: tạo 1 lần duy nhất ở đây,
    // các màn hình lấy qua environmentObject.
    @StateObject private var player = PlayerViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
        }
    }
}
