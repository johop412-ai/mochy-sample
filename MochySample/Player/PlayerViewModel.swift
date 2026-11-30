import AVFoundation
import Foundation
import MediaPlayer
import UIKit

/// Lõi phát nhạc của app.
///
/// Việc nó làm:
/// - Phát nhạc bằng AVPlayer, phát nền khi khóa màn hình (AVAudioSession .playback)
/// - Hiện thông tin bài ở màn hình khóa / Control Center (MPNowPlayingInfoCenter)
/// - Nhận lệnh từ tai nghe / màn hình khóa: play, pause, next, prev (MPRemoteCommandCenter)
/// - Quản lý hàng đợi (queue), tự chuyển bài khi hết bài
/// - Tải lời đồng bộ và tính dòng lời hiện tại theo thời gian phát
@MainActor
final class PlayerViewModel: ObservableObject {
    @Published var queue: [Track] = []
    @Published var currentIndex: Int = 0
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var lyrics: [LyricLine] = []
    @Published var isLoadingLyrics = false

    var currentTrack: Track? {
        queue.indices.contains(currentIndex) ? queue[currentIndex] : nil
    }

    /// Dòng lời đang hát tại thời điểm hiện tại (để giao diện tô sáng).
    var currentLyricIndex: Int? {
        guard !lyrics.isEmpty else { return nil }
        var result: Int?
        for (index, line) in lyrics.enumerated() where line.time <= currentTime {
            result = index
        }
        return result
    }

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    init() {
        configureAudioSession()
        configureRemoteCommands()
        observePlaybackTime()
        observeTrackEnd()
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    // MARK: - Phát nhạc

    /// Phát 1 danh sách từ vị trí chỉ định — dùng khi người dùng chạm vào 1 bài
    /// trong kết quả tìm kiếm: cả danh sách thành hàng đợi.
    func play(tracks: [Track], startingAt index: Int) {
        guard tracks.indices.contains(index) else { return }
        queue = tracks
        currentIndex = index
        startCurrentTrack()
    }

    func togglePlayPause() {
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
        updateNowPlayingInfo()
    }

    func next() {
        guard currentIndex + 1 < queue.count else { return }
        currentIndex += 1
        startCurrentTrack()
    }

    func previous() {
        // Đang phát quá 3 giây thì quay về đầu bài, chưa tới 3 giây thì về bài trước.
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        startCurrentTrack()
    }

    func seek(to seconds: TimeInterval) {
        let target = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: target) { [weak self] _ in
            Task { @MainActor in self?.updateNowPlayingInfo() }
        }
    }

    private func startCurrentTrack() {
        guard let track = currentTrack else { return }
        lyrics = []
        currentTime = 0

        Task {
            do {
                let service = ServiceRegistry.all.first { $0.id == track.sourceID } ?? ServiceRegistry.default
                guard let url = try await service.streamURL(for: track) else {
                    throw MusicServiceError.noStreamURL
                }
                let item = AVPlayerItem(url: url)
                player.replaceCurrentItem(with: item)
                duration = track.duration
                player.play()
                isPlaying = true
                updateNowPlayingInfo()
                Self.recordHistory(track)
                loadLyrics(for: track)
            } catch {
                isPlaying = false
            }
        }
    }

    /// Ghi bài vừa phát vào lịch sử nghe (UserDefaults, tối đa 60 bài, mới nhất lên đầu).
    /// LibraryStore đọc cùng kho này để hiện ở tab Thư viện.
    private static func recordHistory(_ track: Track) {
        let key = "library.history"
        let defaults = UserDefaults.standard
        var list: [Track] = []
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([Track].self, from: data) {
            list = decoded
        }
        list.removeAll { $0.id == track.id && $0.sourceID == track.sourceID }
        list.insert(track, at: 0)
        list = Array(list.prefix(60))
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: key)
        }
    }

    private func loadLyrics(for track: Track) {
        // Tôn trọng công tắc "Hiện lời bài hát" ở tab Cài đặt
        let lyricsEnabled = UserDefaults.standard.object(forKey: "lyricsEnabled") as? Bool ?? true
        guard lyricsEnabled else { return }
        isLoadingLyrics = true
        Task {
            let lines = await LyricsService.syncedLyrics(trackTitle: track.title, artist: track.artist)
            // Chỉ nhận lời nếu vẫn đang phát đúng bài đã yêu cầu
            if currentTrack?.id == track.id {
                lyrics = lines
            }
            isLoadingLyrics = false
        }
    }

    // MARK: - Theo dõi thời gian phát

    private func observePlaybackTime() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let itemDuration = self.player.currentItem?.duration.seconds,
                   itemDuration.isFinite, itemDuration > 0 {
                    self.duration = itemDuration
                }
            }
        }
    }

    private func observeTrackEnd() {
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.currentIndex + 1 < self.queue.count {
                    self.next()
                } else {
                    self.isPlaying = false
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    // MARK: - Phát nền + màn hình khóa

    private func configureAudioSession() {
        do {
            // .playback = phát cả khi máy đang im lặng / khóa màn hình
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Không cấu hình được AVAudioSession: \(error)")
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let album = track.album {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        // Tải ảnh bìa rồi cập nhật lại vào màn hình khóa
        if let artworkURL = track.artworkURL {
            Task {
                guard let (data, _) = try? await URLSession.shared.data(from: artworkURL),
                      let image = UIImage(data: data) else { return }
                var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                updated[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
            }
        }
    }
}
