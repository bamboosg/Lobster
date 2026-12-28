# Trang chuỗi ngày trên Google Cloud

- Link công khai: `https://...run.app`, ai mở cũng xem được, không cần tài khoản.
- Link sửa: cùng địa chỉ, thêm `#sua=MÃ`. Ai có link này đều sửa được.

## Deploy

1. Vào https://console.cloud.google.com bằng tài khoản Google cá nhân, tạo dự án mới và bật thanh toán (billing).
2. Mở **Cloud Shell** (biểu tượng `>_` ở góc trên), chọn **Upload** và tải `chuoi-ngay.zip` lên.
3. Chạy, thay `MA_DU_AN` bằng Project ID của bạn:

       unzip -o chuoi-ngay.zip && bash chuoi-ngay/deploy.sh MA_DU_AN

Khi xong, màn hình in ra hai link.

## Việc hay cần

- **Xem lại link sửa:** mã nằm trong file `chuoi-ngay/.edit-key` ở Cloud Shell.
- **Lỡ lộ link sửa:** chạy `rm chuoi-ngay/.edit-key` rồi deploy lại. Link cũ hết tác dụng.
- **Xóa trang:** `gcloud run services delete chuoi-ngay --region asia-southeast1 --project MA_DU_AN`. Dữ liệu trong Firestore vẫn còn; muốn xóa hẳn thì xóa cả dự án.

## Người xem thấy gì

Hai con số, kỷ lục và lịch, gồm cả ngày lỡ. Ghi chú không được gửi tới người xem.

## Tự deploy

Repo này tự deploy bằng GitHub Actions (`.github/workflows/deploy.yml`) mỗi khi `main` thay đổi,
vào dự án Google Cloud `project-8eee914b-7dc8-436e-9ed`, dịch vụ `chuoi-ngay` ở `asia-southeast1`.
Mã sửa lưu trong Secret Manager (`chuoi-ngay-edit-key`), không nằm trong repo.
