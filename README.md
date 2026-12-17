# VoxReader — Complete Offline AI Voice Reader (Phases 1–3)

Ứng dụng đọc sách, tài liệu, bài báo web và Google Drive bằng giọng nói AI tích hợp sẵn ngay trên máy (offline TTS), hỗ trợ điều chỉnh tốc độ (0.5x – 3.0x), chạy nền, ghi chú, dịch song ngữ và OCR.

## Tính năng đầy đủ (Giai đoạn 1 → 3)
- **Tủ sách Local (SQLite v2):** Lưu danh mục tài liệu, chương, từng câu, tự động ghi nhớ vị trí đang nghe, lưu highlight/note và cache bản dịch.
- **Nhập đa nguồn:**
  - **Sách & Tài liệu:** EPUB, PDF (có text & **PDF scan ảnh tự động chuyển sang OCR offline**), TXT và **ảnh chụp trang sách (JPG/PNG)** qua Google ML Kit Text Recognition.
  - **Web URL & Share Extension:** Dán link trực tiếp hoặc bấm **Chia sẻ → VoxReader** từ Chrome/Safari để tự động lọc quảng cáo và đọc ngay.
  - **Google Drive:** Đăng nhập OAuth2, tìm kiếm & tải trực tiếp PDF, EPUB, TXT hoặc tự động export **Google Docs → EPUB** giữ nguyên mục lục.
- **Giọng đọc tự có trong app (Đa tầng Offline):**
  - **OS Native TTS:** Dùng ngay khi mở app (0 MB).
  - **Sherpa-ONNX (Piper VITS):** Giọng AI Tiếng Việt (`vais1000` & bản siêu nhẹ `25hours` ~20 MB) và Tiếng Anh (`lessac`).
  - **Kokoro-82M:** Giọng AI tiếng Anh chất lượng studio chạy 100% offline.
- **Trải nghiệm nghe & đọc nâng cao:**
  - Highlight câu đang phát + tự động cuộn, đệm trước 2 câu, chỉnh tốc độ `0.5x – 3.0x` giữ nguyên cao độ, **Hẹn giờ tắt (Sleep Timer)**.
  - **Highlight, Bookmark & Note:** Đánh dấu nhanh câu đang nghe chỉ với 1 chạm, 4 màu highlight, quản lý & **Export toàn bộ ghi chú sang Markdown**.
  - **Dịch thuật Offline (ML Kit):** Dịch nhanh từng câu, **Chế độ Song ngữ**, và tùy chọn **Đọc bằng giọng bản dịch**.

## Hướng dẫn cài đặt & chạy

### 1. Cài đặt Flutter SDK (macOS)
```bash
brew install --cask flutter
# Kiểm tra môi trường
flutter doctor
```
*(Nếu dùng iOS Simulator, cài thêm CocoaPods: `brew install cocoapods`)*

### 2. Khởi tạo thư mục native `android/` và `ios/`
Vì project hiện chứa phần source Dart & cấu hình mẫu, sau khi cài Flutter bạn chạy lệnh sau ngay trong thư mục `voxreader` để Flutter tự sinh thư mục `android/` và `ios/`:
```bash
cd /Users/nguyenkiem/.gemini/antigravity/scratch/voxreader
flutter create . --org com.voxreader --project-name voxreader --platforms=ios,android
flutter pub get
```

### 3. Cấu hình chạy nền Audio (Bắt buộc)
Xem file mẫu tại `docs/platform_setup.md` để thêm quyền chạy nền vào:
- `ios/Runner/Info.plist` (`UIBackgroundModes: audio`)
- `android/app/src/main/AndroidManifest.xml` (`FOREGROUND_SERVICE`, `WAKE_LOCK`, `AudioService`)

### 4. Chạy ứng dụng & Unit Test
```bash
# Chạy unit test (SentenceSplitter, WebExtractor, WavEncoder)
flutter test

# Chạy app trên Simulator / Thiết bị thật
flutter run
```
