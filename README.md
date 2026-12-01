# AMAZING RACE — bản nền tảng thử nghiệm
Không dùng cho sự kiện thật trước khi kiểm thử. Không phải Full System hoàn chỉnh.
1. Tạo Supabase project mới. SQL Editor: chạy setup.sql một lần.
2. Authentication > Users: tạo tài khoản email/mật khẩu. Mỗi tài khoản chỉ quản lý sự kiện của chính mình. Tắt đăng ký công khai.
3. Điền Project URL và public anon key (không dùng service_role) vào config.js.
4. Upload các file lên repository GitHub mới; bật Pages nếu điều khoản sử dụng phù hợp. Mở index.html qua HTTPS. Không ghi đè app cũ.
5. Đăng nhập, tạo mẫu, nhập nội dung đầy đủ từng ngôn ngữ, xuất bản, mở link trên thiết bị khác, nhập mã đội, nộp minh chứng, duyệt trong Điều hành, xuất CSV. Không sửa đội/trạm khi đang chơi.
6. Kết thúc rồi xóa minh chứng. Bản hiện tại chỉ xóa tối đa 1000 tệp mỗi lần; kiểm tra Storage sau khi xóa.

Đã có: 9 mẫu (Sài Gòn chỉ có tóm tắt 4 trạm từ bản gốc, 8 mẫu còn lại trống), tạo/nhân bản, cấu hình nền, đội, luật, nội dung VI/EN/ZH, mật thư văn bản, link/QR, nộp một tệp mỗi trạm, duyệt điểm, CSV, lưu Supabase.
Chưa có: Google Drive OAuth, Super Admin và phân quyền trọng tài riêng, tuyến riêng, đồng hồ đếm ngược, offline, nhiều ảnh/trạm, tự động xóa, ZIP, bản dịch đầy đủ, lịch sử minh chứng trên giao diện, bảo vệ chống thử mã liên tục, kiểm thử tải và bảo mật. Không dùng với khách thật trước khi hoàn thiện các mục này. Cần kiểm thử SQL trên Supabase thật; không có kết nối tài khoản trong môi trường tạo file.
