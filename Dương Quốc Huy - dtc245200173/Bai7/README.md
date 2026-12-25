# Bài 7 – Event-driven và Pub/Sub

**Dương Quốc Huy · dtc245200173 · CNTT K23D**

## Chạy trên Windows

Cần .NET 10 và Docker Desktop. Từ thư mục Bai7, chạy RabbitMQ với tên máy theo MSSV.

```powershell
docker run -d --name edusubmit-bai7 --hostname rmq-dtc245200173 -p 127.0.0.1:5672:5672 -p 127.0.0.1:15672:15672 rabbitmq:3-management
```

Nếu container đã có, dùng `docker start edusubmit-bai7`. Mở [RabbitMQ Management](http://localhost:15672) và xem Overview. Node là `rabbit@rmq-dtc245200173`. Tên hiển thị của cụm đã được đổi thành **DƯƠNG QUỐC HUY - DTC245200173** sau khi chụp B1.

![B1 – Overview và tên máy](anh/B1.png)

### PubSubDemo

Trong `PubSubDemo`, chạy `dotnet build`. Mở ba terminal cho ba subscriber. Khi cả ba đã đăng ký, chạy publisher ở terminal thứ tư.

```powershell
dotnet run --project src/EventSubscriber -- "order.*"
dotnet run --project src/EventSubscriber -- "user.*"
dotnet run --project src/EventSubscriber -- "#"
dotnet run --project src/EventPublisher
```

Kết quả B2 lúc 08:31:58 cho thấy publisher phát 5 sự kiện. `order.*` nhận 3, `user.*` nhận 2 và `#` nhận 5. 

![B3 – Ba binding của demo.events](anh/B3.png) Chế độ `v2` thêm trường Priority. Subscriber cũ vẫn đọc được các trường đã biết.

### EduSubmit 7.3

Trong `EventDrivenNotificationSystem`, chạy `dotnet build` rồi mở một terminal cho mỗi lệnh. Đợi ba dịch vụ sẵn sàng trước khi chạy client.

```powershell
dotnet run --project src/Submission.Api
dotnet run --project src/Notification.Api
dotnet run --project src/Grading.Worker
dotnet run --project src/Submission.RealtimeClient
```

Bài 17301 được nộp lúc 08:33:01. Lúc 08:33:03, worker chấm 8 điểm, Notification.Api nhận sự kiện và client nhận điểm qua SignalR.

![B5 – Tên kết nối của worker và dịch vụ thông báo](anh/B5.png)

Mở [requests.http](EventDrivenNotificationSystem/requests.http) bằng REST Client. Với API mới khởi động, bài đầu tiên có ID 17301. Đổi `@id` theo mã trả về nếu đã nộp bài trước đó. Chạy ca 4 và 5 cho cùng ID sau khi worker chấm xong.

## Phá thử

| Ca | Thao tác | Dự đoán trước khi chạy | Kết quả | Giải thích | Ảnh |
|---|---|---|---|---|---|
| PT1 | Phát `order.created.v2` | `order.*` bỏ qua, `order.#` và `#` nhận | EVT-0173-c9f1b1 chỉ đến `order.#` và `#` | `*` khớp một từ, `#` khớp từ 0 đến nhiều từ sau `order` | |
| PT2 | Tắt Notification.Api, nộp 2 bài, bật lại | Ready tăng lên 2, sau đó nhận đủ 2 sự kiện | 17303 và 17304 chờ với Ready=2, Consumers=0. Nhận đủ lúc 08:37:09 | Queue bền vẫn còn binding khi dịch vụ dừng | ![PT2a](anh/PT2a.png) |
| PT3 | Đổi khóa thành `submission.grade` | Worker vẫn phát, client hết 15 giây | Bài 17305 được chấm 8 điểm, client hết 15 giây | Khóa thiếu chữ d nên không khớp binding. Đã khôi phục `submission.graded` | |
| PT4 | Phát `dup` với hai chế độ chống trùng | Có TryAdd xử lý một lần, bỏ qua TryAdd xử lý hai lần | EVT-0173-77f12d bị bỏ qua lần hai. EVT-0173-8ad128 được xử lý hai lần | `TryAdd` nhận diện EventId đã xử lý. Chế độ `--allow-duplicates` bỏ qua kiểm tra | |

## Ba câu giải thích

### 1. Sự kiện khác yêu cầu thế nào? Vì sao worker không gọi Notification.Api bằng HTTP?

Yêu cầu giao việc cho một bên xử lý. Sự kiện báo một việc đã xảy ra. Khi worker phát `submission.graded`, mỗi dịch vụ quan tâm tự đăng ký nhận. Thêm Analytics.Worker không cần sửa Grading.Worker. Trong PT2, thông báo vẫn nằm chờ khi Notification.Api tắt.

```text
08:33:01  Client POST → Submission.Api trả 202, ID 17301
          edusubmit.grading.jobs → Grading.Worker
08:33:03  Worker chấm 8 điểm → submission.graded → edusubmit.submission.events
          → Notification.Api → SignalR nhóm submission:17301 → client
          → Analytics.Worker ghi nhận 1 bài đã chấm
```

### 2. Vì sao mỗi subscriber cần hàng đợi riêng?

Bài 6 có nhiều worker chia việc trên cùng một hàng đợi. Mỗi job được giao cho một worker tại một thời điểm. Bài 7 cần một bản sao cho từng bên quan tâm. B2 cho thấy cả `order.*` và `#` nhận `EVT-0173-4eb8ed`. Tổng số lượt nhận là 3 + 2 + 5 = 10 từ 5 sự kiện. PT1 cho thấy khóa ba cấp `order.created.v2` chỉ khớp `order.#` và `#`.

### 3. Vì sao phát trước, ACK sau?

Nếu ACK trước rồi worker dừng đột ngột, job đã bị xóa và kết quả có thể chưa được phát. Phát trước rồi ACK cho phép RabbitMQ giao lại job khi worker mất kết nối. Điều này có thể tạo bản sao. Trong PT4, subscriber dùng `TryAdd` để chỉ xử lý lần đầu, vẫn ACK bản trùng. Bộ nhớ này tồn tại trong một lần chạy. Hệ thống thật cần lưu ID bền vững cùng kết quả xử lý.

## BT1 – Analytics.Worker

Chạy `dotnet run --project src/Analytics.Worker` trước khi nộp bài. Dịch vụ có hàng đợi riêng, bind `submission.received` và `submission.graded`. Với bài 17301, số đếm chuyển từ 1 nhận, 0 chấm lúc 08:33:01 sang 1 nhận, 1 chấm lúc 08:33:03.

## Kiểm tra HTTP

Hai solution build thành công, 0 lỗi. Các ca 1–9 lần lượt trả 200, 200, 202, 200, 200, 404, 404, 400, 200. Ca 4 đọc `Processing` từ Submission.Api. Ca 5 đọc `Graded`, điểm 8 từ Notification.Api. Hai nơi lưu trạng thái riêng trong RAM.
