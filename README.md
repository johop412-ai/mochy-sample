# Nu Sample — khung app nghe nhạc tổng hợp (iOS / Swift)

Tên hiển thị của app: **Nu Sample** (tên project/thư mục trong Xcode vẫn là MochySample — đó chỉ là tên nội bộ, không hiện lên máy người dùng).

Project mẫu tối thiểu để học cách một app như Mochy hoạt động: **tìm nhạc từ một nguồn, phát nhạc (kể cả khi khóa màn hình), hiện lời chạy theo nhạc**. Kiến trúc tách lớp rõ ràng để bạn cắm thêm nguồn nhạc khác vào mà không phải sửa lõi.

## Yêu cầu

- macOS có **Xcode 16** trở lên (project dùng định dạng File System Synchronized Groups của Xcode 16)
- iPhone hoặc Simulator chạy **iOS 17+**
- Không cần API key nào cả

## Không có Mac? Build IPA qua GitHub Actions

Repo này đã kèm sẵn workflow `.github/workflows/build-ipa.yml`:

1. Mỗi lần đẩy code lên nhánh `main` (hoặc vào thẻ **Actions** → **Build IPA (unsigned)** → **Run workflow**), GitHub sẽ build bằng máy Mac của họ (runner `macos-15`, Xcode 16).
2. Build xong, vào lần chạy đó → mục **Artifacts** → tải `MochySample-IPA` (bên trong là file `MochySample-unsigned.ipa`). Artifact được giữ 14 ngày. Tải artifact cần đăng nhập GitHub.
3. File IPA này **chưa có chữ ký** — giống hệt cách bản Mochy gốc phân phối. Đưa vào **ESign** (hoặc AltStore/Sideloadly) trên iPhone, ký bằng chứng chỉ của bạn rồi cài.

## Cách chạy (có Mac)

1. Giải nén, mở file `MochySample.xcodeproj` bằng Xcode.
2. Chọn target **MochySample** → thẻ **Signing & Capabilities** → chọn Team của bạn (Apple ID cá nhân cũng được, để Xcode tự ký).
3. Chọn máy ảo hoặc iPhone thật rồi nhấn **Run** (⌘R).
4. Trong app: gõ tên bài hát/ca sĩ → nhấn Tìm → chạm vào một bài để phát. Chạm vào thanh phát nhạc ở dưới để mở trình phát đầy đủ kèm lời bài hát.

## Nguồn nhạc chính: Audius (full bài)

`Services/AudiusService.swift` dùng API công khai của Audius (`https://api.audius.co/v1`), không cần API key hay đăng nhập, phát **full bài** qua endpoint stream chính thức. Trong app, bấm nút chọn nguồn ở góc phải màn hình tìm kiếm để chuyển giữa **Audius** (mặc định) và Deezer. Kho Audius mạnh về indie/EDM/quốc tế, ít nhạc Việt thịnh hành. Code tự lọc bỏ các bài bị khóa stream (`is_streamable = false`).

## Nguồn nhạc phụ: Deezer (nghe thử 30 giây)

`Services/DeezerService.swift` dùng API công khai của Deezer (`https://api.deezer.com/search`), không cần đăng nhập. Giới hạn cần biết rõ: link `preview` của Deezer **chỉ dài 30 giây** — đó là bản nghe thử chính thức mà Deezer cho dùng công khai. Muốn phát full bài, bạn phải đi qua luồng đăng nhập chính thức và gói trả phí của từng nền tảng; không nên dùng các API nội bộ rò rỉ của bản web (vi phạm điều khoản, dễ bị khóa và rất hay gãy).

## Lời bài hát đồng bộ

`Services/LyricsService.swift` lấy lời từ **LRCLIB** (https://lrclib.net, miễn phí, không cần key), parse định dạng LRC `[mm:ss.xx]` thành từng dòng có mốc thời gian. Trình phát tự tô đậm và cuộn tới dòng đang hát. Không phải bài nào LRCLIB cũng có lời — app sẽ báo "chưa có lời" trong trường hợp đó.

## Cấu trúc project

```
MochySample/
├── App/MochySampleApp.swift        Điểm vào app, tạo Player dùng chung
├── Models/Track.swift              Model bài hát thống nhất cho mọi nguồn
├── Services/
│   ├── MusicService.swift          Protocol chuẩn + nơi đăng ký nguồn (ServiceRegistry)
│   ├── DeezerService.swift         Nguồn mẫu: Deezer
│   └── LyricsService.swift         Lời đồng bộ từ LRCLIB + bộ parse LRC
├── Player/PlayerViewModel.swift    Lõi phát nhạc (xem dưới)
└── Views/
    ├── ContentView.swift           Màn hình gốc + thanh phát thu nhỏ
    ├── SearchView.swift            Tìm kiếm và danh sách kết quả
    ├── PlayerView.swift            Trình phát toàn màn hình + MiniPlayer
    └── LyricsView.swift            Danh sách lời tự cuộn theo nhạc
Info.plist                          Khai báo Background Modes = audio (phát khi khóa màn hình)
```

## Lõi phát nhạc làm được gì

Trong `Player/PlayerViewModel.swift`:

- Phát bằng `AVPlayer`, cấu hình `AVAudioSession` loại `.playback` để phát nền.
- Hiện tên bài, ca sĩ, ảnh bìa ở **màn hình khóa / Control Center** (`MPNowPlayingInfoCenter`).
- Nhận lệnh **play/pause/next/prev/tua** từ tai nghe và màn hình khóa (`MPRemoteCommandCenter`).
- Hàng đợi phát (queue): chạm một bài trong kết quả tìm kiếm là cả danh sách thành hàng đợi, hết bài tự chuyển bài kế tiếp.
- Nút "bài trước": đang phát quá 3 giây thì tua về đầu bài, chưa tới 3 giây thì về bài trước thật.

## Thêm một nguồn nhạc mới

1. Tạo file mới trong `Services/`, ví dụ `SoundCloudService.swift`, viết một struct tuân theo protocol `MusicService` (chỉ cần 2 hàm: `search` và `streamURL(for:)`), map kết quả về model `Track`.
2. Đăng ký vào `ServiceRegistry.all` trong `MusicService.swift`.
3. Xong. Player, tìm kiếm và lời bài hát dùng lại nguyên vẹn.

Token đăng nhập của người dùng (nếu nguồn cần đăng nhập) nên lưu bằng **Keychain** của iOS, không lưu trong UserDefaults và tuyệt đối không lưu mật khẩu thô.

## Giới hạn của bản mẫu

- Chỉ phát preview 30 giây của Deezer (xem mục Deezer ở trên).
- Chưa có: tải offline, playlist cá nhân, đồng bộ tài khoản, tìm kiếm gộp nhiều nguồn cùng lúc. Đây là các bước tiếp theo tự nhiên sau khi bản mẫu chạy được.
- Ảnh bìa ở màn hình khóa tải trực tiếp bằng URLSession cho gọn; app thật nên thêm cache ảnh.
