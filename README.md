<div align="center">

# 🎧 VoxReader

**Ứng dụng đọc sách, tài liệu & bài báo Web bằng giọng nói AI Tiếng Việt — 100% Offline trên điện thoại**

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20Android-1565C0?style=for-the-badge&logo=apple&logoColor=white)]()
[![ONNX Runtime](https://img.shields.io/badge/AI%20TTS-VieNeu%20v3%20Nano%20(ONNX)-1E88E5?style=for-the-badge)]()
[![Offline First](https://img.shields.io/badge/Mode-100%25%20Offline-0D47A1?style=for-the-badge)]()

<br />

<img src="docs/app_showcase.jpg" alt="VoxReader UI Showcase" width="100%" />

</div>

---

## ✨ Điểm nổi bật

**VoxReader** được thiết kế theo phong cách **Xanh Dương – Trắng** tối giản, hiện đại, biến mọi cuốn sách, file PDF, ảnh chụp trang sách hay bài báo Web thành sách nói chất lượng cao bằng **11 giọng AI tiếng Việt VieNeu** chạy trực tiếp trên chip điện thoại — **không cần mạng sau lần tải đầu tiên, 0đ chi phí máy chủ**.

---

## 🚀 Tính năng chính

| Nhóm tính năng | Mô tả chi tiết |
| :--- | :--- |
| 🎙️ **11 Giọng Việt AI Offline (VieNeu)** | Tự động tải 1 lần từ **Cloudflare R2 CDN** (~269 MB) ngay khi mở app lần đầu, sau đó chạy 100% offline qua `flutter_onnxruntime`. Gồm 11 giọng: *Mai Anh, Trúc Ly, Ái Hân, Mỹ Duyên, Đức Trí, Hữu Quân, Xuân Tiên, Anh Khôi, Minh Quân, Mạnh Dũng, Adam*. |
| 📚 **Tủ sách & Danh mục thông minh** | Thẻ Hero **"Tiếp tục nghe"**, tìm kiếm tức thì theo tên sách/tác giả, lọc theo 7 danh mục (*Tài liệu, Kinh doanh, Công nghệ, Tâm lý & Kỹ năng, Văn học, Học ngoại ngữ, Báo & Web*), chuyển đổi Lưới bìa nghệ thuật 2 cột / Danh sách. |
| 🗂️ **Bộ sưu tập (Collections)** | Tạo không giới hạn bộ sưu tập riêng (tùy chọn tên, mô tả, biểu tượng, sắc độ xanh dương) như *Yêu thích*, *Nghe trước khi ngủ*... và gom sách linh hoạt. |
| 📥 **Nhập đa nguồn & OCR Offline** | Hỗ trợ **EPUB, PDF (text & PDF scan ảnh tự động OCR), TXT, ảnh chụp trang sách (JPG/PNG)**, dán **URL bài báo Web** (tự lọc quảng cáo & menu), và nhận link trực tiếp qua **Share Sheet** từ Chrome/Safari. |
| ⏯️ **Trình phát Audio chuyên sâu** | Tự động **đệm trước 2 câu (pre-synthesis)** chống khựng, highlight & cuộn theo câu đang đọc, chỉnh tốc độ **`0.5x – 3.0x`** giữ nguyên cao độ, phát chạy nền màn hình khóa (`audio_service`), **Hẹn giờ tắt (Sleep Timer)**. |
| 🖍️ **Highlight, Bookmark & Note** | Đánh dấu nhanh câu đang nghe chỉ với 1 chạm (hands-free), nhấn giữ câu để chọn 4 màu highlight & viết ghi chú, quản lý tập trung và **Xuất / Chia sẻ toàn bộ ghi chú sang Markdown**. |
| 🌐 **Dịch Offline & Song ngữ** | Tích hợp **Google ML Kit On-Device Translation** chạy offline: dịch nhanh từng câu, bật **Chế độ Song ngữ** hiển thị bản dịch ngay dưới câu gốc, và tùy chọn **đọc bằng giọng bản dịch**. |

---

## 🖼️ Bộ bìa minh họa Xanh Dương – Trắng tích hợp sẵn

<div align="center">
  <img src="assets/images/cover_ocean_wave.jpg" width="22%" alt="Ocean Wave Cover" />
  <img src="assets/images/cover_tech_mind.jpg" width="22%" alt="Tech Mind Cover" />
  <img src="assets/images/cover_night_calm.jpg" width="22%" alt="Night Calm Cover" />
  <img src="assets/images/empty_library.jpg" width="22%" alt="Empty Library Illustration" />
</div>

---

## 🏗️ Kiến trúc hệ thống

```mermaid
flowchart LR
    A["EPUB / PDF / TXT / Ảnh OCR"] --> D["Unified Document Engine"]
    B["Web URL / Share Sheet"] --> D
    D --> E[("SQLite v3 Local DB<br/>Books • Categories • Collections • Notes")]
    E --> F["VieNeu G2P<br/>(17,646 âm tiết Việt)"]
    F --> G["VieNeu-TTS v3 Nano<br/>(4 ONNX Graphs on Device)"]
    G --> H["just_audio + audio_service<br/>(0.5x–3.0x • Background • Sleep Timer)"]
    E --> I["ML Kit Offline Translation<br/>(Song ngữ & Dịch nhanh)"]
```

---

## 🛠️ Công nghệ sử dụng

* **UI & State:** Flutter (Material 3, Blue & White Editorial Theme), `flutter_riverpod`
* **On-Device AI TTS:** `flutter_onnxruntime` (VieNeu-TTS v3 Nano 24 kHz + từ điển phát âm 17.646 âm tiết `sea_g2p`)
* **Model Distribution:** Cloudflare R2 CDN (miễn phí egress) + tự động fallback HuggingFace
* **Audio Playback:** `just_audio`, `audio_service`, `audio_session`
* **Database:** `sqflite` (v3: documents, chapters, sentences, annotations, translations, collections)
* **Parsing & ML:** `archive` + `xml` (EPUB), `syncfusion_flutter_pdf` + `pdfx` + `google_mlkit_text_recognition` (PDF & OCR), `html` (Web Readability), `google_mlkit_translation` (Dịch offline)

---

## ⚡ Hướng dẫn chạy dự án

### 1. Yêu cầu môi trường
* Flutter SDK `>= 3.5.0`
* Xcode & CocoaPods (cho iOS) hoặc Android Studio (cho Android)

### 2. Cài đặt & chạy thử
```bash
git clone https://github.com/nguyentatkiem/voxreader.git
cd voxreader
flutter pub get

# Chạy toàn bộ unit test
flutter test

# Chạy trên thiết bị thật (khuyên dùng --release cho iPhone để rút cáp dùng độc lập)
flutter run --release
```

### 3. Cấu hình chạy nền & Share Extension
Xem chi tiết cấu hình `Info.plist` (iOS) và `AndroidManifest.xml` (Android) tại [docs/platform_setup.md](docs/platform_setup.md).
