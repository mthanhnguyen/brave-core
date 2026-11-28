# Kat Windows MVP

`launcher/KatLauncher.cs` là bộ chọn profile native Windows, biên dịch bằng
.NET Framework có sẵn trên Windows 11. Launcher yêu cầu engine tự build nằm
trong `Application/brave.exe` cạnh `Kat.exe`; nó không tìm hay dùng Brave đã cài.

Danh mục lưu ở `%LOCALAPPDATA%/Kat/profiles.json`, mỗi profile dùng UUID và một
user-data-dir dưới `%LOCALAPPDATA%/Kat/Profiles/`. Tên hiển thị không trở thành
đường dẫn. Launcher từ chối junction/symlink trong chuỗi thư mục profile.
Không có chức năng sao chép/xóa profile trong bản đầu.

Kiểm tra `--self-test <qa-parent>` tạo thư mục QA riêng và kiểm tra quản lý
đường dẫn, lưu tên tiếng Việt, lưu UUID và từ chối path traversal. Nó không
kiểm tra sandbox, cookie hay cách ly của engine Chromium.

Xem [chiến lược](../docs/private_windows_mvp.md) cho các điều kiện kiểm tra
browser và bản đóng gói. Launcher chạy được chưa đồng nghĩa Kat build xong.

Script tái tạo công cụ/launcher/build nằm trong `scripts/`. Chạy từ workspace
cha `brave-private`, đúng cấu trúc `src/brave`. `verify-browser.mjs` yêu cầu một
bundle có engine; nó tạo profile QA riêng và kiểm tra cookie, localStorage,
IndexedDB, Cache Storage qua các lần restart. Không dùng script này để mở
profile cá nhân và không coi kết quả là kiểm toán ẩn danh.
