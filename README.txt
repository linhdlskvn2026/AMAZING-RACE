AMAZING RACE V6.0 — DIRECT REFEREE APPROVAL
Nâng cấp từ V5.8 đang hoạt động. Sao lưu dữ liệu trước; thử trên bản sao chương trình.
1. Kết thúc các cuộc đua đang chạy trước khi nâng cấp.
2. Supabase SQL Editor: chạy toàn bộ upgrade-v6.0.sql. Không chạy lại setup.sql.
3. GitHub: thay index.html và app.js; giữ config.js hiện có. Không cập nhật Edge Function referee-admin.
4. Admin > Chỉnh sửa > Thông tin: nhập PIN 4 số mới, lưu/xuất bản. PIN riêng cho từng chương trình, dùng chung các trạm. Không chia sẻ PIN với khách.
5. Trạm & mật thư: nhập đáp án; nhiều đáp án cách nhau bằng |. Có ảnh thử thách dùng chung và tùy chọn bắt buộc minh chứng.
6. Khách: giải đúng mật thư > làm thử thách > chọn ảnh hoặc video (một file/lần) > hoàn thành > đưa máy cho trọng tài > nhập điểm và PIN > duyệt. PIN sai 5 lần khóa 5 phút theo đội. Trọng tài có thể yêu cầu làm lại bằng PIN.
7. Nếu tải lại trang khi chờ duyệt, xem ảnh/video gốc trong thư viện điện thoại; bản xem trước tại chỗ không tồn tại qua tải lại trang. Admin vẫn có thể xem file trên Supabase.
8. Hoàn thành tất cả trạm: tổng điểm, điểm từng trạm, lời cảm ơn và địa điểm tập trung như V5.8.
9. Kiểm thử đáp án sai/đúng, PIN sai/đúng, điểm vượt tối đa, duyệt lặp, chơi tiếp, kết thúc và tải ZIP trước khi dùng thật.
Lưu ý: JavaScript đã kiểm tra cú pháp; SQL và luồng trực tuyến chưa chạy trên Supabase thực tế. Không có chế độ offline. Các tài khoản trọng tài cũ không bị xóa, nhưng quyền duyệt cũ bị giới hạn về Admin sở hữu chương trình.
