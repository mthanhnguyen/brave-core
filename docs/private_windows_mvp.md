# Kat — chiến lược thử nghiệm browser riêng tư trên Windows

Ngày bắt đầu: 28/11/2026. Chủ dự án: anh Thành.

Tên sản phẩm: **Kat** (anh Thành chốt ngày 28/11/2026).
Biểu tượng: mèo cách điệu, đường nét rõ ở kích thước taskbar;
xây dựng nhận diện riêng. Xem [định hướng nhận diện](kat_brand.md).
Tên thư mục và repo hiện giữ nguyên trong giai đoạn dựng baseline.

## Mục tiêu và phạm vi

Làm bản Windows x64 dựa trên Brave Core: giữ Shields và sandbox,
giảm các tính năng ngoài nhu cầu, tách dữ liệu giữa các profile.
Ưu tiên khả năng cập nhật bảo mật trước việc đổi giao diện.

Bản đầu phục vụ thử nghiệm nội bộ. Mục tiêu riêng tư là hạn chế tracker,
giảm fingerprint và tránh lẫn dữ liệu khi dùng nhiều tài khoản.
Profile riêng không bảo vệ khỏi phần mềm độc hại chạy cùng tài khoản Windows,
không đổi IP và không ngăn website liên hệ các tài khoản mà người dùng đăng nhập.

## Các quyết định ban đầu

| Quyết định | Lý do | Khi xem xét lại |
| --- | --- | --- |
| Ghim Brave stable theo tag và commit | Tránh thay đổi ngoài kiểm soát | Mỗi lần nâng stable hoặc có bản vá bảo mật |
| Windows x64 trước | Tập trung kiểm chứng một nền tảng | Sau khi MVP và cập nhật đạt kiểm tra |
| Một user-data-dir riêng cho mỗi profile | Tách cả dữ liệu profile lẫn Local State giữa các phiên | Khi cần tích hợp giao diện quản lý sâu hơn |
| Giữ patch ít và tận dụng GN args | Giảm xung đột khi nâng Chromium/Brave | Nếu GN args không đủ đáp ứng |
| Dựng baseline trước khi tắt tính năng | Có bản đối chứng để truy lỗi | Luôn áp dụng |
| Cài Node riêng cho dự án | Không ảnh hưởng dự án khác đang dùng Node 24 | Khi môi trường build được chuyển sang máy chuyên dụng |

Không dùng cờ tắt sandbox, tắt kiểm tra chứng chỉ hay mở cổng remote debugging
trong luồng sử dụng thông thường. Không đặt mật khẩu/token trong tham số lệnh.

## Chặng 0: nguồn và môi trường

Đầu ra: fork, nhánh thử nghiệm, manifest upstream và bảng thiếu công cụ.
Đọc hướng dẫn trong source đã ghim; wiki nhánh mới chỉ làm tham khảo.

Kết quả kiểm tra ban đầu:

- Fork: <https://github.com/mthanhnguyen/brave-core>.
- Nhánh local: `private/windows-mvp`.
- Brave `v1.100.59`, commit `80c75da68097f674d782368eae87463b89d1720e`.
- Chromium trong `package.json`: `158.0.8127.92`.
- Windows 11 Pro, i5-14600KF, 14 nhân/20 luồng, RAM khoảng 31,8 GB.
- Trước checkout: ổ F trống khoảng 190,5 GB; ổ C khoảng 34 GB.
- Git 2.55 đã có. Node hiện tại 24.14.1 không đạt yêu cầu source.
- Source yêu cầu Node >=26.13.1 và <27, pnpm >=11.28.11.
- Đã chuẩn bị Node portable 26.13.1 và pnpm 11.28.11 trong `.tools`
  ở workspace cha; kiểm tra SHA256 Node theo bản công bố chính thức và chạy
  xác nhận cả hai phiên bản. Node toàn máy giữ nguyên 24.14.1.
- Máy có VS2022 17.14; chưa thấy VS2026 qua vswhere.
- SDK Include hiện thấy 10.0.26100.0; chưa thấy bản yêu cầu 10.0.28000.2270.
- Truy vấn VS có cả VC Tools x64/x86 và ATL/MFC không trả về instance phù hợp.

