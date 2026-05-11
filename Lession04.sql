/*
Phần A: Phân tích & Đề xuất đa giải pháp
Xác định rõ số lượng và loại tham số cần dùng.
+)p_patient_id (INT): Mã định danh bệnh nhân.
p_amount (DECIMAL): Số tiền cần thanh toán.
+)Đầu ra (OUT):
p_status_message (VARCHAR): Thông báo kết quả (Thành công/Lỗi số dư/Lỗi hệ thống).
Đề xuất 2 giải pháp:
Chiến lược 1:Ưu điểm:Code ngắn gọn, tận dụng ràng buộc cứng của DB.
			Nhược điểm:Khó tùy chỉnh thông báo lỗi thân thiện cho người dùng.
Chiến lược 2:Ưu điểm:Kiểm soát thông báo lỗi tốt hơn, tránh lãng phí tài nguyên ghi dữ liệu khi biết chắc sẽ thất bại.
			Nhược điểm:Code dài hơn một chút.
Lựa chọn: Chiến lược 2 là tối ưu nhất vì nó xử lý được triệt để Tình huống 2 (Ví âm tiền) một cách chủ động và trả về 
thông báo chính xác cho bệnh nhân

PHẦN B: THIẾT KẾ & TRIỂN KHAI1. 
Thiết kế luồng xử lý
Khởi tạo: Khai báo Handler để bẫy lỗi hệ thống bất ngờ (Tình huống 1).
Mở giao dịch: START TRANSACTION.
Kiểm tra tính hợp lệ: * Nếu số tiền thanh toán $\le 0$: Báo lỗi dữ liệu.
Truy vấn số dư ví hiện tại. Nếu số dư < số tiền thanh toán: Báo lỗi và ROLLBACK (Tình huống 2).
Cập nhật dữ liệu: * Bước 1: Trừ tiền trong bảng Wallets.
Bước 2: Giảm trừ nợ trong bảng Invoices.
Xác nhận: COMMIT để lưu vĩnh viễn thay đổi.            
*/
DELIMITER //

CREATE PROCEDURE OneTouchPayment(
    IN p_patient_id INT,
    IN p_amount DECIMAL(18,2),
    OUT p_status_message VARCHAR(255)
)
BEGIN
    DECLARE v_current_balance DECIMAL(18,2);
    
    -- Xử lý lỗi hệ thống bất ngờ (Tình huống 1)
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_message = 'Lỗi: Hệ thống gặp sự cố, tiền của bạn đã được bảo toàn!';
    END;
    START TRANSACTION;
    -- Kiểm tra số tiền đầu vào có hợp lệ (không âm)
    IF p_amount <= 0 THEN
        SET p_status_message = 'Lỗi: Số tiền thanh toán phải lớn hơn 0';
        ROLLBACK;
    ELSE
        -- Lấy số dư hiện tại
        SELECT balance INTO v_current_balance FROM Wallets 
        WHERE patient_id = p_patient_id FOR UPDATE;
        -- Kiểm tra số dư (Tình huống 2)
        IF v_current_balance < p_amount THEN
            SET p_status_message = 'Lỗi: Số dư ví không đủ để thanh toán';
            ROLLBACK;
        ELSE
            -- Thực hiện trừ tiền ví
            UPDATE Wallets SET balance = balance - p_amount 
            WHERE patient_id = p_patient_id;
            -- Thực hiện giảm nợ
            UPDATE Patient_Invoices SET total_due = total_due - p_amount 
            WHERE patient_id = p_patient_id;
            COMMIT;
            SET p_status_message = 'Thanh toán thành công!';
        END IF;
    END IF;
END //

DELIMITER ;

CALL OneTouchPayment(101, 50000, @msg);
SELECT @msg AS 'Trạng thái'; 

CALL OneTouchPayment(101, 100000, @msg);
SELECT @msg AS 'Trạng thái'; 

CALL OneTouchPayment(101, -50000, @msg);
SELECT @msg AS 'Trạng thái'; 