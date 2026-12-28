# Bài 8 – Vận hành Docker Compose

**Sinh viên:** Dương Quốc Huy — **MSSV:** dtc245200173

## 1. Cấu trúc

- `OpsDemo/` gồm WebApi và BackendWorker, chạy riêng hoặc bằng Compose.
- `EduSubmitCompose/` dùng mã Bài 7, bổ sung Dockerfile, health check và Compose.
- `anh/` chứa ảnh minh chứng sau khi chụp.

## Ba câu hỏi đặt vấn đề đầu buổi

1. **Bài 7 phải mở 4–5 cửa sổ và bật RabbitMQ bằng tay. Sang máy khác có phải làm lại từng bước không?**
   Docker Compose mô tả các dịch vụ, mạng và cấu hình trong một tệp.
   Khi có Docker và các image cần thiết, chạy `docker compose up -d --build`
   để dựng cả hệ thống.
2. **Grading.Worker tắt 10 phút. Sinh viên nộp trong lúc đó có mất bài không? Ai biết worker đang tắt?**
   Nếu RabbitMQ còn chạy và job được gửi thành công vào hàng đợi bền dưới dạng
   thông điệp persistent, job chờ worker nhận. Có thể xem số consumer và
   messages_ready trong RabbitMQ hoặc trạng thái bằng `docker compose ps`.
3. **Mạng chập chờn, máy khách gửi lại yêu cầu nộp bài. Có thể tạo và chấm hai lần không?**
   Có thể. Máy chủ có thể đã xử lý nhưng phản hồi bị mất. Dùng cùng
   Idempotency-Key và lưu kết quả theo khóa để trả lại kết quả cũ khi gửi lại.

## Câu hỏi kiểm tra trong bài giảng

1. **Ba khác biệt giữa ứng dụng một khối và hệ phân tán?** Gọi hàm trong
   bộ nhớ có độ trễ thấp, các thành phần chung tiến trình và đồng hồ. Hệ phân
   tán gọi qua mạng, có thể lỗi một phần và đồng hồ các máy lệch nhau.
   Ví dụ worker dừng nhưng Submission.Api vẫn nhận bài vào RabbitMQ.
2. **Image và container khác nhau thế nào? Sửa Program.cs làm gì?** Image
   là gói chỉ đọc dùng để tạo container. Container là một instance của image.
   Chạy `docker compose up -d --build` để build image và tạo lại container
   khi image thay đổi.
3. **Vì sao gửi lại POST sau timeout có thể tạo hai bài? Đây là lỗi gì?**
   Máy chủ có thể đã tạo bài nhưng phản hồi bị mất, tức lỗi bỏ sót khi gửi
   (send-omission). Gửi lại thiếu khóa lũy đẳng có thể tạo bài thứ hai.
4. **Retry nên giãn cách thế nào và vì sao cần jitter?** Dùng backoff tăng
   dần, chẳng hạn 1, 2, 4 giây, giới hạn số lần và tổng thời gian.
   Jitter thêm độ ngẫu nhiên để nhiều client tránh thử lại cùng lúc.

## 2. Chuẩn bị

Mở PowerShell tại thư mục Bài 8. Kiểm tra `dotnet --version` và `docker version`.
Cần .NET 10 và Docker Desktop đang chạy. Các cổng 5000, 5100, 5200, 5300,
5672, 15672 cần trống khi chạy Compose.

```powershell
docker pull mcr.microsoft.com/dotnet/sdk:10.0
docker pull mcr.microsoft.com/dotnet/aspnet:10.0
docker pull mcr.microsoft.com/dotnet/runtime:10.0
docker pull rabbitmq:3-management
```

## 3. OpsDemo

```powershell
cd OpsDemo
dotnet build
dotnet run --no-launch-profile --project src/BackendWorker --urls http://localhost:5100
```

Mở terminal thứ hai trong `OpsDemo` và chạy

```powershell
dotnet run --no-launch-profile --project src/WebApi --urls http://localhost:5000
```

Mở `requests.http` bằng REST Client. Gửi ca 1–4 để kiểm tra health,
cấu hình và lời gọi Backend. Dừng hai tiến trình bằng Ctrl+C trước khi chạy Compose.

```powershell
docker compose up -d --build
docker compose ps
docker compose logs -f webapi
```

### Các bước O4–O11

1. Xem ca 3 để đối chiếu cấu hình từ appsettings, biến môi trường và đối số dòng lệnh.
2. Gửi ca 1, 2 rồi dừng backendworker để so sánh liveness và readiness. Bật lại bằng
   `docker compose start backendworker`.