Tài liệu Chromium đúng tag yêu cầu VS2026 >=18.0, C++ desktop + ATL/MFC,
SDK 10.0.28000.2270 và Debugging Tools >=10.0.26100.3323.
Wiki Brave còn nhắc VS2022; ưu tiên tài liệu Chromium đúng tag cho phần này.
Phiên bản Debugging Tools thực tế chưa xác nhận.

Chiến lược tài nguyên: build component x64, giới hạn song song phù hợp RAM,
giữ một cấu hình build trước. Kiểm tra pagefile và dung lượng lại trước init.
Tài liệu Chromium nêu tối thiểu 100 GB; 190 GB chưa đủ để cam kết build thành công.
Mốc 300 GB là ngân sách có dư địa cho phát triển, không phải điều kiện bắt buộc
hay số đo của Kat. Với khoảng 188 GB còn lại sau chuẩn bị source/công cụ,
có thể đánh giá thử một cấu hình gọn sau khi bổ sung VS/SDK: giảm symbol level
(đổi lại mất một phần khả năng debug), chỉ build browser và các test mục tiêu,
giữ một thư mục output, chọn cách sync hạn chế lịch sử nếu công cụ Brave hỗ trợ.
Component build giúp giảm thời gian link lặp lại, không bảo đảm ít dung lượng hơn.
Đo source/dependencies, toolchain, output và cache qua từng chặng trước khi
quyết định cần thêm ổ. Giữ dự phòng cho hệ thống và dừng tác vụ mới khi phần
trống không đủ ngân sách còn lại; không tự xóa cache/output hay dữ liệu khác.

Điều kiện qua chặng: đúng Node/pnpm, VS/SDK, dung lượng và đường dẫn build.
Chưa chạy init Chromium khi preflight chưa đạt.

## Chặng 1: build gốc có thể lặp lại

1. Dùng Node portable 26.13.1 và pnpm ghim 11.28.11 riêng cho dự án.
2. Cài bộ công cụ VS2026/SDK còn thiếu, kiểm tra lại VC Tools và ATL/MFC.
3. Tải dependencies bằng lockfile; chạy init theo script của source đã ghim.
4. Build component x64 mặc định trước; ghi lệnh, GN args, log và thời gian.
5. Chạy bằng thư mục dữ liệu thử nghiệm mới, xác nhận mở web HTTPS,
   tải file, khởi động lại và Shields hoạt động.

Lệnh upstream để đối chiếu trong `src/brave`: `pnpm run init`,
`pnpm run build Component`, `pnpm start Component`.
Phải xem help của phiên bản đã cài trước khi thêm các tham số khác.

Điều kiện qua chặng: có binary tự build chạy được và log tái hiện.
Không coi build qua là xác nhận bảo mật hay đủ điều kiện phân phối.

## Chặng 2: tách profile

Thiết kế đầu: một executable dùng chung, một thư mục user-data-dir riêng
cho từng UUID profile. Danh mục profile chỉ lưu UUID, tên hiển thị và màu;
không lưu credential website. Tên do người dùng đặt không trở thành đường dẫn.

Lưu dữ liệu dưới `%LOCALAPPDATA%` của sản phẩm sau khi định danh được chốt.
Trong thử nghiệm dùng thư mục QA riêng, không đọc/ghi profile Brave cá nhân.
Mỗi lần mở phải kiểm tra đường dẫn thực nằm trong vùng quản lý; chống path
traversal, junction và nhầm profile khi process đã chạy. Không mở hai process
ghi cùng một user-data-dir. Không sao chép cookie hay extension giữa profile.

Đầu tiên làm launcher quản lý profile; tích hợp giao diện trong browser sau
khi mô hình cách ly đã được kiểm chứng. Đổi màu/tên giúp tránh thao tác nhầm.
Xóa profile yêu cầu đóng đúng process, xác nhận đúng profile và kiểm tra đường
dẫn trước khi xóa. Không cung cấp chức năng xóa rộng cả thư mục gốc.

Điều kiện qua chặng: hai profile chạy đồng thời, giữ đăng nhập riêng sau
khởi động lại và toàn bộ kiểm tra cách ly bên dưới đạt.

