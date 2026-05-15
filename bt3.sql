-- Phần 1: Phân tích & Giải pháp1. Cấu trúc bảng Price_Changes_LogĐể phục vụ công tác kiểm toán, bảng này cần lưu trữ đầy đủ dấu vết của sự thay đổi.Tên cộtKiểu dữ liệuMô tảlog_idINT AUTO_INCREMENTKhóa chính, tự động tăng.medicine_idINTMã thuốc bị thay đổi giá.old_priceDECIMAL(15,2)Giá trị trước khi cập nhật (OLD.price).new_priceDECIMAL(15,2)Giá trị sau khi cập nhật (NEW.price).statusVARCHAR(20)Trạng thái: 'TĂNG GIÁ' hoặc 'GIẢM GIÁ'.price_diffDECIMAL(15,2)Số tiền chênh lệch (luôn dương).changed_atDATETIMEThời điểm phát sinh thay đổi (mặc định NOW()).2. Xác định thời điểm và Logic xử lýThời điểm kích hoạt: BEFORE UPDATE. Ta cần kiểm tra dữ liệu trước khi nó được ghi vào bảng Medicines để có thể ngăn chặn (cancel) giao dịch nếu giá trị không hợp lệ.Luồng xử lý (OLD/NEW):BƯỚC 1 (Validation): Kiểm tra $NEW.price \le 0$. Nếu đúng, dùng lệnh SIGNAL để ngắt giao dịch.BƯỚC 2 (Filter): So sánh $NEW.price$ và $OLD.price$. Nếu bằng nhau, thoát Trigger để tránh tạo log rác khi cập nhật tồn kho hay tên thuốc.BƯỚC 3 (Action): Phân loại Tăng/Giảm dựa trên hiệu số của NEW và OLD, sau đó ghi vào bảng Log.Phần 2: Triển khai mã nguồn SQL1. Tạo bảng LogSQLCREATE TABLE Price_Changes_Log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    medicine_id INT NOT NULL,
    old_price DECIMAL(15, 2),
    new_price DECIMAL(15, 2),
    status VARCHAR(20),
    price_diff DECIMAL(15, 2),
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
-- 2. Tạo Trigger rào chắn và lưu vếtMình sử dụng biến cục bộ (DECLARE) để mã nguồn sạch sẽ và chuyên nghiệp hơn.SQLDELIMITER //

CREATE TRIGGER Trg_Audit_Medicine_Price
BEFORE UPDATE ON Medicines
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE v_diff DECIMAL(15, 2);

    -- 1. Chặn giá trị không hợp lệ
    IF NEW.price <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Giá thuốc mới không hợp lệ';
    END IF;

    -- 2. Kiểm tra nếu giá thực sự thay đổi mới ghi Log
    IF NEW.price <> OLD.price THEN
        -- Xác định trạng thái và tính toán chênh lệch
        IF NEW.price > OLD.price THEN
            SET v_status = 'TĂNG GIÁ';
            SET v_diff = NEW.price - OLD.price;
        ELSE
            SET v_status = 'GIẢM GIÁ';
            SET v_diff = OLD.price - NEW.price;
        END IF;

        -- 3. Ghi bản ghi vào nhật ký
        INSERT INTO Price_Changes_Log (medicine_id, old_price, new_price, status, price_diff)
        VALUES (OLD.medicine_id, OLD.price, NEW.price, v_status, v_diff);
    END IF;
END //

DELIMITER ;
-- Phần 3: Kịch bản kiểm thử (Test Cases)Giả sử thuốc có medicine_id = 10 đang có giá gốc là 50.00.Case 1: Tăng giá hợp lệSQL-- Kết quả: Cập nhật thành công. Log: 50.00 -> 75.00, Status: 'TĂNG GIÁ', Diff: 25.00
-- UPDATE Medicines SET price = 75.00 WHERE medicine_id = 10;
-- Case 2: Giảm giá hợp lệSQL-- Kết quả: Cập nhật thành công. Log: 75.00 -> 60.00, Status: 'GIẢM GIÁ', Diff: 15.00
-- UPDATE Medicines SET price = 60.00 WHERE medicine_id = 10;
-- Case 3: Cập nhật thông tin khác (Không đổi giá)SQL-- Kết quả: Tồn kho cập nhật lên 100, nhưng bảng Price_Changes_Log KHÔNG có thêm dòng mới (không tạo log rác)
-- UPDATE Medicines SET stock_quantity = 100 WHERE medicine_id = 10;
-- Case 4: Chặn giá trị không hợp lệSQL-- Kết quả: Hệ thống báo lỗi "Lỗi: Giá thuốc mới không hợp lệ" và giữ nguyên giá 60.00, không ghi log.
-- UPDATE Medicines SET price = -5000 WHERE medicine_id = 10;