3. Gửi lần lượt ca 5–11 để quan sát retry, timeout và lỗi kéo dài.
4. Gửi ca 18 để thử tạo job bình thường. Ca 12–16 dùng trong PT1.
5. Dùng `docker compose stop backendworker` và `docker compose logs backendworker`
   để xem dừng êm. Bật lại rồi thử `docker compose kill backendworker` và
   `docker compose ps -a` để xem dừng ngay. Bật lại nếu còn cần chạy.

Ảnh cần chụp khi chạy thật

| Ảnh | Nội dung |
| --- | --- |
| B1 | Hai terminal chạy WebApi, BackendWorker và kết quả ca 4 |
| B2 | `docker compose ps` có hai container healthy và ca 3 |
| B3 | Ca 6 có HTTP 200, thời gian tăng và log retry của webapi |

### PT1 – Mất phản hồi

Ghi dự đoán trước khi gửi ca 13 và 15. Khi Backend xử lý xong nhưng phản hồi lỗi,
retry POST không có khóa có thể tạo hai task. Với cùng Idempotency-Key, Backend
trả lại task cũ. Gửi ca 12, 13, 16, 14, 15, 16 theo thứ tự.
Chụp phản hồi và danh sách task thành `PT1a.png`, `PT1b.png`.

Kết quả quan sát và giải thích cần ghi theo lần chạy thực tế.

Sau PT1, chạy `docker compose down` trong OpsDemo để giải phóng cổng.

## 4. EduSubmit Compose

```powershell
cd ../EduSubmitCompose
dotnet build
docker compose --profile client build
docker compose up -d
docker compose ps
docker compose run --rm realtime-client
```

RabbitMQ dùng tên service `rabbitmq` trong mạng Compose. Hai API cung cấp
`/health`. Máy khách chạy theo profile `client`. Trang quản trị RabbitMQ ở
http://localhost:15672. Trong `requests.http`, lấy submissionId từ ca 4 để
điền vào biến `@id`, rồi gửi ca 5–8.

| Ảnh | Nội dung |
| --- | --- |
| B4 | `docker compose ps` có bốn container, ba healthy |
| B5 | Máy khách nhận điểm qua SignalR và tab Connections của RabbitMQ |
| B6 | Ca 5 trả kết quả Graded với đúng MSSV |

### PT2 – Dừng worker

Dự đoán trước khi thử. Khi worker dừng, job còn trong hàng đợi và máy khách có
thể hết thời gian chờ. Khi bật lại, worker tiếp tục xử lý job.

```powershell
docker compose stop grading-worker
docker compose run --rm --no-deps realtime-client
docker compose start grading-worker
docker compose logs grading-worker
```

Gửi thêm hai lượt bằng ca 4 khi worker dừng. Chụp tab Queues có Ready,
Consumers cùng terminal máy khách thành PT2a, log worker sau khi bật thành PT2b.

### PT3 – Dừng RabbitMQ

Dự đoán trước khi thử. API không gửi được job khi broker dừng. Sau khi
RabbitMQ hoạt động lại, một lượt nộp mới có thể được xử lý.

```powershell
docker compose stop rabbitmq
docker compose ps
docker compose start rabbitmq
docker compose ps
docker compose run --rm realtime-client
```

Gửi ca 9 và ca 1 lúc broker dừng. Chụp phản hồi và bảng ps thành PT3a,
lượt nộp sau khi bật lại thành PT3b.

### PT4 – Sai địa chỉ RabbitMQ

Dự đoán trước khi thử. Trong `compose.yaml`, tạm đổi
`RabbitMQ__HostName: rabbitmq` của grading-worker thành `localhost`.
Trong container, localhost trỏ về chính container đó.
Chạy `docker compose up -d`, xem `docker compose ps -a` và
`docker compose logs grading-worker`. Chụp cấu hình đã sửa và log thành PT4.
Đổi lại thành `rabbitmq`, chạy `docker compose up -d` và kiểm tra ps.

## 5. Bài tập mở rộng

- BT3: Grading.Worker thử kết nối RabbitMQ lại với thời gian chờ tăng dần.
  Submission.Api trả 503 khi broker không sẵn sàng. Kiểm tra bằng cách dừng
  rồi bật RabbitMQ.
- BT4: Analytics.Worker có Dockerfile và profile `analytics`. Chạy
  `docker compose --profile analytics up -d --build`, gửi lượt nộp và xem
  `docker compose logs analytics-worker`. Chụp log nhận và chấm bài cho B7.

## 6. Minh chứng và kết quả

Ảnh cần thể hiện đường dẫn có MSSV hoặc mã commit ngắn, thao tác và kết quả.
Lưu ảnh thực tế vào `anh/` rồi thêm liên kết tương ứng vào README.
Các kết quả PT1–PT4 phải được đối chiếu với lần chạy thật.

## 7. Dừng hệ thống

Trong từng thư mục Compose, chạy `docker compose down`.
Không đưa `bin/`, `obj/`, `.vs/` lên Git.
