# Cấu hình Native Platform cho Chạy Nền Audio

Sau khi chạy `flutter create . --platforms=ios,android`, hãy áp dụng 2 cấu hình dưới đây để app có thể đọc sách khi tắt màn hình và hiện nút điều khiển trên màn hình khóa.

---

## 1. iOS (`ios/Runner/Info.plist`)

Thêm khối sau vào bên trong `<dict>...</dict>`:

```xml
<key>UIBackgroundModes</key>
<array>
  <string>audio</string>
</array>
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsArbitraryLoads</key>
  <true/>
</dict>
```

---

## 2. Android (`android/app/src/main/AndroidManifest.xml`)

### a) Thêm quyền (permissions) trước thẻ `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.WAKE_LOCK"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
```

### b) Đổi `android:name` của `<activity>` chính thành `AudioServiceActivity`:
```xml
<activity
    android:name="com.ryanheise.audioservice.AudioServiceActivity"
    android:exported="true"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
    android:hardwareAccelerated="true"
    android:windowSoftInputMode="adjustResize">
```

### c) Thêm `<service>` và `<receiver>` vào bên trong `<application>`:
```xml
<service
    android:name="com.ryanheise.audioservice.AudioService"
    android:foregroundServiceType="mediaPlayback"
    android:exported="true">
    <intent-filter>
        <action android:name="android.media.browse.MediaBrowserService" />
    </intent-filter>
</service>

<receiver
    android:name="com.ryanheise.audioservice.MediaButtonReceiver"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.MEDIA_BUTTON" />
    </intent-filter>
</receiver>
```

---

## 3. Cấu hình Nhận Link Web từ Trình duyệt (Phase 2 — Share Intent)

### a) Android (`android/app/src/main/AndroidManifest.xml`)
Thêm `intent-filter` sau vào bên trong `<activity>` chính để Chrome/Edge hiện **VoxReader** trong menu Chia sẻ:

```xml
<intent-filter>
    <action android:name="android.intent.action.SEND" />
    <category android:name="android.intent.category.DEFAULT" />
    <data android:mimeType="text/plain" />
</intent-filter>
```

### b) iOS (Share Extension trong Xcode)
1. Mở `ios/Runner.xcworkspace` bằng Xcode.
2. Vào **File → New → Target → Share Extension**, đặt tên `Share Extension` (bundle id: `com.voxreader.voxreader.ShareExtension`).
3. Bật **App Groups** (ví dụ `group.com.voxreader.shared`) cho cả 2 target `Runner` và `Share Extension`.
4. Cấu hình theo hướng dẫn của package `receive_sharing_intent` để đẩy URL chia sẻ về `ShareIntentService` trong app chính.

---

## 4. Cấu hình Google Drive & Google Sign-In (Phase 3)

### a) Google Cloud Console
1. Tạo Project trên [Google Cloud Console](https://console.cloud.google.com/).
2. Bật **Google Drive API** trong mục *APIs & Services → Library*.
3. Cấu hình **OAuth Consent Screen** và thêm tài khoản test của bạn vào danh sách *Test users*.
4. Tạo 2 OAuth Client IDs:
   * **Android:** nhập package name `com.voxreader.voxreader` và SHA-1 debug keystore (`keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey`).
   * **iOS:** nhập Bundle ID `com.voxreader.voxreader`, sau đó tải file `GoogleService-Info.plist` (hoặc lấy `REVERSED_CLIENT_ID`).

### b) iOS (`ios/Runner/Info.plist`)
Thêm `CFBundleURLTypes` với `REVERSED_CLIENT_ID` từ Google Cloud Console:
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>com.googleusercontent.apps.YOUR_IOS_CLIENT_ID</string>
    </array>
  </dict>
</array>
```
*(Lưu ý khi publish rộng rãi lên App Store / Play Store: nên chuyển scope từ `drive.readonly` sang `drive.file` kết hợp Google Picker để không phải qua bước kiểm định Restricted Scope tốn phí của Google).*


