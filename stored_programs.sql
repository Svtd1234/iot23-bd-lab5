USE solar_monitoring;

DROP PROCEDURE IF EXISTS sp_add_owner;
DROP PROCEDURE IF EXISTS sp_link_owner_to_station;
DROP PROCEDURE IF EXISTS sp_insert_noname_batch;
DROP PROCEDURE IF EXISTS sp_panel_power_stat;
DROP PROCEDURE IF EXISTS sp_panel_power_stats;
DROP PROCEDURE IF EXISTS sp_split_owners_random;
DROP FUNCTION IF EXISTS fn_panel_power_stat;

DROP TRIGGER IF EXISTS tr_visits_bi_station_exists;
DROP TRIGGER IF EXISTS tr_visits_bu_station_exists;
DROP TRIGGER IF EXISTS tr_stations_bd_has_visits;
DROP TRIGGER IF EXISTS tr_visits_bi_work_order;
DROP TRIGGER IF EXISTS tr_visits_bu_work_order;
DROP TRIGGER IF EXISTS tr_owners_ad_log;
DROP TRIGGER IF EXISTS tr_stations_au_log;

DROP TABLE IF EXISTS maintenance_visits;
DROP TABLE IF EXISTS owners_delete_log;
DROP TABLE IF EXISTS stations_update_log;

CREATE TABLE maintenance_visits (
    visit_id    INT AUTO_INCREMENT PRIMARY KEY,
    station_id  INT NOT NULL,
    visit_date  DATE NOT NULL,
    technician  VARCHAR(100) NOT NULL,
    work_order  VARCHAR(12) NOT NULL,
    description VARCHAR(255),
    UNIQUE KEY uq_visit_work_order (work_order),
    INDEX idx_visits_station (station_id)
) ENGINE = InnoDB;

CREATE TABLE owners_delete_log (
    log_id      INT AUTO_INCREMENT PRIMARY KEY,
    owner_id    INT NOT NULL,
    first_name  VARCHAR(100),
    last_name   VARCHAR(100),
    phone       VARCHAR(20),
    deleted_at  DATETIME NOT NULL
) ENGINE = InnoDB;

CREATE TABLE stations_update_log (
    log_id        INT AUTO_INCREMENT PRIMARY KEY,
    station_id    INT NOT NULL,
    old_name      VARCHAR(150),
    new_name      VARCHAR(150),
    old_status    VARCHAR(20),
    new_status    VARCHAR(20),
    changed_at    DATETIME NOT NULL
) ENGINE = InnoDB;

DELIMITER $$

CREATE TRIGGER tr_visits_bi_station_exists
BEFORE INSERT ON maintenance_visits
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM stations WHERE station_id = NEW.station_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Станції з таким station_id не існує';
    END IF;
END$$

CREATE TRIGGER tr_visits_bu_station_exists
BEFORE UPDATE ON maintenance_visits
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM stations WHERE station_id = NEW.station_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Станції з таким station_id не існує';
    END IF;
END$$