## Chặng 3: tối giản có kiểm soát

Giữ Shields, bảo vệ fingerprint, HTTPS, sandbox, site isolation và kiểm tra TLS.
Đánh giá Safe Browsing riêng: xác nhận key/endpoint, điều khoản sử dụng và
request thực tế; không tắt âm thầm để đạt chỉ tiêu ít kết nối nền.

Các GN args đã tìm thấy trong source để thử lần lượt sau baseline:

| Nhóm | GN arg dự kiến |
| --- | --- |
| Rewards | `enable_brave_rewards=false` |
| Wallet | `enable_brave_wallet=false` |
| News | `enable_brave_news=false` |
| AI Chat | `enable_ai_chat=false` |
| VPN | `enable_brave_vpn_v1=false`, `enable_brave_vpn_v2=false` |

Thử từng nhóm, chạy GN và build lại, xác nhận UI cùng request nền.
Sự tồn tại của flag chưa chứng minh tổ hợp các flag build thành công.
Không đổi cờ `is_brave_origin_branded` để tận dụng thương hiệu sản phẩm khác.
Sync tạm nằm ngoài phạm vi MVP; vẫn phải kiểm tra không tự kết nối.
Không tự ghép danh sách feature flag Chromium chưa kiểm chứng.

## Chặng 4: kiểm tra riêng tư và tương thích

Lưu bằng chứng theo phiên bản, cấu hình và mã kiểm tra. Chỉ dùng tài khoản QA.

| Mã | Kiểm tra | Điều kiện đạt |
| --- | --- | --- |
| P01 | Đăng nhập A, mở cùng site ở B | B không mang phiên A |
| P02 | Cookie, localStorage, IndexedDB, Cache Storage, service worker | Dữ liệu A không đọc được từ B |
| P03 | History, bookmark, mật khẩu, extension và quyền site | Độc lập giữa A/B |
| P04 | HTTP cache và trạng thái mạng | Server kiểm thử không thấy cache/state A dùng lại ở B |
| P05 | Đóng/mở lại cả hai profile | Không đổi hoặc trộn dữ liệu |
| P06 | Xóa A bằng luồng quản lý | B nguyên vẹn; đường dẫn ngoài vùng quản lý bị từ chối |
| P07 | Cùng profile mở hai lần và crash/restart | Không ghi đồng thời sai hoặc làm hỏng dữ liệu |
| N01 | Browser rảnh, tab mới, search suggestion, cập nhật filter | Mỗi kết nối nền có mục đích và quyết định giữ/tắt |
| N02 | Tracker kiểm thử có request được quan sát | Tracker mục tiêu bị chặn; ngoại lệ chỉ đúng site/profile |
| N03 | Fingerprint giữa phiên/site/profile | Ghi kết quả từng API; không kết luận ẩn danh từ một điểm số |
| C01 | Đăng nhập, CAPTCHA, WebRTC, tải file, thanh toán thử | Có kết quả và lỗi/ngoại lệ được ghi lại |

Kiểm tra thêm DNS, DoH, WebRTC và proxy ở góc độ rò rỉ thông tin.
Chỉ quảng bá tính năng đã có bằng chứng. Không lấy số tracker trên UI làm
bằng chứng duy nhất. Thư mục Downloads/chung, clipboard và IP là tài nguyên
Windows/mạng có thể dùng chung, cần thể hiện đúng giới hạn cho người dùng.

## Chặng 5: chứng minh khả năng duy trì và đóng gói

Trước khi phân phối, nâng thử lên một bản stable mới và chạy lại P01–P07,
N01–N03, C01. Ghi thời gian rebase, số xung đột và thay đổi GN args.
Nếu cập nhật quá tốn công, giảm patch hoặc thu hẹp tính năng trước phát hành.

Dùng tên/logo, app ID, install path và kênh cập nhật của sản phẩm riêng.
Tên hiển thị mục tiêu là Kat. App ID, bộ cài và mọi vị trí branding cần được
kiểm kê trước khi sửa; concept logo chưa đồng nghĩa đã tích hợp vào executable.
Giữ ghi nhận MPL và giấy phép thành phần bên thứ ba; cung cấp source tương ứng
cho người nhận binary theo giấy phép. Không tái sử dụng key dịch vụ Brave.
Tạo quy trình build/ký mã/phát hành, kiểm tra tính toàn vẹn bản cập nhật và
chính sách rollback tương thích dữ liệu. Không rollback binary trên profile
đã nâng cấp nếu chưa kiểm chứng tương thích.

