# Bài 2: Hoàn thiện Dockerfile Multi-stage Build (`cart-service`)

- **Môn học:** Linux / DevOps
- **Bài tập:** Session 08 - Exercise 02 (`Ss08-Ex02`)
- **Môi trường thực nghiệm:** Docker Desktop `29.8.1`, Windows PowerShell / Linux Container (`eclipse-temurin:17-jdk-alpine` & `eclipse-temurin:17-jre-alpine`)

---

## GIAI ĐOẠN 1: PHÂN TÍCH YÊU CẦU ĐỀ BÀI (REQUIREMENTS ANALYSIS)

1. **Mục tiêu cốt lõi (Objective):**
   - Hoàn thiện `Dockerfile` sử dụng kiến trúc **Multi-stage Build** cho dịch vụ `cart-service` của QuickBite.
   - Tối ưu hóa kích thước Docker image bằng cách tách biệt môi trường **Build** (JDK) và môi trường **Runtime** (JRE).
   - Bảo mật mã nguồn thô: không đưa mã nguồn `.java`, công cụ build (`gradlew`, `javac`) vào image chạy Production.
   - Tự kiểm chứng hiệu quả thực tế bằng cách so sánh dung lượng giữa Single-stage và Multi-stage qua lệnh `docker images`.

2. **Công cụ & Runtime bắt buộc (Dependencies & Tools):**
   - Docker Engine / Docker CLI (`docker build`, `docker images`, `docker run`).
   - Base Image Stage 1 (Builder): `eclipse-temurin:17-jdk-alpine` (chứa đầy đủ JDK để biên dịch mã nguồn).
   - Base Image Stage 2 (Runtime): `eclipse-temurin:17-jre-alpine` (chỉ chứa JRE để chạy file `.jar`).

3. **Ràng buộc kỹ thuật & Bảo mật:**
   - Sử dụng từ khóa `AS builder` ở Stage 1 và `COPY --from=builder` ở Stage 2 để chuyển giao đúng artifact `.jar`.
   - Không lưu trữ source code thô, cache build hay công cụ biên dịch trong image cuối cùng (giảm bề mặt tấn công - Attack Surface).
   - Expose đúng cổng `8080` và khởi chạy bằng `ENTRYPOINT ["java", "-jar", "app.jar"]`.

4. **Tiêu chí kiểm thử (Verification Command & Expected Output):**
   - Build thành công: `docker build -t cart-service:multi-stage .`
   - Kiểm tra dung lượng: `docker images cart-service` (dung lượng bản `multi-stage` giảm ~50%–60% so với bản `single-stage`).
   - Chạy thử container: `docker run --rm cart-service:multi-stage` in ra `QuickBite cart-service is running on port 8080!`.

5. **Danh sách file nộp bài:**
   - `Dockerfile` (Multi-stage hoàn chỉnh)
   - `Dockerfile.single` (Single-stage dùng để đối chứng)
   - `gradlew` & `src/main/java/com/quickbite/cart/Main.java` (mã nguồn mẫu để build thực tế)
   - `README.md` (Báo cáo thực hành & phân tích)

---

## GIAI ĐOẠN 2: PHÂN TÍCH LÝ THUYẾT CHUYÊN SÂU

### Cơ chế hoạt động của Multi-stage Build trong Docker
Trong một `Dockerfile` truyền thống (Single-stage), toàn bộ JDK, công cụ build (Gradle/Maven), và mã nguồn đều nằm lại trong image cuối cùng, khiến image nặng hàng trăm MB và tiềm ẩn rủi ro lộ mã nguồn.

