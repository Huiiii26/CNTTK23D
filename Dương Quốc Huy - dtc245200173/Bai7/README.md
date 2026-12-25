# Bài 7 – Event-driven và Pub/Sub

**Dương Quốc Huy · dtc245200173 · CNTT K23D**

## Chạy trên Windows

Cần .NET 10 và Docker Desktop. Từ thư mục Bai7, chạy RabbitMQ với tên máy theo MSSV.

```powershell
docker run -d --name edusubmit-bai7 --hostname rmq-dtc245200173 -p 127.0.0.1:5672:5672 -p 127.0.0.1:15672:15672 rabbitmq:3-management
```

Nếu container đã có, dùng `docker start edusubmit-bai7`. Mở [RabbitMQ Management](http://localhost:15672) và xem Overview.

### PubSubDemo

Trong `PubSubDemo`, chạy `dotnet build`. Mở ba terminal cho ba subscriber. Khi cả ba đã đăng ký, chạy publisher ở terminal thứ tư.

```powershell
dotnet run --project src/EventSubscriber -- "order.*"
dotnet run --project src/EventSubscriber -- "user.*"
dotnet run --project src/EventSubscriber -- "#"
dotnet run --project src/EventPublisher
```

Kiểm tra ba binding trong Exchanges → demo.events. Chế độ `v2` thêm trường Priority. Subscriber cũ vẫn đọc được các trường đã biết.

### EduSubmit 7.3

Trong `EventDrivenNotificationSystem`, chạy `dotnet build` rồi mở một terminal cho mỗi lệnh. Đợi ba dịch vụ sẵn sàng trước khi chạy client.

```powershell
dotnet run --project src/Submission.Api
dotnet run --project src/Notification.Api
dotnet run --project src/Grading.Worker
dotnet run --project src/Submission.RealtimeClient
```

Mở [requests.http](EventDrivenNotificationSystem/requests.http) bằng REST Client. Với API mới khởi động, bài đầu tiên có ID 17301. Đổi `@id` theo mã trả về nếu đã nộp bài trước đó. Chạy ca 4 và 5 cho cùng ID sau khi worker chấm xong.

## Phá thử

| Ca | Thao tác | Dự đoán trước khi chạy | Kết quả | Giải thích | Ảnh |
|---|---|---|---|---|---|
| PT1 | Phát `order.created.v2` | `order.*` bỏ qua, `order.#` và `#` nhận | | | |
| PT2 | Tắt Notification.Api, nộp 2 bài, bật lại | Ready tăng lên 2, sau đó nhận đủ 2 sự kiện | | | |
| PT3 | Đổi khóa thành `submission.grade` | Worker vẫn phát, client hết 15 giây | | | |
| PT4 | Phát `dup` với hai chế độ chống trùng | Có TryAdd xử lý một lần, bỏ qua TryAdd xử lý hai lần | | | |