Mục tiêu vận hành đề xuất: theo dõi bản vá mỗi ngày làm việc, đánh giá bản vá
nghiêm trọng trong 24 giờ; đây là mục tiêu cần đo thực tế, chưa phải cam kết.
MVP không có auto-update chỉ dùng QA có thời hạn, không bàn giao như browser
dùng hằng ngày khi chưa có quy trình cập nhật.

## Trạng thái và bước kế tiếp

Anh Thành đã cho phép build trên F của máy hiện tại, kiểm tra bản đóng gói
chạy độc lập rồi dọn phần trung gian. Không cần hỏi lại quyền dọn các output
của Kat sau khi xác nhận bản bàn giao hoạt động; phải kiểm tra đường dẫn thực,
giữ source/config/bản bàn giao và mọi profile của người dùng.

Đã cài VS2026 Build Tools 18.12 trên F, SDK và Debugging Tools 10.0.28000.2270.
Developer Mode đã bật để tạo symlink; không bật remote debugging/Device Portal.
Installer trả về thành công, không yêu cầu reboot. Node toàn máy không đổi.

Đã đồng bộ Chromium hạn chế lịch sử và áp patch. Thêm thuộc tính LF cho
`patches/.repositories.cfg` để tránh lỗi parser khi máy dùng Git autocrlf.
Hooks đã hoàn tất. Cấu hình gốc sinh được đồ thị build và bắt đầu compile;
chuyển sang cấu hình Kat tối giản, tận dụng cache để tránh dựng trọn hai bản.
Ngày 29/11/2026 đã build thành công bản Kat Windows x64 tối giản từ commit
`c7775617b162f6949fb749b525549a47676c1a03`, engine `158.1.100.0`, launcher
`0.1.0-preview`. Tên cửa sổ, menu ứng dụng, nhãn trình duyệt mặc định và icon
mèo đã được kiểm tra trên giao diện Windows của bản đóng gói.

Kết quả đã có bằng chứng:

- 7 kiểm tra launcher và 84 kiểm tra native Windows installer/identity đạt.
- 8 lượt kiểm tra browser thật xác nhận cookie, localStorage, IndexedDB,
  Cache Storage và đăng ký service worker tách riêng giữa hai user-data-dir,
  giữ dữ liệu sau khởi động lại và khi hai profile chạy đồng thời.
- Toàn bộ `src`, gồm output build, đã tạm ẩn trong lúc kiểm tra bundle với
  PATH tối giản. Launcher mở đúng engine trong bundle; HTTPS, Settings và
  panel Shields mở được, Shields hiển thị bật. Source đã khôi phục sau kiểm tra.
- Sau khi dọn output và cache build, chạy lại 8 lượt kiểm tra profile đạt.

Bằng chứng nằm trong `logs` của workspace và `standalone-verification.json`
trong bundle. Không suy ra hiệu quả chặn tracker, khả năng chống fingerprint
hay ẩn danh từ việc panel Shields mở được. Chưa hoàn tất các mục kiểm tra
history/bookmark/password/extension, lưu lượng nền, DNS/WebRTC và tương thích
website trong bảng chặng 4. Bản preview chưa ký mã, chưa có tự động cập nhật;
một số tên tính năng/dịch vụ upstream vẫn còn trong giao diện.

Đã dọn `src/out/Kat`, crashreports, `src/brave/node_modules` và cache/temp
riêng của dự án, thu hồi khoảng 16,8 GiB theo chênh lệch dung lượng ổ F.
Giữ source/Git, log, profile, VS/SDK và Node/pnpm riêng. Build lần sau cần
cài lại dependencies từ lockfile và tạo lại output. Bundle cuối nằm ngoài
workspace tại `outputs/kat-windows-2026-11-29/Kat`; mở `Kat.exe` và giữ thư mục
`Application` bên cạnh. Dữ liệu người dùng nằm ở `%LOCALAPPDATA%\Kat`.

