# Kat — nhận diện browser

Anh Thành chọn tên **Kat** ngày 28/11/2026.

## Nhận diện hiện hành

Ngày 29/11/2026 anh Thành chọn hướng số 5: mặt mèo nét đậm, màu đỏ san hô.
Các bản mèo tím bên dưới được giữ để đối chiếu lịch sử, không còn là hướng
nhận diện hiện hành.

- Icon: [mèo san hô](../resources/kat/kat-icon-coral-v1.png), má/mõm và lòng
  tai màu kem sáng, ba râu mỗi bên. Giữ dáng đầu hơi nghiêng và mắt lệch vui.
- Màu chính `#FF4B3E`, màu kem `#FFF1DF`; các vai trò màu lưu tại
  [kat-brand.json](../resources/kat/kat-brand.json).
- Wordmark cùng hình học nét tròn/hơi nghiêng, màu san hô cho nền sáng và
  san hô nhạt cho nền tối. Không phụ thuộc font cài trên máy.
- Bản duyệt đã đổi màu nhấn sang san hô; màu nhận diện từng hồ sơ vẫn độc
  lập với màu thương hiệu. Căn giữa nhóm logo, tìm kiếm và lối tắt được giữ.

Script export đọc icon từ `kat-brand.json`, giữ tỉ lệ ảnh và căn giữa trong
khung vuông để không kéo méo ảnh nguồn. Launcher QA và các tài nguyên icon
Windows đã cập nhật; engine và gói browser cũ chưa được build lại.

Hướng này được tạo/chỉnh bằng ImageGen; prompt lưu tại
[kat-coral-prompts.json](../resources/kat/kat-coral-prompts.json).

## Lịch sử định hướng ban đầu

Biểu tượng mèo cách điệu với tai rõ, hình khối gọn, nét tự tin và thân thiện.
Độ rõ khi thu nhỏ ưu tiên hơn chi tiết trang trí. Tham khảo mức độ hoàn thiện
của các biểu tượng browser động vật; thiết kế một nhận diện riêng cho Kat.
Không dùng chữ trong icon, không cần nền vuông, tránh râu/nét quá mảnh.
Anh Thành đã chốt icon tím chỉnh từ bản gốc ngày 29/11/2026.

## Bàn giao và kiểm tra ban đầu

Concept đầu được tạo bằng công cụ ImageGen tích hợp, nền trong suốt.
Đã lưu [PNG concept v1](../resources/kat/kat-icon-concept-v1.png)
và [prompt](../resources/kat/kat-icon-concept-v1.prompt.txt).
Concept có màu tím, khuôn mặt mèo sáng và thân cong tạo hình khối gọn.
Kiểm tra alpha, hình trên nền sáng/tối và độ rõ tại 16/24/32/48/256 px.
Đã tạo ICO đa kích thước 16/24/32/48/64/128/256 px, nhúng vào launcher Kat.exe
và thay các icon Windows/product logo tương ứng trong source Brave.
Ngày 29/11/2026 đã xem launcher và browser từ bundle Windows chạy độc lập.
Icon mèo được nhúng vào launcher và engine. Cửa sổ `Example Domain - Kat`,
`Settings - Kat`, menu `Kat` và nhãn `Make Kat the default browser` đã được
quan sát. Bản build tương ứng commit `c7775617b162f6949fb749b525549a47676c1a03`.
Một số tên tính năng/dịch vụ và chuỗi phụ của Brave vẫn được giữ; chưa coi
đây là bản đã thay toàn bộ thương hiệu hoặc có bộ cài/kênh cập nhật riêng.

Khi tích hợp, kiểm kê icon executable, taskbar, shortcut, bộ cài, trang About,
tên ứng dụng, AppUserModelID, registry và update channel. Giữ nguyên các ghi
nhận bản quyền/giấy phép của thành phần upstream.

## Icon đã chốt ngày 29/11/2026

Dùng [icon chỉnh từ bản gốc](../resources/kat/kat-icon-refined-v2.png),
giữ dáng cuộn và màu tím; mặt bầu, mõm ngắn và có nét râu mèo rõ hơn.
Các phương án thay hẳn bằng đầu mèo rời không được chọn.
[Prompt chỉnh sửa](../resources/kat/kat-icon-refined-v2.prompt.txt) lưu cùng nguồn.

`kat/scripts/Export-KatIcons.ps1` xuất ICO 16/24/32/48/64/128/256 px và PNG
cho main/development, gồm các tài nguyên 100/200% dùng trong browser.
`Build-KatLauncher.ps1` gọi script này để tránh tạo lại icon từ concept cũ.
Giữ bản PNG gốc để đối chiếu; không sửa lại bộ nhận diện thành một mascot khác.

Bản duyệt dùng icon 80 px ở màn chọn hồ sơ và 96 px tại tab mới trên desktop.
Tài nguyên source và launcher QA đã cập nhật; engine/bundle đã bàn giao trước
đó chưa build lại, vẫn là bản cũ. Đây chưa phải xác nhận icon mới đã xuất hiện
trong engine native; phải xem GUI lại sau build.

## Các bản thử trước khi chọn hướng số 5

Theo yêu cầu tiếp theo của anh Thành, [icon v3](../resources/kat/kat-icon-round-v3.png)
giữ mặt mèo/màu tím nhưng làm thân tròn và nối đuôi liền sườn phải, đóng khe
trong suốt giữa thân và đuôi. Script export từng dùng v3 để xem trước; bản v2
đã chốt trước đó vẫn được giữ. Các hướng này đã được thay bằng mèo san hô.

Wordmark mới được vẽ thành nét vector tròn, hơi nghiêng, có
[bản sáng](../resources/kat/kat-wordmark.svg) và
[bản tối](../resources/kat/kat-wordmark-dark.svg). Cùng một hình học, không phụ
thuộc font cài trên máy. Hình học này được giữ trong bản duyệt hiện hành;
màu đã đổi từ tím sang san hô theo yêu cầu khi chọn hướng số 5.

Bản duyệt đã căn giữa nhóm logo/tìm kiếm/lối tắt trong vùng tab mới.
Kiểm tra tái hiện bản cũ lệch lên 44 px; bản mới qua kiểm tra căn giữa ở
desktop, 736 px, 320 px và chế độ tối. Engine đã bàn giao chưa thay đổi.