**Multi-stage Build** giải quyết triệt để vấn đề này bằng cách cho phép định nghĩa nhiều lệnh `FROM` trong cùng một `Dockerfile`:
- **Stage 1 (`AS builder`):** Sử dụng `eclipse-temurin:17-jdk-alpine` để biên dịch mã nguồn thành file thực thi `cart-service-1.0.0.jar`.
- **Stage 2 (Runtime):** Bắt đầu một layer hoàn toàn sạch từ `eclipse-temurin:17-jre-alpine` (chỉ có Java Runtime Environment, nhẹ hơn JDK rất nhiều).
- **Chuyển giao Artifact (`COPY --from=builder`):** Chỉ copy duy nhất file `.jar` từ `/app/build/libs/*.jar` của Stage 1 sang `/app/app.jar` của Stage 2. Toàn bộ Stage 1 bị loại bỏ khỏi image cuối cùng.

---

## GIAI ĐOẠN 3: HƯỚNG DẪN THỰC HÀNH & MÃ NGUỒN

### 1. Toàn văn `Dockerfile` (Multi-stage Build)

```dockerfile
# Stage 1: Build mã nguồn
FROM eclipse-temurin:17-jdk-alpine AS builder
WORKDIR /app
COPY . .
RUN chmod +x gradlew && ./gradlew bootJar

# Stage 2: Runtime
FROM eclipse-temurin:17-jre-alpine
WORKDIR /app
COPY --from=builder /app/build/libs/*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

### 2. Các bước thực thi & kiểm thử trên máy cục bộ

```powershell
# Bước 1: Build image Multi-stage
docker build -t cart-service:multi-stage -f Dockerfile .

# Bước 2: Build image Single-stage để so sánh dung lượng
docker build -t cart-service:single-stage -f Dockerfile.single .

# Bước 3: Kiểm tra và so sánh dung lượng
docker images cart-service

# Bước 4: Chạy thử container từ image Multi-stage
docker run --rm cart-service:multi-stage
```

---

## GIAI ĐOẠN 4: KẾT QUẢ KIỂM THỬ & SO SÁNH DUNG LƯỢNG

Kết quả thực tế khi chạy `docker images cart-service` trên Docker `29.8.1`:

| Image | Tag | Disk Usage | Content Size | Ghi chú |
| :--- | :--- | :---: | :---: | :--- |
| `cart-service` | `single-stage` | **521 MB** | **173 MB** | Chứa full JDK 17 + source code + `gradlew` |
| `cart-service` | `multi-stage` | **265 MB** | **70.6 MB** | Chỉ chứa JRE 17 Alpine + `app.jar` |

- **Mức độ tối ưu:** Giảm **~59.2% Content Size** (từ `173 MB` xuống `70.6 MB`) và giảm **~49.1% Disk Usage** (từ `521 MB` xuống `265 MB`).
- **Kết quả chạy container:**
  ```text
  QuickBite cart-service is running on port 8080!
  ```

### Ảnh chụp màn hình minh chứng (`docker images`)

![So sánh dung lượng Docker images](docker_images.png)

---

## GIAI ĐOẠN 5: GÓC MỞ RỘNG & CÂU HỎI PHẢN BIỆN

1. **Tại sao không dùng `RUN rm -rf src/` ở Single-stage để giảm dung lượng?**
   - Vì Docker image hoạt động theo cơ chế **Union File System (các layer bất biến)**. Việc xóa file ở một layer sau không làm giảm dung lượng của layer trước đó đã lưu file. Chỉ có Multi-stage build mới tạo ra một image mới hoàn toàn không chứa các layer build trung gian.
2. **Có thể tối ưu hơn nữa cho Java trên Production không?**
   - Có. Có thể sử dụng **Distroless** (`gcr.io/distroless/java17-debian12`) để loại bỏ cả shell (`/bin/sh`) và package manager, hoặc dùng **`jlink`** để tạo custom JRE chỉ chứa các module Java mà ứng dụng thực sự dùng.
3. **Nên bổ sung gì cho bảo mật Runtime ở Stage 2?**
   - Tạo một non-root user (`addgroup -S appgroup && adduser -S appuser -G appgroup`) và dùng chỉ thị `USER appuser` trước `ENTRYPOINT` để tuân thủ nguyên tắc **Least Privilege**.
