# 9RouterX trên Fly.io

Repo cấu hình riêng, không sửa upstream. Workflow theo dõi GitHub Release stable mỗi ngày lúc 03:17 UTC hoặc chạy thủ công. Image được chọn theo tag release, kiểm tra OCI revision khớp commit tag và ghim digest Linux amd64. OCI label là thông tin do publisher cung cấp, không phải chữ ký hay chứng thực độc lập.

> **Chưa sẵn sàng deploy:** workflow cố ý chặn cả bootstrap và nâng cấp. Chưa kiểm chứng deploy hoặc metadata trên Fly app thật; chưa có backup gate đã xác minh. Không xóa các bước chặn trước khi kiểm thử trên Fly, hoàn tất backup gate và thử khôi phục.

## Chuẩn bị

1. Tạo GitHub repository riêng, đưa các file này lên default branch. Tạo Fly organization và app theo tài liệu Fly. Các lệnh sau tạo tài nguyên có thể phát sinh phí; xác nhận tên, region và chi phí trước khi chạy:
   ```sh
   export FLY_APP=<ten-app-fly>
   fly apps create "$FLY_APP" --org <ten-org>
   fly volumes create router_data --app "$FLY_APP" --region sin --size 1
   fly ips allocate-v4 --shared --app "$FLY_APP"
   fly ips allocate-v6 --app "$FLY_APP"
   ```
   Nếu chọn region khác, sửa `primary_region` trong `fly.toml` cho khớp volume. `fly.toml` chứa tên app mẫu; CI truyền tên thật qua `--app`. `--ha=false` ngăn tạo Machine dự phòng khi bootstrap. Không scale nhiều Machine vì volume SQLite không tự nhân bản.
2. Trước bootstrap, đặt Fly secrets `INITIAL_PASSWORD` mạnh và `ROUTER_MASTER_KEY` ổn định. Theo upstream, tạo master key bằng 32 byte ngẫu nhiên mã hóa Base64; giữ bản sao an toàn ngoài Fly. Dùng `fly secrets import --stage --app "$FLY_APP"` qua stdin trong môi trường an toàn; không đưa giá trị vào command line, shell history, repo hay log. Kiểm tra ứng dụng thực sự áp dụng mật khẩu lúc khởi tạo. Nếu mất master key, credentials được mã hóa có thể không khôi phục được.
3. Tạo app-scoped deploy token hết hạn phù hợp bằng `fly tokens create deploy --app "$FLY_APP" --expiry 720h`. Lưu toàn bộ token gồm tiền tố `FlyV1 ` vào GitHub Actions secret `FLY_API_TOKEN`; thiết lập lịch xoay token. Đặt GitHub Actions variable `FLY_APP` bằng tên app. Không dán token vào repo hay log.
4. Sau khi hoàn tất kiểm thử và mở gate bootstrap, chạy workflow `Deploy stable release to Fly.io` bằng `workflow_dispatch`. Chạy đầu chỉ bootstrap khi không có Machine. Xem `fly checks list --app "$FLY_APP"`, đăng nhập, đổi/xác nhận mật khẩu và kiểm tra API key trước khi dùng. Ứng dụng được mở ra Internet qua Fly Proxy: cân nhắc giới hạn truy cập bổ sung và chỉ cấp API key cần thiết.

## Hoạt động và giới hạn

- Mỗi lần chạy so release tag/commit/digest với metadata và image thực tế của một Machine. Thiếu metadata, nhiều Machine, tag/image bị thay đổi hoặc release cũ hơn sẽ dừng an toàn. Health check lỗi làm bước xác minh thất bại, kể cả khi phiên bản không đổi. Bootstrap chỉ dùng với app mới hoàn toàn; không dùng app có volume dữ liệu cũ chưa xác minh.
- Phiên bản upstream `v1.5.71` có binary release Linux amd64 cần glibc, nên không chạy trên `scratch` thuần. Image upstream Alpine đã được build với `CGO_ENABLED=0`. Image thực tế chạy dưới root; chưa chứng minh chạy non-root với Fly volume.
- `fly deploy` có thể áp dụng image trước khi kiểm tra cuối thất bại. Workflow không tự rollback, không khẳng định dữ liệu khôi phục được. Nếu lỗi, kiểm tra Machine, health, metadata và backup trước khi can thiệp.
- CI dùng `flyctl` được ghim phiên bản; khi Fly API thay đổi cần kiểm tra và cập nhật. Không có chữ ký độc lập cho image trong workflow này. Chỉ dùng release stable theo `/releases/latest`; API không hứa chọn SemVer cao nhất.
- GitHub schedule có thể trễ hoặc bị bỏ; lịch trong repo public có thể bị tắt sau 60 ngày không hoạt động. Bật thông báo thất bại trong GitHub và chạy lại bằng `workflow_dispatch` khi cần.

## Backup và khôi phục

- Fly snapshot hàng ngày không thay thế backup độc lập. `fly volumes snapshots create <volume-id> --app "$FLY_APP"` chỉ **lên lịch** snapshot, không xác nhận hoàn tất. Kiểm tra `fly volumes snapshots list <volume-id> --app "$FLY_APP"`; chưa dùng lệnh này làm gate tự động vì chưa xác minh được trạng thái hoàn tất và tính nhất quán SQLite.
- Upstream có backup SQLite nhất quán bằng `VACUUM INTO`; backup này không gồm browser profiles. Dùng chức năng backup ứng dụng, chuyển bản sao đã mã hóa sang nơi lưu độc lập và thử khôi phục trên môi trường tách biệt. Backup có thể chứa credentials: không tải lên GitHub artifact hay nơi công khai. Lưu `ROUTER_MASTER_KEY` riêng, an toàn.
- Trước khi nâng cấp hoặc rollback, xác nhận có bản backup mới, đầy đủ, khôi phục được. Phục hồi snapshot tạo volume mới, không ghi đè volume cũ. Không xóa volume cũ trước khi xác minh bản phục hồi. Migration DB có thể không tương thích ngược; rollback image không rollback database.
- Để rollback thủ công chỉ sau khi backup và kiểm tra migration, chọn image digest, tag, commit của release cũ đã ghi nhận; deploy image đó kèm ba biến `ROUTERX_RELEASE_TAG`, `ROUTERX_RELEASE_COMMIT`, `ROUTERX_IMAGE_DIGEST` tương ứng bằng `fly deploy --image ... --rollback --ha=false --env ...`. Nếu cần giữ bản cũ, tắt workflow schedule trước: khi backup gate được bổ sung, schedule có thể lại nâng cấp lên release mới.

## Kiểm tra cục bộ

```sh
bash tests/decide.sh
shellcheck scripts/*.sh tests/*.sh
GITHUB_OUTPUT=$(mktemp) bash scripts/resolve-release.sh
```

`resolve-release.sh` cần Internet, Docker Buildx, `curl` và `jq`; không cần token cho upstream public. Test này chỉ xác minh metadata upstream, không deploy.