CREATE TRIGGER tr_stations_bd_has_visits
BEFORE DELETE ON stations
FOR EACH ROW
BEGIN
    IF EXISTS (SELECT 1 FROM maintenance_visits WHERE station_id = OLD.station_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Неможливо видалити станцію, для неї є записи в maintenance_visits';
    END IF;
END$$

CREATE TRIGGER tr_visits_bi_work_order
BEFORE INSERT ON maintenance_visits
FOR EACH ROW
BEGIN
    IF NEW.work_order COLLATE utf8mb4_bin NOT REGEXP '^[A-LN-QS-Z]{2}-[0-9]{3}-[0-9]{2}$' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'work_order має формат XX-999-99, де X це велика латинська літера, крім M і R';
    END IF;
END$$

CREATE TRIGGER tr_visits_bu_work_order
BEFORE UPDATE ON maintenance_visits
FOR EACH ROW
BEGIN
    IF NEW.work_order COLLATE utf8mb4_bin NOT REGEXP '^[A-LN-QS-Z]{2}-[0-9]{3}-[0-9]{2}$' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'work_order має формат XX-999-99, де X це велика латинська літера, крім M і R';
    END IF;
END$$

CREATE TRIGGER tr_owners_ad_log
AFTER DELETE ON owners
FOR EACH ROW
BEGIN
    INSERT INTO owners_delete_log (owner_id, first_name, last_name, phone, deleted_at)
    VALUES (OLD.owner_id, OLD.first_name, OLD.last_name, OLD.phone, NOW());
END$$

CREATE TRIGGER tr_stations_au_log
AFTER UPDATE ON stations
FOR EACH ROW
BEGIN
    INSERT INTO stations_update_log
        (station_id, old_name, new_name, old_status, new_status, changed_at)
    VALUES
        (OLD.station_id, OLD.station_name, NEW.station_name, OLD.status, NEW.status, NOW());
END$$

CREATE PROCEDURE sp_add_owner(
    IN p_first_name  VARCHAR(100),
    IN p_last_name   VARCHAR(100),
    IN p_phone       VARCHAR(20),
    IN p_email       VARCHAR(150),
    IN p_passport_no VARCHAR(30))
BEGIN
    INSERT INTO owners (first_name, last_name, phone, email, passport_no)
    VALUES (p_first_name, p_last_name, p_phone, p_email, p_passport_no);
    SELECT LAST_INSERT_ID() AS owner_id;
END$$

CREATE PROCEDURE sp_link_owner_to_station(
    IN p_first_name   VARCHAR(100),
    IN p_last_name    VARCHAR(100),
    IN p_station_name VARCHAR(150),
    IN p_share        DECIMAL(5,2),
    IN p_since_date   DATE)
BEGIN
    DECLARE v_owner_id   INT DEFAULT NULL;
    DECLARE v_station_id INT DEFAULT NULL;

    SELECT owner_id INTO v_owner_id
    FROM owners
    WHERE first_name = p_first_name AND last_name = p_last_name
    LIMIT 1;

    SELECT station_id INTO v_station_id
    FROM stations
    WHERE station_name = p_station_name
    LIMIT 1;

    IF v_owner_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Власника з таким ім''ям та прізвищем не знайдено';
    END IF;
    IF v_station_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Станції з такою назвою не знайдено';
    END IF;

    INSERT INTO station_owners (station_id, owner_id, ownership_share, since_date)
    VALUES (v_station_id, v_owner_id, p_share, p_since_date);

    SELECT v_station_id AS station_id, v_owner_id AS owner_id;
END$$

CREATE PROCEDURE sp_insert_noname_batch()
BEGIN
    DECLARE v_start INT;
    DECLARE v_i INT DEFAULT 0;

    SELECT COALESCE(MAX(CAST(SUBSTRING(manufacturer, 7) AS UNSIGNED)), 0) + 1
    INTO v_start
    FROM panel_types
    WHERE manufacturer REGEXP '^Noname[0-9]+$';

    WHILE v_i < 10 DO
        INSERT INTO panel_types (manufacturer, model, nominal_power_w, is_adjustable, warranty_years)
        VALUES (CONCAT('Noname', v_start + v_i), 'Generic', 300 + v_i * 10, FALSE, 5);
        SET v_i = v_i + 1;
    END WHILE;

    SELECT panel_type_id, manufacturer, model, nominal_power_w
    FROM panel_types
    WHERE manufacturer REGEXP '^Noname[0-9]+$'
      AND CAST(SUBSTRING(manufacturer, 7) AS UNSIGNED) >= v_start
    ORDER BY panel_type_id;
END$$

CREATE FUNCTION fn_panel_power_stat(p_func VARCHAR(3))
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_result DECIMAL(12,2);
    SET p_func = UPPER(p_func);
    IF p_func = 'MAX' THEN
        SELECT MAX(nominal_power_w) INTO v_result FROM panel_types;
    ELSEIF p_func = 'MIN' THEN
        SELECT MIN(nominal_power_w) INTO v_result FROM panel_types;
    ELSEIF p_func = 'SUM' THEN
        SELECT SUM(nominal_power_w) INTO v_result FROM panel_types;
    ELSEIF p_func = 'AVG' THEN
        SELECT AVG(nominal_power_w) INTO v_result FROM panel_types;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Допустимі значення функції: MAX, MIN, SUM, AVG';
    END IF;
    RETURN v_result;
END$$

CREATE PROCEDURE sp_panel_power_stat(IN p_func VARCHAR(3))
BEGIN
    SELECT UPPER(p_func) AS func, fn_panel_power_stat(p_func) AS value;
END$$

CREATE PROCEDURE sp_panel_power_stats()
BEGIN
    SELECT fn_panel_power_stat('MAX') AS max_power_w,
           fn_panel_power_stat('MIN') AS min_power_w,
           fn_panel_power_stat('SUM') AS sum_power_w,
           fn_panel_power_stat('AVG') AS avg_power_w;
END$$

CREATE PROCEDURE sp_split_owners_random()
BEGIN
    DECLARE v_done     INT DEFAULT 0;
    DECLARE v_owner_id INT;
    DECLARE v_stamp    VARCHAR(30);
    DECLARE v_table_a  VARCHAR(80);
    DECLARE v_table_b  VARCHAR(80);
    DECLARE v_target   VARCHAR(80);
    DECLARE v_count_a  INT DEFAULT 0;
    DECLARE v_count_b  INT DEFAULT 0;

    DECLARE cur CURSOR FOR SELECT owner_id FROM owners ORDER BY owner_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_stamp   = DATE_FORMAT(NOW(6), '%Y%m%d_%H%i%s_%f');
    SET v_table_a = CONCAT('owners_', v_stamp, '_a');
    SET v_table_b = CONCAT('owners_', v_stamp, '_b');

    SET @ddl = CONCAT('CREATE TABLE ', v_table_a, ' LIKE owners');
    PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;
    SET @ddl = CONCAT('CREATE TABLE ', v_table_b, ' LIKE owners');
    PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

    OPEN cur;
    read_loop: LOOP
        FETCH cur INTO v_owner_id;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        IF RAND() < 0.5 THEN
            SET v_target = v_table_a;
            SET v_count_a = v_count_a + 1;
        ELSE
            SET v_target = v_table_b;
            SET v_count_b = v_count_b + 1;
        END IF;

        SET @dml = CONCAT('INSERT INTO ', v_target, ' SELECT * FROM owners WHERE owner_id = ', v_owner_id);
        PREPARE stmt FROM @dml; EXECUTE stmt; DEALLOCATE PREPARE stmt;
    END LOOP;
    CLOSE cur;

    SELECT v_table_a AS table_name, v_count_a AS rows_copied
    UNION ALL
    SELECT v_table_b, v_count_b;
END$$

DELIMITER ;
