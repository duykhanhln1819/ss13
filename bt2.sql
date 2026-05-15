-- Phần A: Phân tích lỗi
-- 1. Câu lệnh UPDATE tái hiện lỗi
-- Khi chạy câu lệnh này để hoàn tất một lịch khám, Trigger cũ sẽ chặn đứng thao tác và báo lỗi, dù đây là thao tác nghiệp vụ hoàn toàn hợp lệ:

UPDATE Appointments 
SET status = 'Completed' 
WHERE appointment_id = 104;
-- 2. Giải thích nguyên nhân
-- Đối tượng cần dùng: Bạn phải dùng đối tượng OLD.

-- Lý do: OLD đại diện cho trạng thái hiện tại của bản ghi trong Database. Nếu OLD.status đã là 'Completed', ta mới chặn không cho sửa. Trong khi đó, dùng NEW sẽ khiến hệ thống chặn ngay khi ai đó cố gắng chuyển sang trạng thái 'Completed', dẫn đến việc không bao giờ có lịch khám nào được hoàn tất.

-- Phần B: Sửa chữa mã nguồn
-- 1. Xóa Trigger lỗi
-- SQL
-- DROP TRIGGER IF EXISTS PreventStatusRevert;
-- 2. Tạo Trigger mới (Đúng logic)
-- Trigger này sẽ kiểm tra xem bản ghi hiện tại có đang ở trạng thái 'Completed' hay không. Nếu đúng, mọi nỗ lực thay đổi bất kỳ thông tin nào (bao gồm cả việc đổi trạng thái ngược lại) đều bị từ chối.

DELIMITER //

CREATE TRIGGER PreventStatusRevert
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN
    -- Kiểm tra trạng thái hiện tại trong database (OLD)
    IF OLD.status = 'Completed' THEN
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Lỗi: Hồ sơ đã đóng (Completed), không được phép chỉnh sửa dữ liệu!';
    END IF;
END //

DELIMITER ;