-- Phần 1: Phân tích kỹ thuật
-- 1. Số lượng và thời điểm Trigger
-- Số lượng: 02 Trigger (Một cho hành động INSERT và một cho UPDATE).

-- Thời điểm: BEFORE. Chúng ta cần kiểm tra xung đột trước khi dữ liệu được ghi xuống đĩa để có thể chặn đứng giao dịch bằng lệnh SIGNAL.

-- 2. Mệnh đề truy vấn (WHERE) tối ưu
-- Để xác định một ca khám có bị trùng hay không, câu lệnh SELECT cần thỏa mãn đồng thời các điều kiện sau:

-- Trùng thực thể: doctor_id = NEW.doctor_id (Cùng một bác sĩ).

-- Trùng thời gian: appointment_date = NEW.appointment_date.

-- Ngoại lệ 1 (Trạng thái): status <> 'Cancelled' (Bỏ qua những ca đã hủy).

-- Ngoại lệ 2 (Chính chủ - Chỉ dùng cho UPDATE): appointment_id <> NEW.appointment_id (Không so sánh với chính bản ghi đang sửa).

-- Phần 2: Triển khai mã nguồn 
1. Trigger cho thao tác INSERT

DELIMITER //

CREATE TRIGGER Trg_CheckDoubleBooking_Insert
BEFORE INSERT ON Appointments
FOR EACH ROW
BEGIN
    -- Kiểm tra xem bác sĩ đã có lịch nào trùng giờ mà chưa bị hủy không
    IF EXISTS (
        SELECT 1 FROM Appointments 
        WHERE doctor_id = NEW.doctor_id 
          AND appointment_date = NEW.appointment_date 
          AND status <> 'Cancelled'
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

DELIMITER ;
2. Trigger cho thao tác UPDATE
SQL
DELIMITER //

CREATE TRIGGER Trg_CheckDoubleBooking_Update
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN
    -- Kiểm tra trùng lịch, loại trừ chính ID của ca khám đang cập nhật
    IF EXISTS (
        SELECT 1 FROM Appointments 
        WHERE doctor_id = NEW.doctor_id 
          AND appointment_date = NEW.appointment_date 
          AND status <> 'Cancelled'
          AND appointment_id <> NEW.appointment_id
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

DELIMITER ;
-- Phần 3: Kiểm thử nghiệm thu (Test Cases)
-- Giả sử bác sĩ A (doctor_id = 1) đang có lịch vào lúc 2026-05-20 08:00:00.

-- 1. Lịch mới khung giờ trống → Thành công

-- Khung giờ 09:00 hoàn toàn trống
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (1, '2026-05-20 09:00:00', 'Pending');
-- 2. Trùng giờ với ca 'Pending' → Bị chặn

-- Thêm ca mới vào lúc 08:00 (đã có ca Pending của bác sĩ 1)
-- Kết quả: Trả về lỗi "Bác sĩ đã có lịch hẹn..."
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (1, '2026-05-20 08:00:00', 'Pending');
-- 3. Trùng giờ với ca 'Cancelled' → Thành công

-- Giả sử ca lúc 10:00 của bác sĩ 1 đã bị Cancelled
-- Thêm lịch mới vào chính 10:00
-- Kết quả: Thành công (Nhờ điều kiện status <> 'Cancelled')
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (1, '2026-05-20 10:00:00', 'Pending');
-- 4. Cập nhật trạng thái chính ca đó → Thành công

-- Cập nhật ca đang 'Pending' tại id = 104 sang 'Completed' (không đổi giờ)
-- Kết quả: Thành công (Nhờ điều kiện appointment_id <> NEW.appointment_id)
UPDATE Appointments 
SET status = 'Completed' 
WHERE appointment_id = 104;