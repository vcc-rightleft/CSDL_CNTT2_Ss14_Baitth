DELIMITER //

DROP PROCEDURE IF EXISTS ProcessEquipmentPurchase //

CREATE PROCEDURE ProcessEquipmentPurchase(
    IN p_patient_id INT,
    IN p_product_id INT,
    IN p_quantity INT,
    OUT p_message VARCHAR(255)
)
BEGIN
    -- Khai báo các biến cục bộ
    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_balance DECIMAL(18,2);
    DECLARE v_status VARCHAR(20);
    DECLARE v_total_cost DECIMAL(18,2);

    -- Khai báo Exception Handler
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Lỗi hệ thống: Giao dịch đã bị hủy bỏ.';
    END;

    -- Bắt đầu giao dịch
    START TRANSACTION;

    -- 1. Lấy thông tin sản phẩm và khóa dòng
    SELECT stock, price INTO v_stock, v_price 
    FROM Products 
    WHERE product_id = p_product_id 
    FOR UPDATE;

    -- Kiểm tra điều kiện 1: Out of stock
    IF v_stock < p_quantity THEN
        SET p_message = 'Thất bại: Kho không đủ sản phẩm';
        ROLLBACK;
    ELSE
        -- 2. Lấy thông tin ví và khóa dòng
        SELECT balance, status INTO v_balance, v_status 
        FROM Wallets 
        WHERE patient_id = p_patient_id 
        FOR UPDATE;

        -- Kiểm tra điều kiện 2: Locked Account
        IF v_status = 'Inactive' THEN
            SET p_message = 'Thất bại: Ví đang bị khóa';
            ROLLBACK;
        ELSE
            -- Tính tổng tiền
            SET v_total_cost = p_quantity * v_price;

            -- Kiểm tra điều kiện 3: Insufficient funds
            IF v_balance < v_total_cost THEN
                SET p_message = 'Thất bại: Số dư ví không đủ';
                ROLLBACK;
            ELSE
                -- CẬP NHẬT DỮ LIỆU NẾU HỢP LỆ
                UPDATE Products 
                SET stock = stock - p_quantity 
                WHERE product_id = p_product_id;

                UPDATE Wallets 
                SET balance = balance - v_total_cost 
                WHERE patient_id = p_patient_id;

                -- Xác nhận thành công
                SET p_message = 'Thành công: Đã xử lý đơn hàng';
                COMMIT;
            END IF;
        END IF;
    END IF;

END //

DELIMITER ;
-- KỊCH BẢN 1: Mua hàng hợp lệ 
-- Bệnh nhân 1 (Ví 500k, Active) mua 1 Sản phẩm 2 (Giá 450k, tồn 15)
CALL ProcessEquipmentPurchase(1, 2, 1, @msg1);
SELECT @msg1 AS 'Test_1_HopLe'; 
-- KẾT QUẢ MONG ĐỢI: "Thành công: Đã xử lý đơn hàng"

-- KỊCH BẢN 2: Lỗi Out of stock
-- Bệnh nhân 1 (Ví còn 50k sau lần mua trước) muốn mua 50 Sản phẩm 1 (Tồn kho chỉ có 20)
CALL ProcessEquipmentPurchase(1, 1, 50, @msg2);
SELECT @msg2 AS 'Test_2_HetHang';
-- KẾT QUẢ MONG ĐỢI: "Thất bại: Kho không đủ sản phẩm"

-- KỊCH BẢN 3: Lỗi Insufficient funds
-- Bệnh nhân 2 (Ví 50k, Active) muốn mua 1 Sản phẩm 1 (Giá 850k)
CALL ProcessEquipmentPurchase(2, 1, 1, @msg3);
SELECT @msg3 AS 'Test_3_ThieuTien';
-- KẾT QUẢ MONG ĐỢI: "Thất bại: Số dư ví không đủ"

-- KỊCH BẢN 4: Lỗi Locked Account
-- Bệnh nhân 3 (Ví 1 triệu, Inactive) muốn mua 1 Sản phẩm 2 (Giá 450k)
CALL ProcessEquipmentPurchase(3, 2, 1, @msg4);
SELECT @msg4 AS 'Test_4_ViKhoa';
-- KẾT QUẢ MONG ĐỢI: "Thất bại: Ví đang bị khóa"