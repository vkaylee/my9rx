# Kế hoạch deploy 9routerx lên Fly.io

Status: Approved — implementation blocked on verified backup gate

## Mục tiêu

Dựng repo deploy riêng. GitHub Actions kiểm tra release stable định kỳ và tự deploy bản mới lên một Fly Machine có volume SQLite.

## Ràng buộc

- Không tạo tài nguyên Fly, repo GitHub, secret hay deploy thật nếu chưa được phép riêng. Không ghi thông tin nhạy cảm vào repo.
- Ưu tiên thử image `scratch` dùng binary release; chỉ chọn sau khi xác minh tương thích. Phương án ít việc hơn: dùng image upstream theo phiên bản và ghim digest.
- Không deploy `latest` không cố định; không chạy nhiều Machine với SQLite độc lập. Backup trước nâng cấp; rollback image không khôi phục dữ liệu.

## Công việc

- [ ] **Xác minh upstream:** kiểm tra release stable thực tế, tên binary, checksum, tag image và commit; xác minh UI đã nhúng, binary static, CA, timezone và yêu cầu ghi file. Nếu không đủ điều kiện cho `scratch`, báo kết quả và xin chọn image upstream hoặc cách khác. Kiểm tra: đối chiếu release, checksum, `file`/`readelf` và smoke test.
- [ ] **Đóng gói:** nếu `scratch` đạt điều kiện, tạo Dockerfile tối thiểu dùng binary đã kiểm checksum, CA certificates, timezone khi cần và UID không đặc quyền; dùng Fly HTTP check thay Docker shell health check. Kiểm tra: build image, `/health`, HTTPS, khởi tạo SQLite và quyền ghi volume.
- [ ] **Cấu hình Fly:** tạo `fly.toml` mẫu với cổng `20128`, volume `/data`, `DATA_DIR=/data`, một Machine và HTTP health check; xác minh bind address, UID và cấu hình thực tế từ image. Không dùng `release_command` cho migration cần volume. Kiểm tra: validate cấu hình và test khởi động cục bộ.
- [ ] **CI release:** tạo `.github/workflows/deploy.yml` với `schedule` và `workflow_dispatch`; lấy GitHub Release stable, xác minh tag và commit, tải đúng asset/checksum, ghim image theo digest. So sánh với trạng thái deploy thành công thực tế trên Fly; nếu không xác định được trạng thái thì dừng an toàn. Dùng concurrency không hủy deploy đang chạy; chỉ ghi nhận phiên bản sau khi health check đạt. Kiểm tra bằng fixture: bản không đổi, bản mới, API lỗi, checksum sai, tag bị di chuyển, deploy lỗi và chạy lại.
- [ ] **Vận hành:** viết hướng dẫn tạo Fly app/volume, secrets `INITIAL_PASSWORD`, `ROUTER_MASTER_KEY`, GitHub `FLY_API_TOKEN`, backup SQLite nhất quán, khôi phục và rollback image; không để bí mật trong shell history hoặc repo. Nêu lịch có thể trễ và bị tắt khi repo public không hoạt động.
- [ ] **Kiểm chứng cuối:** chạy kiểm tra workflow và các fixture, build/smoke test container; ghi rõ kiểm tra nào chưa chạy. Chỉ sau khi được phép riêng, tạo tài nguyên và thử deploy: xác nhận health, dữ liệu tồn tại sau restart, release không đổi không deploy và backup khôi phục được.

## Hoàn thành khi

- Cấu hình và test nằm trong repo deploy riêng; không cần thay đổi upstream.
- Release stable mới hợp lệ được deploy tự động; bản không đổi không deploy; lỗi không đánh dấu thành công.
- Có hướng dẫn backup, khôi phục, rollback và giới hạn một Machine; mọi kiểm chứng thực tế được báo trung thực.