Chặng tiếp theo: kiểm tra lưu lượng nền và tracker có quan sát request,
hoàn tất ma trận profile, rồi thử nâng upstream trước khi triển khai cập nhật
được ký. Không coi bản preview này là hoàn tất chiến lược bảo mật dài hạn.

Dùng một thư mục output `src/out/Kat`, ưu tiên cấu hình Static không có debug
symbols/LTO để đóng gói portable đơn giản. Giới hạn trực tiếp Siso bằng
`SISO_LIMITS=local=2` và 1 job link trên máy RAM 32 GB đang chia sẻ với các
ứng dụng khác. Tham số `--ninja j` của Brave
không được chuyển thành giới hạn Siso khi remote execution tắt; lượt đầu đã
chạm giới hạn commit memory và compiler OOM, vì vậy phải áp giới hạn qua env.
Runner cho phép chọn 1–8 job, mặc định 2. Khi đã dừng build để đo, hệ thống
vẫn dùng khoảng 29/40 GB commit memory. Các lượt 8, 6 rồi 4 job đã bị bộ giám
sát chủ động dừng khi phần commit còn lại xuống dưới 1,5 GB; đây là dừng
phòng thiếu bộ nhớ, giữ cache để tiếp tục. Chỉ tăng job sau khi đo phần commit
còn trống và đỉnh sử dụng của các file lớn, không chỉ nhìn RAM vật lý.
Giới hạn link vẫn là 1; giữ các ứng dụng khác của người dùng.
Đây là điều chỉnh từ đề xuất component ban đầu, tránh giữ nhiều
bộ DLL/output khi mục tiêu hiện tại là một bản bàn giao độc lập.

Quy trình đóng gói đã dùng danh mục runtime của `chrome.release`, chép sang thư mục
bàn giao riêng trên F; tạm đổi tên toàn bộ `src` (gồm source và output) để
không thể truy cập đường dẫn build cũ, kiểm tra với PATH tối giản cùng
profile QA mới. Chỉ dọn trung gian sau khi kiểm tra này và mở GUI thành công.
QA dùng `puppeteer-core` 25.19.0 đã ghim cùng lockfile trong `kat/qa`, cài bằng
`npm ci --ignore-scripts` tại `.tools/qa` trước khi ẩn source. Công cụ chỉ
điều khiển executable Kat đã đóng gói qua pipe, không tải thêm browser.
Chờ cookie/localStorage/IndexedDB/Cache Storage hoàn tất rồi đóng và mở lại
hai user-data-dir; không thêm cờ bỏ sandbox hoặc bỏ kiểm tra chứng chỉ.
Định danh native cho bản non-official dùng company `Kat`, product path
`Kat-Browser`, app ID `Kat.Browser`; Active Setup/toast/elevator CLSID riêng.
Giữ nguyên IID của giao diện elevator và cơ chế sandbox từ upstream.
Các test Windows installer/profile path được cập nhật cùng định danh này;
build thêm `brave_installer_unittests` để kiểm tra trước đóng gói.
Cấu hình cuối bật `generate_about_credits=true`; gói bàn giao phải chứa
trang ghi nhận thành phần đầy đủ và link source theo đúng commit.
Giữ lại toolchain đã cài, source/lockfile, log kiểm tra và gói Kat; không xóa
VS/SDK bằng cách xóa thư mục vì chúng có đăng ký với Windows Installer.

## Nguồn đối chiếu

- [Source đã ghim](https://github.com/brave/brave-core/tree/v1.100.59).
- [Manifest Node/pnpm/Chromium](https://github.com/brave/brave-core/blob/v1.100.59/package.json).
- [Chromium Windows đúng tag](https://chromium.googlesource.com/chromium/src/+/158.0.8127.92/docs/windows_build_instructions.md).
- [Wiki môi trường Windows](https://github.com/brave/brave-browser/wiki/Windows-Development-Environment).
- [Cấu hình dịch vụ](https://github.com/brave/brave-browser/wiki/Build-configuration).
- [Thư mục dữ liệu Chromium](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/user_data_dir.md).
- [Giấy phép](../LICENSE).
