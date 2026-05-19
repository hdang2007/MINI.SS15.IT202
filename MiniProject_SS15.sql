DROP DATABASE IF EXISTS mini_social;
CREATE DATABASE mini_social;
USE mini_social;

-- 1. BẢNG USERS
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. BẢNG POSTS
CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- 3. BẢNG COMMENTS
CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts(post_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- 4. BẢNG LIKES
CREATE TABLE likes (
    like_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id)
);

-- 5. BẢNG FRIENDS
CREATE TABLE friends (
    friendship_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    friend_id INT,
    status VARCHAR(20) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (friend_id) REFERENCES users(user_id)
);

-- 6. VIEW THÔNG TIN NGƯỜI DÙNG
CREATE VIEW view_user_info AS
SELECT user_id, username, email, created_at
FROM users;

-- 7. PROCEDURE ĐĂNG KÝ USER
DELIMITER $$

CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    IF EXISTS (
        SELECT * FROM users
        WHERE username = p_username OR email = p_email
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username hoặc Email đã tồn tại';
    ELSE
        INSERT INTO users(username, password, email)
        VALUES (p_username, p_password, p_email);
    END IF;
END$$

DELIMITER ;

-- 8. TRIGGER TĂNG LIKE_COUNT
DELIMITER $$

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END$$

DELIMITER ;

-- 9. TRIGGER GIẢM LIKE_COUNT
DELIMITER $$

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count - 1
    WHERE post_id = OLD.post_id
      AND like_count > 0;
END$$

DELIMITER ;

-- 10. TRIGGER TĂNG COMMENT_COUNT
DELIMITER $$

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;
END$$

DELIMITER ;

-- 11. TRIGGER GIẢM COMMENT_COUNT
DELIMITER $$

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count = comment_count - 1
    WHERE post_id = OLD.post_id
      AND comment_count > 0;
END$$

DELIMITER ;

-- 12. TRIGGER KIỂM TRA KẾT BẠN
DELIMITER $$

CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
    IF NEW.user_id = NEW.friend_id THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Không thể tự kết bạn';
    END IF;
END$$

DELIMITER ;

-- 13. PROCEDURE THỐNG KÊ HOẠT ĐỘNG
DELIMITER $$

CREATE PROCEDURE sp_user_activity_report()
BEGIN
    SELECT
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments
    FROM users u
    LEFT JOIN posts p ON u.user_id = p.user_id
    LEFT JOIN likes l ON p.post_id = l.post_id
    LEFT JOIN comments c ON p.post_id = c.post_id
    GROUP BY u.user_id, u.username;
END$$

DELIMITER ;

-- 14. PROCEDURE XÓA USER (TRANSACTION)
DELIMITER $$

CREATE PROCEDURE sp_delete_user(IN p_user_id INT)
BEGIN
    IF NOT EXISTS (
        SELECT *
        FROM users
        WHERE user_id = p_user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Người dùng không tồn tại';
    ELSE
        START TRANSACTION;
        DELETE FROM likes
        WHERE user_id = p_user_id;

        DELETE FROM comments
        WHERE user_id = p_user_id;

        DELETE FROM friends
        WHERE user_id = p_user_id
           OR friend_id = p_user_id;

        DELETE FROM posts
        WHERE user_id = p_user_id;

        DELETE FROM users
        WHERE user_id = p_user_id;

        COMMIT;
    END IF;
END$$

DELIMITER ;

-- 15. DỮ LIỆU MẪU
CALL sp_add_user('alice', '123456', 'alice@gmail.com');
CALL sp_add_user('bob', '123456', 'bob@gmail.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Xin chào mọi người!'),
(2, 'Đang học MySQL.');

INSERT INTO likes(user_id, post_id)
VALUES (2, 1);

INSERT INTO comments(post_id, user_id, content)
VALUES (2, 1, 'Hay quá!');

INSERT INTO friends(user_id, friend_id, status)
VALUES (1, 2, 'accepted');

-- 16. KIỂM TRA
SELECT * FROM view_user_info;
CALL sp_user_activity_report();
SELECT * FROM posts;