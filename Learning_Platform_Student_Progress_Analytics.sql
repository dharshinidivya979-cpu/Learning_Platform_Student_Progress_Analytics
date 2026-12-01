/* =====================================================================
   LEARNING PLATFORM & STUDENT PROGRESS ANALYTICS  -  MySQL 8.0+
   SINGLE PROJECT FILE
   Sections : 1 Schema / Indexes / Triggers / Functions / Procedures / Views / Data
              2 Reports
              3 Workflow demo (runs the procedures end to end)
              4 Expected-error tests (commented out)
   HOW TO RUN : MySQL Workbench -> open this file -> lightning bolt
                (Execute All, Ctrl+Shift+Enter). Results show in several tabs.
   WARNING    : Drops and re-creates the database learning_db on every run.
   ===================================================================== */

DROP DATABASE IF EXISTS learning_db;
CREATE DATABASE learning_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE learning_db;

-- Workbench "safe update mode" can block UPDATEs (error 1175)
SET SQL_SAFE_UPDATES = 0;

/* =====================================================================
   1. TABLES
   ===================================================================== */

CREATE TABLE Students (
    student_id  INT AUTO_INCREMENT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(100) NOT NULL UNIQUE,
    country     VARCHAR(50)  DEFAULT 'India',
    joined_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE Trainers (
    trainer_id  INT AUTO_INCREMENT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(100) NOT NULL UNIQUE,
    expertise   VARCHAR(100),
    joined_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE Courses (
    course_id           INT AUTO_INCREMENT PRIMARY KEY,
    course_code         VARCHAR(20)  NOT NULL UNIQUE,
    title               VARCHAR(150) NOT NULL,
    level               ENUM('BEGINNER','INTERMEDIATE','ADVANCED') NOT NULL DEFAULT 'BEGINNER',
    price               DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (price >= 0),
    min_completion_pct  DECIMAL(5,2)  NOT NULL DEFAULT 80
                        CHECK (min_completion_pct BETWEEN 0 AND 100),
    status              ENUM('DRAFT','PUBLISHED','ARCHIVED') NOT NULL DEFAULT 'DRAFT',
    created_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- MANY-TO-MANY: a course can have several trainers, a trainer can teach several courses
CREATE TABLE Course_Trainers (
    course_id   INT NOT NULL,
    trainer_id  INT NOT NULL,
    role        ENUM('LEAD','ASSISTANT') NOT NULL DEFAULT 'LEAD',
    PRIMARY KEY (course_id, trainer_id),
    CONSTRAINT fk_ct_course  FOREIGN KEY (course_id)  REFERENCES Courses(course_id),
    CONSTRAINT fk_ct_trainer FOREIGN KEY (trainer_id) REFERENCES Trainers(trainer_id)
) ENGINE=InnoDB;

CREATE TABLE Course_Topics (
    topic_id     INT AUTO_INCREMENT PRIMARY KEY,
    course_id    INT NOT NULL,
    topic_title  VARCHAR(150) NOT NULL,
    sort_order   INT NOT NULL,
    UNIQUE KEY uq_topic_order (course_id, sort_order),
    CONSTRAINT fk_topic_course FOREIGN KEY (course_id) REFERENCES Courses(course_id)
) ENGINE=InnoDB;

CREATE TABLE Lessons (
    lesson_id     INT AUTO_INCREMENT PRIMARY KEY,
    topic_id      INT NOT NULL,
    lesson_title  VARCHAR(150) NOT NULL,
    duration_min  INT NOT NULL CHECK (duration_min > 0),
    sort_order    INT NOT NULL,
    is_mandatory  TINYINT(1) NOT NULL DEFAULT 1,
    UNIQUE KEY uq_lesson_order (topic_id, sort_order),
    CONSTRAINT fk_lesson_topic FOREIGN KEY (topic_id) REFERENCES Course_Topics(topic_id)
) ENGINE=InnoDB;

-- MANY-TO-MANY: students <-> courses
CREATE TABLE Enrollments (
    enrollment_id INT AUTO_INCREMENT PRIMARY KEY,
    student_id    INT NOT NULL,
    course_id     INT NOT NULL,
    enrolled_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status        ENUM('ACTIVE','COMPLETED','DROPPED') NOT NULL DEFAULT 'ACTIVE',
    completed_at  DATETIME NULL,
    UNIQUE KEY uq_student_course (student_id, course_id),
    CONSTRAINT fk_enr_student FOREIGN KEY (student_id) REFERENCES Students(student_id),
    CONSTRAINT fk_enr_course  FOREIGN KEY (course_id)  REFERENCES Courses(course_id)
) ENGINE=InnoDB;

CREATE TABLE Lesson_Progress (
    progress_id    INT AUTO_INCREMENT PRIMARY KEY,
    enrollment_id  INT NOT NULL,
    lesson_id      INT NOT NULL,
    status         ENUM('NOT_STARTED','IN_PROGRESS','COMPLETED') NOT NULL DEFAULT 'NOT_STARTED',
    time_spent_min INT NOT NULL DEFAULT 0 CHECK (time_spent_min >= 0),
    completed_at   DATETIME NULL,
    UNIQUE KEY uq_enr_lesson (enrollment_id, lesson_id),
    CONSTRAINT fk_lp_enr    FOREIGN KEY (enrollment_id) REFERENCES Enrollments(enrollment_id),
    CONSTRAINT fk_lp_lesson FOREIGN KEY (lesson_id)     REFERENCES Lessons(lesson_id)
) ENGINE=InnoDB;

CREATE TABLE Assessments (
    assessment_id   INT AUTO_INCREMENT PRIMARY KEY,
    course_id       INT NOT NULL,
    title           VARCHAR(150) NOT NULL,
    assessment_type ENUM('QUIZ','FINAL_EXAM') NOT NULL,
    max_score       DECIMAL(5,2) NOT NULL DEFAULT 100,
    pass_score      DECIMAL(5,2) NOT NULL,
    is_required     TINYINT(1)   NOT NULL DEFAULT 1,
    max_attempts    INT          NOT NULL DEFAULT 3,
    CONSTRAINT chk_assess_pass CHECK (pass_score <= max_score),
    CONSTRAINT fk_assess_course FOREIGN KEY (course_id) REFERENCES Courses(course_id)
) ENGINE=InnoDB;

-- attempt_no and passed are filled automatically by a trigger
CREATE TABLE Attempts (
    attempt_id     INT AUTO_INCREMENT PRIMARY KEY,
    enrollment_id  INT NOT NULL,
    assessment_id  INT NOT NULL,
    attempt_no     INT NOT NULL DEFAULT 1,
    score          DECIMAL(5,2) NOT NULL,
    passed         TINYINT(1) NOT NULL DEFAULT 0,
    attempted_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_attempt (enrollment_id, assessment_id, attempt_no),
    CONSTRAINT fk_att_enr    FOREIGN KEY (enrollment_id) REFERENCES Enrollments(enrollment_id),
    CONSTRAINT fk_att_assess FOREIGN KEY (assessment_id) REFERENCES Assessments(assessment_id)
) ENGINE=InnoDB;

CREATE TABLE Certificates (
    certificate_id   INT AUTO_INCREMENT PRIMARY KEY,
    enrollment_id    INT NOT NULL UNIQUE,
    certificate_code VARCHAR(30) NOT NULL UNIQUE,
    issued_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cert_enr FOREIGN KEY (enrollment_id) REFERENCES Enrollments(enrollment_id)
) ENGINE=InnoDB;

CREATE TABLE Payments (
    payment_id    INT AUTO_INCREMENT PRIMARY KEY,
    enrollment_id INT NOT NULL,
    amount        DECIMAL(10,2) NOT NULL CHECK (amount > 0),
    method        ENUM('CARD','UPI','NETBANKING','WALLET') NOT NULL,
    status        ENUM('SUCCESS','FAILED','REFUNDED') NOT NULL DEFAULT 'SUCCESS',
    paid_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_pay_enr FOREIGN KEY (enrollment_id) REFERENCES Enrollments(enrollment_id)
) ENGINE=InnoDB;

/* =====================================================================
   2. INDEXES (foreign keys and UNIQUE keys already create their own)
   ===================================================================== */
CREATE INDEX idx_student_name   ON Students (last_name, first_name);
CREATE INDEX idx_enr_course     ON Enrollments (course_id, status);
CREATE INDEX idx_enr_date       ON Enrollments (enrolled_at);
CREATE INDEX idx_lp_status      ON Lesson_Progress (enrollment_id, status);
CREATE INDEX idx_att_assess     ON Attempts (assessment_id, passed);
CREATE INDEX idx_pay_status     ON Payments (status, paid_at);
CREATE INDEX idx_cert_issued    ON Certificates (issued_at);

/* =====================================================================
   3. FUNCTIONS, TRIGGERS, PROCEDURES
   ===================================================================== */
DELIMITER $$

-- 3.1 Progress % of one enrollment (completed lessons / all lessons)
CREATE FUNCTION fn_progress_pct(p_enrollment_id INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE v_course INT;
    DECLARE v_total  INT DEFAULT 0;
    DECLARE v_done   INT DEFAULT 0;

    SELECT course_id INTO v_course FROM Enrollments WHERE enrollment_id = p_enrollment_id;

    SELECT COUNT(*) INTO v_total
    FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
    WHERE t.course_id = v_course;

    SELECT COUNT(*) INTO v_done
    FROM Lesson_Progress WHERE enrollment_id = p_enrollment_id AND status = 'COMPLETED';

    IF v_total = 0 THEN
        RETURN 0;
    END IF;
    RETURN ROUND(100 * v_done / v_total, 2);
END$$

-- 3.2 COMPLETION RULES. Returns 1 only when ALL four rules are met:
--     R1 every mandatory lesson completed
--     R2 overall progress >= course.min_completion_pct
--     R3 every required assessment passed at least once
--     R4 course fully paid (successful payments >= price)
CREATE FUNCTION fn_is_eligible(p_enrollment_id INT)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    DECLARE v_course      INT;
    DECLARE v_status      VARCHAR(15);
    DECLARE v_min         DECIMAL(5,2);
    DECLARE v_price       DECIMAL(10,2);
    DECLARE v_total       INT DEFAULT 0;
    DECLARE v_mand_total  INT DEFAULT 0;
    DECLARE v_done        INT DEFAULT 0;
    DECLARE v_mand_done   INT DEFAULT 0;
    DECLARE v_req_total   INT DEFAULT 0;
    DECLARE v_req_passed  INT DEFAULT 0;
    DECLARE v_paid        DECIMAL(12,2) DEFAULT 0;

    SELECT course_id, status INTO v_course, v_status
    FROM Enrollments WHERE enrollment_id = p_enrollment_id;

    IF v_course IS NULL OR v_status = 'DROPPED' THEN
        RETURN 0;
    END IF;

    SELECT min_completion_pct, price INTO v_min, v_price
    FROM Courses WHERE course_id = v_course;

    SELECT COUNT(*), COALESCE(SUM(l.is_mandatory), 0) INTO v_total, v_mand_total
    FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
    WHERE t.course_id = v_course;

    IF v_total = 0 THEN
        RETURN 0;
    END IF;

    SELECT COUNT(*), COALESCE(SUM(l.is_mandatory), 0) INTO v_done, v_mand_done
    FROM Lesson_Progress lp JOIN Lessons l ON l.lesson_id = lp.lesson_id
    WHERE lp.enrollment_id = p_enrollment_id AND lp.status = 'COMPLETED';

    SELECT COUNT(*) INTO v_req_total
    FROM Assessments WHERE course_id = v_course AND is_required = 1;

    SELECT COUNT(DISTINCT a.assessment_id) INTO v_req_passed
    FROM Attempts att JOIN Assessments a ON a.assessment_id = att.assessment_id
    WHERE att.enrollment_id = p_enrollment_id AND a.is_required = 1 AND att.passed = 1;

    SELECT COALESCE(SUM(amount), 0) INTO v_paid
    FROM Payments WHERE enrollment_id = p_enrollment_id AND status = 'SUCCESS';

    IF v_mand_done  >= v_mand_total
       AND (100 * v_done / v_total) >= v_min
       AND v_req_passed >= v_req_total
       AND v_paid >= v_price THEN
        RETURN 1;
    END IF;
    RETURN 0;
END$$

-- 3.3 TRIGGER: only PUBLISHED courses accept enrollments
CREATE TRIGGER trg_enroll_before_insert
BEFORE INSERT ON Enrollments
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(15);
    SELECT status INTO v_status FROM Courses WHERE course_id = NEW.course_id;
    IF v_status IS NULL OR v_status <> 'PUBLISHED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Course is not open for enrollment';
    END IF;
END$$

-- 3.4 TRIGGER: a dropped enrollment cannot be reactivated
CREATE TRIGGER trg_enroll_before_update
BEFORE UPDATE ON Enrollments
FOR EACH ROW
BEGIN
    IF OLD.status = 'DROPPED' AND NEW.status <> 'DROPPED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A dropped enrollment cannot be reactivated';
    END IF;
END$$

-- 3.5 TRIGGER: lesson must belong to the enrolled course; stamps completed_at
CREATE TRIGGER trg_progress_before_insert
BEFORE INSERT ON Lesson_Progress
FOR EACH ROW
BEGIN
    DECLARE v_lesson_course INT;
    DECLARE v_enr_course    INT;

    SELECT t.course_id INTO v_lesson_course
    FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
    WHERE l.lesson_id = NEW.lesson_id;

    SELECT course_id INTO v_enr_course
    FROM Enrollments WHERE enrollment_id = NEW.enrollment_id;

    IF v_lesson_course IS NULL OR v_enr_course IS NULL OR v_lesson_course <> v_enr_course THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lesson does not belong to the enrolled course';
    END IF;

    IF NEW.status = 'COMPLETED' AND NEW.completed_at IS NULL THEN
        SET NEW.completed_at = NOW();
    END IF;
END$$

CREATE TRIGGER trg_progress_before_update
BEFORE UPDATE ON Lesson_Progress
FOR EACH ROW
BEGIN
    IF NEW.status = 'COMPLETED' AND NEW.completed_at IS NULL THEN
        SET NEW.completed_at = NOW();
    END IF;
    IF NEW.status <> 'COMPLETED' THEN
        SET NEW.completed_at = NULL;
    END IF;
END$$

-- 3.6 TRIGGER: validates an attempt, numbers it, decides pass/fail
CREATE TRIGGER trg_attempt_before_insert
BEFORE INSERT ON Attempts
FOR EACH ROW
BEGIN
    DECLARE v_enr_course  INT;
    DECLARE v_enr_status  VARCHAR(15);
    DECLARE v_ass_course  INT;
    DECLARE v_max_att     INT;
    DECLARE v_pass        DECIMAL(5,2);
    DECLARE v_max_score   DECIMAL(5,2);
    DECLARE v_next_no     INT;

    SELECT course_id, status INTO v_enr_course, v_enr_status
    FROM Enrollments WHERE enrollment_id = NEW.enrollment_id;

    SELECT course_id, max_attempts, pass_score, max_score
      INTO v_ass_course, v_max_att, v_pass, v_max_score
    FROM Assessments WHERE assessment_id = NEW.assessment_id;

    IF v_enr_course IS NULL OR v_ass_course IS NULL OR v_enr_course <> v_ass_course THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Assessment does not belong to the enrolled course';
    END IF;
    IF v_enr_status = 'DROPPED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment was dropped';
    END IF;
    IF NEW.score < 0 OR NEW.score > v_max_score THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Score is outside the allowed range';
    END IF;

    SELECT COALESCE(MAX(attempt_no), 0) + 1 INTO v_next_no
    FROM Attempts
    WHERE enrollment_id = NEW.enrollment_id AND assessment_id = NEW.assessment_id;

    IF v_next_no > v_max_att THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Maximum number of attempts reached';
    END IF;

    SET NEW.attempt_no = v_next_no;
    SET NEW.passed     = IF(NEW.score >= v_pass, 1, 0);
END$$

-- 3.7 TRIGGER: certificates can only be created for eligible enrollments
CREATE TRIGGER trg_cert_before_insert
BEFORE INSERT ON Certificates
FOR EACH ROW
BEGIN
    IF fn_is_eligible(NEW.enrollment_id) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student has not met all completion rules';
    END IF;
END$$

-- 3.8 TRIGGER: successful payments cannot exceed the course price
CREATE TRIGGER trg_payment_before_insert
BEFORE INSERT ON Payments
FOR EACH ROW
BEGIN
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_paid  DECIMAL(12,2);

    IF NEW.status = 'SUCCESS' THEN
        SELECT c.price INTO v_price
        FROM Enrollments e JOIN Courses c ON c.course_id = e.course_id
        WHERE e.enrollment_id = NEW.enrollment_id;

        SELECT COALESCE(SUM(amount), 0) INTO v_paid
        FROM Payments WHERE enrollment_id = NEW.enrollment_id AND status = 'SUCCESS';

        IF v_price IS NULL OR v_paid + NEW.amount > v_price THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment exceeds the course price';
        END IF;
    END IF;
END$$

/* ---------------------------------------------------------------------
   PROCEDURES (every multi-step workflow is one transaction)
   --------------------------------------------------------------------- */

-- 3.9 Enroll + pay + create progress rows for every lesson
CREATE PROCEDURE sp_enroll_student(
    IN  p_student_id INT,
    IN  p_course_id  INT,
    IN  p_method     VARCHAR(15),
    OUT p_enrollment_id INT)
BEGIN
    DECLARE v_price  DECIMAL(10,2);
    DECLARE v_status VARCHAR(15);
    DECLARE v_cnt    INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT COUNT(*) INTO v_cnt FROM Students WHERE student_id = p_student_id;
    IF v_cnt = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student not found';
    END IF;

    SELECT price, status INTO v_price, v_status FROM Courses WHERE course_id = p_course_id;
    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Course not found';
    END IF;
    IF v_status <> 'PUBLISHED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Course is not open for enrollment';
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM Enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_cnt > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student is already enrolled in this course';
    END IF;

    START TRANSACTION;

    INSERT INTO Enrollments (student_id, course_id, enrolled_at, status)
    VALUES (p_student_id, p_course_id, NOW(), 'ACTIVE');
    SET p_enrollment_id = LAST_INSERT_ID();

    IF v_price > 0 THEN
        INSERT INTO Payments (enrollment_id, amount, method, status, paid_at)
        VALUES (p_enrollment_id, v_price, p_method, 'SUCCESS', NOW());
    END IF;

    INSERT INTO Lesson_Progress (enrollment_id, lesson_id)
    SELECT p_enrollment_id, l.lesson_id
    FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
    WHERE t.course_id = p_course_id;

    COMMIT;
END$$

-- 3.10 Update one lesson's status and add study minutes
CREATE PROCEDURE sp_update_progress(
    IN p_enrollment_id INT,
    IN p_lesson_id     INT,
    IN p_status        VARCHAR(15),
    IN p_minutes       INT)
BEGIN
    DECLARE v_enr_status VARCHAR(15);
    DECLARE v_cnt        INT DEFAULT 0;

    IF p_status NOT IN ('NOT_STARTED','IN_PROGRESS','COMPLETED') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid lesson status';
    END IF;
    IF p_minutes < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Minutes cannot be negative';
    END IF;

    SELECT status INTO v_enr_status FROM Enrollments WHERE enrollment_id = p_enrollment_id;
    IF v_enr_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment not found';
    END IF;
    IF v_enr_status <> 'ACTIVE' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment is not active';
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM Lesson_Progress WHERE enrollment_id = p_enrollment_id AND lesson_id = p_lesson_id;
    IF v_cnt = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lesson does not belong to this enrollment';
    END IF;

    UPDATE Lesson_Progress
    SET status = p_status,
        time_spent_min = time_spent_min + p_minutes
    WHERE enrollment_id = p_enrollment_id AND lesson_id = p_lesson_id;

    SELECT p_enrollment_id AS enrollment_id,
           fn_progress_pct(p_enrollment_id) AS progress_pct;
END$$

-- 3.11 Record a quiz / exam attempt (trigger numbers it and decides pass/fail)
CREATE PROCEDURE sp_record_attempt(
    IN p_enrollment_id INT,
    IN p_assessment_id INT,
    IN p_score         DECIMAL(5,2))
BEGIN
    INSERT INTO Attempts (enrollment_id, assessment_id, score, attempted_at)
    VALUES (p_enrollment_id, p_assessment_id, p_score, NOW());

    SELECT attempt_id, enrollment_id, assessment_id, attempt_no, score, passed,
           fn_is_eligible(p_enrollment_id) AS eligible_for_certificate
    FROM Attempts
    WHERE attempt_id = LAST_INSERT_ID();
END$$

-- 3.12 Issue a certificate (checks the completion rules, completes the enrollment)
CREATE PROCEDURE sp_issue_certificate(IN p_enrollment_id INT)
BEGIN
    DECLARE v_status VARCHAR(15);
    DECLARE v_cnt    INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT status INTO v_status
    FROM Enrollments WHERE enrollment_id = p_enrollment_id FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment not found';
    END IF;
    IF v_status = 'DROPPED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment was dropped';
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM Certificates WHERE enrollment_id = p_enrollment_id;
    IF v_cnt > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Certificate already issued';
    END IF;

    IF fn_is_eligible(p_enrollment_id) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student has not met all completion rules';
    END IF;

    INSERT INTO Certificates (enrollment_id, certificate_code, issued_at)
    VALUES (p_enrollment_id, CONCAT('CERT-', LPAD(p_enrollment_id, 5, '0')), NOW());

    UPDATE Enrollments
    SET status = 'COMPLETED', completed_at = NOW()
    WHERE enrollment_id = p_enrollment_id;

    COMMIT;

    SELECT * FROM Certificates WHERE enrollment_id = p_enrollment_id;
END$$

-- 3.13 Drop an enrollment; full refund if the learner never completed a lesson
CREATE PROCEDURE sp_drop_enrollment(IN p_enrollment_id INT)
BEGIN
    DECLARE v_status VARCHAR(15);
    DECLARE v_done   INT DEFAULT 0;
    DECLARE v_refund DECIMAL(12,2) DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT status INTO v_status
    FROM Enrollments WHERE enrollment_id = p_enrollment_id FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment not found';
    END IF;
    IF v_status <> 'ACTIVE' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only ACTIVE enrollments can be dropped';
    END IF;

    SELECT COUNT(*) INTO v_done
    FROM Lesson_Progress WHERE enrollment_id = p_enrollment_id AND status = 'COMPLETED';

    IF v_done = 0 THEN
        SELECT COALESCE(SUM(amount), 0) INTO v_refund
        FROM Payments WHERE enrollment_id = p_enrollment_id AND status = 'SUCCESS';

        UPDATE Payments SET status = 'REFUNDED'
        WHERE enrollment_id = p_enrollment_id AND status = 'SUCCESS';
    END IF;

    UPDATE Enrollments SET status = 'DROPPED' WHERE enrollment_id = p_enrollment_id;

    COMMIT;

    SELECT p_enrollment_id AS enrollment_id, 'DROPPED' AS new_status, v_refund AS amount_refunded;
END$$

DELIMITER ;

/* =====================================================================
   4. VIEWS
   ===================================================================== */

-- 4.1 Progress and eligibility for every enrollment
CREATE OR REPLACE VIEW vw_enrollment_progress AS
SELECT e.enrollment_id,
       e.student_id,
       CONCAT(s.first_name, ' ', s.last_name)               AS student_name,
       e.course_id,
       c.course_code,
       c.title                                              AS course_title,
       e.status                                             AS enrollment_status,
       COALESCE(tl.total_lessons, 0)                        AS total_lessons,
       COALESCE(d.completed_lessons, 0)                     AS completed_lessons,
       ROUND(100 * COALESCE(d.completed_lessons, 0) / NULLIF(tl.total_lessons, 0), 2) AS progress_pct,
       fn_is_eligible(e.enrollment_id)                      AS eligible,
       (cert.certificate_id IS NOT NULL)                    AS certificate_issued
FROM Enrollments e
JOIN Students s ON s.student_id = e.student_id
JOIN Courses  c ON c.course_id  = e.course_id
LEFT JOIN (SELECT t.course_id, COUNT(*) AS total_lessons
           FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
           GROUP BY t.course_id) tl ON tl.course_id = e.course_id
LEFT JOIN (SELECT enrollment_id, COUNT(*) AS completed_lessons
           FROM Lesson_Progress WHERE status = 'COMPLETED'
           GROUP BY enrollment_id) d ON d.enrollment_id = e.enrollment_id
LEFT JOIN Certificates cert ON cert.enrollment_id = e.enrollment_id;

-- 4.2 One row per student
CREATE OR REPLACE VIEW vw_student_summary AS
SELECT s.student_id,
       CONCAT(s.first_name, ' ', s.last_name)  AS student_name,
       s.country,
       COUNT(ep.enrollment_id)                 AS enrollments,
       COALESCE(SUM(ep.enrollment_status = 'COMPLETED'), 0) AS completed_courses,
       COALESCE(SUM(ep.certificate_issued), 0) AS certificates,
       ROUND(AVG(ep.progress_pct), 2)          AS avg_progress_pct
FROM Students s
LEFT JOIN vw_enrollment_progress ep ON ep.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name, s.country;

-- 4.3 Money per course
CREATE OR REPLACE VIEW vw_course_revenue AS
SELECT c.course_id,
       c.course_code,
       c.title,
       c.price,
       COUNT(DISTINCT e.enrollment_id)                                          AS enrollments,
       COALESCE(SUM(CASE WHEN p.status = 'SUCCESS'  THEN p.amount END), 0)      AS collected_revenue,
       COALESCE(SUM(CASE WHEN p.status = 'REFUNDED' THEN p.amount END), 0)      AS refunded_amount,
       COALESCE(SUM(CASE WHEN p.status = 'FAILED'   THEN p.amount END), 0)      AS failed_amount
FROM Courses c
LEFT JOIN Enrollments e ON e.course_id = c.course_id
LEFT JOIN Payments p    ON p.enrollment_id = e.enrollment_id
GROUP BY c.course_id, c.course_code, c.title, c.price;

/* =====================================================================
   5. SAMPLE DATA
   ===================================================================== */

INSERT INTO Students (student_id, first_name, last_name, email, country, joined_at) VALUES
(1 ,'Arun'  ,'Kumar'  ,'arun.kumar@mail.com'  ,'India'    ,'2026-07-20 10:00:00'),
(2 ,'Priya' ,'Sharma' ,'priya.sharma@mail.com','India'    ,'2026-07-25 11:00:00'),
(3 ,'John'  ,'Smith'  ,'john.smith@mail.com'  ,'UK'       ,'2026-08-01 09:30:00'),
(4 ,'Meena' ,'Iyer'   ,'meena.iyer@mail.com'  ,'India'    ,'2026-08-10 14:00:00'),
(5 ,'Rahul' ,'Verma'  ,'rahul.verma@mail.com' ,'India'    ,'2026-08-15 16:00:00'),
(6 ,'Sara'  ,'Khan'   ,'sara.khan@mail.com'   ,'UAE'      ,'2026-09-01 12:00:00'),
(7 ,'David' ,'Lee'    ,'david.lee@mail.com'   ,'Singapore','2026-09-20 10:00:00'),
(8 ,'Anita' ,'Nair'   ,'anita.nair@mail.com'  ,'India'    ,'2026-09-28 10:00:00'),
(9 ,'Carlos','Diaz'   ,'carlos.diaz@mail.com' ,'Spain'    ,'2026-08-18 10:00:00'),
(10,'Fatima','Ali'    ,'fatima.ali@mail.com'  ,'UAE'      ,'2026-09-15 10:00:00');

INSERT INTO Trainers (trainer_id, first_name, last_name, email, expertise) VALUES
(1,'Vikram','Rao'   ,'vikram.rao@learn.com'   ,'Databases'),
(2,'Neha'  ,'Gupta' ,'neha.gupta@learn.com'   ,'Data Science'),
(3,'Ethan' ,'Brown' ,'ethan.brown@learn.com'  ,'Web Development'),
(4,'Lakshmi','Menon','lakshmi.menon@learn.com','Machine Learning');

INSERT INTO Courses (course_id, course_code, title, level, price, min_completion_pct, status) VALUES
(1,'SQL101'  ,'SQL Fundamentals'          ,'BEGINNER'    , 4999.00,80,'PUBLISHED'),
(2,'PY201'   ,'Python for Data Analysis'  ,'INTERMEDIATE', 7999.00,80,'PUBLISHED'),
(3,'WEB301'  ,'Full-Stack Web Development','ADVANCED'    , 9999.00,90,'PUBLISHED'),
(4,'DB100'   ,'Intro to Databases (Free)' ,'BEGINNER'    ,    0.00,80,'PUBLISHED'),
(5,'ML401'   ,'Machine Learning Basics'   ,'ADVANCED'    ,12999.00,80,'DRAFT');

-- many-to-many: courses <-> trainers
INSERT INTO Course_Trainers (course_id, trainer_id, role) VALUES
(1,1,'LEAD'),(1,2,'ASSISTANT'),
(2,2,'LEAD'),(2,3,'ASSISTANT'),
(3,3,'LEAD'),(3,1,'ASSISTANT'),
(4,1,'LEAD'),
(5,4,'LEAD');

INSERT INTO Course_Topics (topic_id, course_id, topic_title, sort_order) VALUES
(1,1,'Introduction to Databases',1),(2,1,'Querying with SELECT',2),
(3,2,'Python Basics',1),            (4,2,'Data with Pandas',2),
(5,3,'Frontend Foundations',1),     (6,3,'Backend Basics',2),
(7,4,'Database Concepts',1),        (8,4,'SQL Practice',2);

-- Lessons: ids 1-6 course 1, 7-12 course 2, 13-18 course 3, 19-24 course 4
-- the 3rd lesson of the 2nd topic of each course (id 6,12,18,24) is an optional bonus
INSERT INTO Lessons (lesson_id, topic_id, lesson_title, duration_min, sort_order, is_mandatory) VALUES
(1 ,1,'What is a Database?'      ,20,1,1),
(2 ,1,'Tables and Keys'          ,30,2,1),
(3 ,1,'Installing MySQL'         ,25,3,1),
(4 ,2,'SELECT and WHERE'         ,35,1,1),
(5 ,2,'Joins'                    ,40,2,1),
(6 ,2,'Bonus: Query Challenges'  ,30,3,0),
(7 ,3,'Variables and Types'      ,25,1,1),
(8 ,3,'Control Flow'             ,30,2,1),
(9 ,3,'Functions'                ,35,3,1),
(10,4,'DataFrames'               ,40,1,1),
(11,4,'Cleaning Data'           ,45,2,1),
(12,4,'Bonus: Kaggle Walkthrough',30,3,0),
(13,5,'HTML Essentials'          ,30,1,1),
(14,5,'CSS Layouts'              ,35,2,1),
(15,5,'JavaScript Basics'        ,45,3,1),
(16,6,'REST APIs'                ,40,1,1),
(17,6,'Databases for the Web'    ,40,2,1),
(18,6,'Bonus: Deployment Tips'   ,20,3,0),
(19,7,'ER Modelling'             ,30,1,1),
(20,7,'Normalization'            ,35,2,1),
(21,7,'Keys and Constraints'     ,25,3,1),
(22,8,'Basic Queries'            ,30,1,1),
(23,8,'Aggregations'             ,35,2,1),
(24,8,'Bonus: Practice Set'      ,30,3,0);

INSERT INTO Assessments (assessment_id, course_id, title, assessment_type, max_score, pass_score, is_required, max_attempts) VALUES
(1,1,'SQL Quiz'          ,'QUIZ'      ,100,60,1,3),
(2,1,'SQL Final Exam'    ,'FINAL_EXAM',100,70,1,3),
(3,2,'Python Quiz'       ,'QUIZ'      ,100,60,1,3),
(4,2,'Python Final Exam' ,'FINAL_EXAM',100,70,1,3),
(5,3,'Web Quiz'         ,'QUIZ'      ,100,60,1,3),
(6,3,'Web Final Exam'    ,'FINAL_EXAM',100,70,1,3),
(7,4,'Database Quiz'     ,'QUIZ'      ,100,60,1,3),
(8,4,'Database Final Exam','FINAL_EXAM',100,70,1,3);

INSERT INTO Enrollments (enrollment_id, student_id, course_id, enrolled_at, status) VALUES
(1 ,1,1,'2026-08-05 10:00:00','ACTIVE'),
(2 ,2,1,'2026-08-12 10:00:00','ACTIVE'),
(3 ,3,1,'2026-09-01 10:00:00','ACTIVE'),
(4 ,4,1,'2026-09-05 10:00:00','DROPPED'),
(5 ,1,2,'2026-09-10 10:00:00','ACTIVE'),
(6 ,5,2,'2026-09-15 10:00:00','ACTIVE'),
(7 ,6,2,'2026-10-02 10:00:00','ACTIVE'),
(8 ,2,3,'2026-10-05 10:00:00','ACTIVE'),
(9 ,7,3,'2026-10-12 10:00:00','ACTIVE'),
(10,8,3,'2026-11-01 10:00:00','ACTIVE'),
(11,9,4,'2026-08-20 10:00:00','ACTIVE'),
(12,10,4,'2026-09-25 10:00:00','ACTIVE'),
(13,3,4,'2026-10-18 10:00:00','ACTIVE'),
(14,5,1,'2026-10-20 10:00:00','ACTIVE'),
(15,6,1,'2026-11-10 10:00:00','ACTIVE');

-- Payments: full price for everyone except enrollment 4 (refunded) and 15 (part paid)
INSERT INTO Payments (enrollment_id, amount, method, status, paid_at)
SELECT e.enrollment_id, c.price,
       ELT(1 + MOD(e.enrollment_id, 4), 'CARD', 'UPI', 'NETBANKING', 'WALLET'),
       'SUCCESS', e.enrolled_at
FROM Enrollments e
JOIN Courses c ON c.course_id = e.course_id
WHERE c.price > 0 AND e.enrollment_id NOT IN (4, 15);

INSERT INTO Payments (enrollment_id, amount, method, status, paid_at) VALUES
(4 , 4999.00,'CARD','REFUNDED','2026-09-05 10:00:00'),
(15, 2000.00,'UPI' ,'SUCCESS' ,'2026-11-10 09:00:00'),
(10, 9999.00,'CARD','FAILED'  ,'2026-11-01 08:55:00');

-- Lesson progress: one NOT_STARTED row per enrollment x lesson of its course
INSERT INTO Lesson_Progress (enrollment_id, lesson_id)
SELECT e.enrollment_id, l.lesson_id
FROM Enrollments e
JOIN Course_Topics t ON t.course_id = e.course_id
JOIN Lessons l       ON l.topic_id  = t.topic_id;

-- done_upto = how many lessons (in order) each learner has completed
CREATE TEMPORARY TABLE tmp_plan (
    enrollment_id INT PRIMARY KEY,
    done_upto     INT NOT NULL
);
INSERT INTO tmp_plan (enrollment_id, done_upto) VALUES
(1,6),(2,5),(3,4),(4,0),(5,6),(6,5),(7,2),(8,6),
(9,5),(10,3),(11,6),(12,5),(13,6),(14,5),(15,3);

UPDATE Lesson_Progress lp
JOIN tmp_plan p   ON p.enrollment_id = lp.enrollment_id
JOIN Enrollments e ON e.enrollment_id = lp.enrollment_id
SET lp.status         = 'COMPLETED',
    lp.time_spent_min = 20 + 10 * MOD(lp.lesson_id, 4),
    lp.completed_at   = e.enrolled_at + INTERVAL (MOD(lp.lesson_id - 1, 6) + 1) DAY
WHERE MOD(lp.lesson_id - 1, 6) + 1 <= p.done_upto;

UPDATE Lesson_Progress lp
JOIN tmp_plan p ON p.enrollment_id = lp.enrollment_id
SET lp.status = 'IN_PROGRESS',
    lp.time_spent_min = 10
WHERE p.done_upto BETWEEN 1 AND 5
  AND MOD(lp.lesson_id - 1, 6) + 1 = p.done_upto + 1;

DROP TEMPORARY TABLE tmp_plan;

-- Attempts (trigger fills attempt_no and passed)
INSERT INTO Attempts (enrollment_id, assessment_id, score, attempted_at) VALUES
(1 ,1,85,'2026-08-14 10:00:00'),(1 ,2,78,'2026-08-20 11:00:00'),
(2 ,1,55,'2026-08-20 10:00:00'),(2 ,1,72,'2026-08-22 10:00:00'),
(2 ,2,65,'2026-08-25 11:00:00'),(2 ,2,81,'2026-08-28 11:00:00'),
(3 ,1,70,'2026-09-10 10:00:00'),(3 ,2,40,'2026-09-15 10:00:00'),
(14,1,90,'2026-10-30 10:00:00'),(14,2,88,'2026-11-05 10:00:00'),
(15,1,50,'2026-11-20 10:00:00'),
(5 ,3,95,'2026-09-20 10:00:00'),(5 ,4,91,'2026-09-25 10:00:00'),
(6 ,3,76,'2026-09-28 10:00:00'),(6 ,4,60,'2026-10-05 10:00:00'),
(7 ,3,58,'2026-10-15 10:00:00'),
(8 ,5,82,'2026-10-15 10:00:00'),(8 ,6,74,'2026-10-20 10:00:00'),
(9 ,5,88,'2026-10-25 10:00:00'),(9 ,6,90,'2026-10-30 10:00:00'),
(10,5,65,'2026-11-10 10:00:00'),
(11,7,92,'2026-08-30 10:00:00'),(11,8,85,'2026-09-05 10:00:00'),
(12,7,70,'2026-10-05 10:00:00'),(12,8,68,'2026-10-10 10:00:00'),(12,8,77,'2026-10-12 10:00:00'),
(13,7,45,'2026-10-25 10:00:00'),(13,7,62,'2026-10-27 10:00:00'),(13,8,71,'2026-11-01 10:00:00');

-- Issue certificates through the procedure (enrollment 14 is eligible but left un-issued
-- on purpose, so the eligibility report has an "ELIGIBLE - NOT ISSUED" row)
CALL sp_issue_certificate(1);
CALL sp_issue_certificate(2);
CALL sp_issue_certificate(5);
CALL sp_issue_certificate(8);
CALL sp_issue_certificate(11);
CALL sp_issue_certificate(12);
CALL sp_issue_certificate(13);

-- Back-date certificate and completion times to a day after the last attempt
UPDATE Certificates c
SET c.issued_at = (SELECT MAX(a.attempted_at) FROM Attempts a
                   WHERE a.enrollment_id = c.enrollment_id) + INTERVAL 1 DAY;

UPDATE Enrollments e
JOIN Certificates c ON c.enrollment_id = e.enrollment_id
SET e.completed_at = c.issued_at;

-- QUICK CHECK: row counts for every table
SELECT 'Students' AS tbl, COUNT(*) AS row_count FROM Students
UNION ALL SELECT 'Trainers', COUNT(*) FROM Trainers
UNION ALL SELECT 'Courses', COUNT(*) FROM Courses
UNION ALL SELECT 'Course_Trainers', COUNT(*) FROM Course_Trainers
UNION ALL SELECT 'Course_Topics', COUNT(*) FROM Course_Topics
UNION ALL SELECT 'Lessons', COUNT(*) FROM Lessons
UNION ALL SELECT 'Enrollments', COUNT(*) FROM Enrollments
UNION ALL SELECT 'Lesson_Progress', COUNT(*) FROM Lesson_Progress
UNION ALL SELECT 'Assessments', COUNT(*) FROM Assessments
UNION ALL SELECT 'Attempts', COUNT(*) FROM Attempts
UNION ALL SELECT 'Certificates', COUNT(*) FROM Certificates
UNION ALL SELECT 'Payments', COUNT(*) FROM Payments;

/* #####################################################################
   SECTION 2 : REPORTS
   ##################################################################### */
USE learning_db;

/* REPORT 1 : COURSE ENROLLMENT TOTALS (share % and popularity rank) */
SELECT c.course_code,
       c.title,
       c.status                                                    AS course_status,
       COUNT(e.enrollment_id)                                      AS total_enrollments,
       COALESCE(SUM(e.status = 'ACTIVE'), 0)                       AS active,
       COALESCE(SUM(e.status = 'COMPLETED'), 0)                    AS completed,
       COALESCE(SUM(e.status = 'DROPPED'), 0)                      AS dropped,
       COUNT(DISTINCT e.student_id)                                AS unique_students,
       ROUND(100 * COUNT(e.enrollment_id)
             / NULLIF(SUM(COUNT(e.enrollment_id)) OVER (), 0), 2)  AS share_pct,
       RANK() OVER (ORDER BY COUNT(e.enrollment_id) DESC)          AS popularity_rank
FROM Courses c
LEFT JOIN Enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.title, c.status
ORDER BY popularity_rank, c.course_code;

/* REPORT 2 : COMPLETION RATES */
SELECT c.course_code,
       c.title,
       COUNT(e.enrollment_id)                                              AS enrollments,
       COALESCE(SUM(e.status = 'COMPLETED'), 0)                            AS completed,
       ROUND(100 * COALESCE(SUM(e.status = 'COMPLETED'), 0)
             / NULLIF(SUM(e.status <> 'DROPPED'), 0), 2)                   AS completion_rate_pct,
       ROUND(100 * COALESCE(SUM(e.status = 'DROPPED'), 0)
             / NULLIF(COUNT(e.enrollment_id), 0), 2)                       AS dropout_rate_pct,
       ROUND(AVG(DATEDIFF(e.completed_at, e.enrolled_at)), 1)              AS avg_days_to_complete,
       DENSE_RANK() OVER (ORDER BY COALESCE(SUM(e.status = 'COMPLETED'), 0)
                          / NULLIF(SUM(e.status <> 'DROPPED'), 0) DESC)    AS completion_rank
FROM Courses c
LEFT JOIN Enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.title
ORDER BY completion_rank, c.course_code;

/* REPORT 3A : STUDENT PROGRESS PER ENROLLMENT (rank inside each course) */
SELECT ep.course_code,
       ep.student_name,
       ep.enrollment_status,
       ep.completed_lessons,
       ep.total_lessons,
       ep.progress_pct,
       RANK() OVER (PARTITION BY ep.course_id ORDER BY ep.progress_pct DESC) AS rank_in_course,
       ep.certificate_issued
FROM vw_enrollment_progress ep
ORDER BY ep.course_code, rank_in_course, ep.student_name;

/* REPORT 3B : ONE STUDENT, LESSON BY LESSON  (change the enrollment id) */
SET @enrollment_id = 2;
SELECT t.sort_order  AS topic_no,
       t.topic_title,
       l.sort_order  AS lesson_no,
       l.lesson_title,
       IF(l.is_mandatory = 1, 'Mandatory', 'Optional') AS lesson_type,
       lp.status,
       lp.time_spent_min,
       lp.completed_at
FROM Enrollments e
JOIN Course_Topics t        ON t.course_id = e.course_id
JOIN Lessons l              ON l.topic_id  = t.topic_id
LEFT JOIN Lesson_Progress lp ON lp.enrollment_id = e.enrollment_id AND lp.lesson_id = l.lesson_id
WHERE e.enrollment_id = @enrollment_id
ORDER BY t.sort_order, l.sort_order;

/* REPORT 3C : ONE ROW PER STUDENT */
SELECT * FROM vw_student_summary ORDER BY certificates DESC, avg_progress_pct DESC;

/* REPORT 4A : TRAINER ACTIVITY (via the many-to-many table) */
SELECT tr.trainer_id,
       CONCAT(tr.first_name, ' ', tr.last_name)                       AS trainer_name,
       COUNT(DISTINCT ct.course_id)                                   AS courses_assigned,
       COUNT(DISTINCT e.enrollment_id)                                AS learners_enrolled,
       COUNT(DISTINCT cert.certificate_id)                            AS certificates_earned,
       COUNT(att.attempt_id)                                          AS assessment_attempts,
       ROUND(AVG(att.score), 2)                                       AS avg_assessment_score,
       ROUND(100 * SUM(att.passed) / NULLIF(COUNT(att.attempt_id), 0), 2) AS attempt_pass_rate_pct
FROM Trainers tr
LEFT JOIN Course_Trainers ct ON ct.trainer_id = tr.trainer_id
LEFT JOIN Enrollments e      ON e.course_id = ct.course_id
LEFT JOIN Certificates cert  ON cert.enrollment_id = e.enrollment_id
LEFT JOIN Attempts att       ON att.enrollment_id = e.enrollment_id
GROUP BY tr.trainer_id, tr.first_name, tr.last_name
ORDER BY learners_enrolled DESC;

/* REPORT 4B : TRAINER CONTENT (topics, lessons, hours) */
SELECT tr.trainer_id,
       CONCAT(tr.first_name, ' ', tr.last_name)           AS trainer_name,
       COUNT(DISTINCT ct.course_id)                       AS courses,
       COUNT(DISTINCT t.topic_id)                         AS topics,
       COUNT(DISTINCT l.lesson_id)                        AS lessons,
       ROUND(COALESCE(SUM(l.duration_min), 0) / 60, 1)    AS content_hours
FROM Trainers tr
LEFT JOIN Course_Trainers ct ON ct.trainer_id = tr.trainer_id
LEFT JOIN Course_Topics t    ON t.course_id = ct.course_id
LEFT JOIN Lessons l          ON l.topic_id = t.topic_id
GROUP BY tr.trainer_id, tr.first_name, tr.last_name
ORDER BY content_hours DESC;

/* REPORT 5A : CERTIFICATE ELIGIBILITY - every rule shown separately */
WITH lesson_totals AS (
    SELECT t.course_id, COUNT(*) AS total_lessons, SUM(l.is_mandatory) AS mandatory_lessons
    FROM Lessons l JOIN Course_Topics t ON t.topic_id = l.topic_id
    GROUP BY t.course_id
),
lesson_done AS (
    SELECT lp.enrollment_id, COUNT(*) AS done_lessons, SUM(l.is_mandatory) AS done_mandatory
    FROM Lesson_Progress lp JOIN Lessons l ON l.lesson_id = lp.lesson_id
    WHERE lp.status = 'COMPLETED'
    GROUP BY lp.enrollment_id
),
req AS (
    SELECT course_id, COUNT(*) AS required_assessments
    FROM Assessments WHERE is_required = 1
    GROUP BY course_id
),
passed AS (
    SELECT att.enrollment_id, COUNT(DISTINCT att.assessment_id) AS passed_required
    FROM Attempts att JOIN Assessments a ON a.assessment_id = att.assessment_id
    WHERE a.is_required = 1 AND att.passed = 1
    GROUP BY att.enrollment_id
),
paid AS (
    SELECT enrollment_id, SUM(amount) AS paid_amount
    FROM Payments WHERE status = 'SUCCESS'
    GROUP BY enrollment_id
),
metrics AS (
    SELECT e.enrollment_id,
           CONCAT(s.first_name, ' ', s.last_name)                         AS student_name,
           c.course_code,
           c.min_completion_pct,
           c.price,
           lt.mandatory_lessons,
           COALESCE(d.done_mandatory, 0)                                  AS mandatory_done,
           ROUND(100 * COALESCE(d.done_lessons, 0) / lt.total_lessons, 2) AS progress_pct,
           COALESCE(r.required_assessments, 0)                            AS required_assessments,
           COALESCE(pa.passed_required, 0)                                AS passed_required,
           COALESCE(pd.paid_amount, 0)                                    AS paid_amount,
           (cert.certificate_id IS NOT NULL)                              AS certificate_issued
    FROM Enrollments e
    JOIN Students s            ON s.student_id = e.student_id
    JOIN Courses c             ON c.course_id  = e.course_id
    JOIN lesson_totals lt      ON lt.course_id = e.course_id
    LEFT JOIN lesson_done d    ON d.enrollment_id = e.enrollment_id
    LEFT JOIN req r            ON r.course_id = e.course_id
    LEFT JOIN passed pa        ON pa.enrollment_id = e.enrollment_id
    LEFT JOIN paid pd          ON pd.enrollment_id = e.enrollment_id
    LEFT JOIN Certificates cert ON cert.enrollment_id = e.enrollment_id
    WHERE e.status <> 'DROPPED'
),
flagged AS (
    SELECT m.*,
           (mandatory_done >= mandatory_lessons)        AS r1_mandatory_ok,
           (progress_pct >= min_completion_pct)         AS r2_progress_ok,
           (passed_required >= required_assessments)    AS r3_assessments_ok,
           (paid_amount >= price)                       AS r4_paid_ok
    FROM metrics m
)
SELECT enrollment_id,
       student_name,
       course_code,
       CONCAT(mandatory_done, '/', mandatory_lessons) AS mandatory_lessons,
       progress_pct,
       min_completion_pct                             AS required_pct,
       CONCAT(passed_required, '/', required_assessments) AS required_assessments_passed,
       paid_amount,
       price,
       CASE
           WHEN certificate_issued = 1 THEN 'ISSUED'
           WHEN r1_mandatory_ok AND r2_progress_ok AND r3_assessments_ok AND r4_paid_ok
                THEN 'ELIGIBLE - NOT ISSUED'
           ELSE 'NOT ELIGIBLE'
       END                                            AS certificate_status,
       CONCAT_WS('; ',
                 IF(r1_mandatory_ok   = 0, 'mandatory lessons pending', NULL),
                 IF(r2_progress_ok    = 0, 'progress below minimum', NULL),
                 IF(r3_assessments_ok = 0, 'required assessment not passed', NULL),
                 IF(r4_paid_ok        = 0, 'payment pending', NULL)) AS blocking_reasons
FROM flagged
ORDER BY certificate_status, course_code, student_name;

/* REPORT 5B : CERTIFICATE SUMMARY BY COURSE */
SELECT c.course_code,
       COUNT(e.enrollment_id)                              AS enrollments,
       COUNT(cert.certificate_id)                          AS certificates_issued,
       COALESCE(SUM(fn_is_eligible(e.enrollment_id) = 1 AND cert.certificate_id IS NULL), 0) AS eligible_not_issued
FROM Courses c
LEFT JOIN Enrollments e     ON e.course_id = c.course_id
LEFT JOIN Certificates cert ON cert.enrollment_id = e.enrollment_id
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code;

/* REPORT 6A : COURSE REVENUE (share % and rank) */
SELECT course_code,
       title,
       price,
       enrollments,
       collected_revenue,
       refunded_amount,
       failed_amount,
       ROUND(collected_revenue / NULLIF(enrollments, 0), 2)                       AS revenue_per_enrollment,
       ROUND(100 * collected_revenue / NULLIF(SUM(collected_revenue) OVER (), 0), 2) AS revenue_share_pct,
       RANK() OVER (ORDER BY collected_revenue DESC)                              AS revenue_rank
FROM vw_course_revenue
ORDER BY revenue_rank, course_code;

/* REPORT 6B : MONTHLY REVENUE, RUNNING TOTAL, MONTH-OVER-MONTH GROWTH */
WITH m AS (
    SELECT DATE_FORMAT(p.paid_at, '%Y-%m') AS ym,
           COUNT(*)                         AS payments,
           SUM(p.amount)                    AS revenue
    FROM Payments p
    WHERE p.status = 'SUCCESS'
    GROUP BY DATE_FORMAT(p.paid_at, '%Y-%m')
)
SELECT ym AS month,
       payments,
       revenue,
       SUM(revenue) OVER (ORDER BY ym)                      AS running_total,
       LAG(revenue) OVER (ORDER BY ym)                      AS prev_month,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY ym))
             / NULLIF(LAG(revenue) OVER (ORDER BY ym), 0), 2) AS mom_growth_pct
FROM m
ORDER BY ym;

/* REPORT 7A : ASSESSMENT DIFFICULTY */
SELECT c.course_code,
       a.title,
       a.assessment_type,
       COUNT(att.attempt_id)                                                AS attempts,
       COUNT(DISTINCT att.enrollment_id)                                    AS learners,
       ROUND(AVG(att.score), 2)                                             AS avg_score,
       ROUND(100 * SUM(att.passed) / NULLIF(COUNT(att.attempt_id), 0), 2)   AS pass_rate_pct,
       ROUND(100 * SUM(att.attempt_no = 1 AND att.passed = 1)
             / NULLIF(SUM(att.attempt_no = 1), 0), 2)                       AS first_attempt_pass_pct
FROM Assessments a
JOIN Courses c           ON c.course_id = a.course_id
LEFT JOIN Attempts att   ON att.assessment_id = a.assessment_id
GROUP BY a.assessment_id, c.course_code, a.title, a.assessment_type
ORDER BY c.course_code, a.assessment_id;

/* REPORT 7B : SCORE IMPROVEMENT BETWEEN ATTEMPTS (LAG) */
SELECT att.enrollment_id,
       a.title,
       att.attempt_no,
       att.score,
       att.score - LAG(att.score) OVER (PARTITION BY att.enrollment_id, att.assessment_id
                                        ORDER BY att.attempt_no)            AS improvement,
       MAX(att.score) OVER (PARTITION BY att.enrollment_id, att.assessment_id) AS best_score,
       IF(att.passed = 1, 'PASS', 'FAIL')                                   AS result
FROM Attempts att
JOIN Assessments a ON a.assessment_id = att.assessment_id
ORDER BY att.enrollment_id, att.assessment_id, att.attempt_no;

/* REPORT 8 : LESSON COMPLETION FUNNEL (where do learners drop off?) */
SELECT c.course_code,
       t.sort_order                                           AS topic_no,
       l.sort_order                                           AS lesson_no,
       l.lesson_title,
       COUNT(lp.progress_id)                                  AS learners,
       COALESCE(SUM(lp.status = 'COMPLETED'), 0)              AS completed_by,
       ROUND(100 * COALESCE(SUM(lp.status = 'COMPLETED'), 0)
             / NULLIF(COUNT(lp.progress_id), 0), 2)           AS completion_pct,
       ROUND(100 * COALESCE(SUM(lp.status = 'COMPLETED'), 0)
             / NULLIF(FIRST_VALUE(COALESCE(SUM(lp.status = 'COMPLETED'), 0))
                      OVER (PARTITION BY c.course_id ORDER BY t.sort_order, l.sort_order), 0), 2) AS pct_of_first_lesson
FROM Courses c
JOIN Course_Topics t ON t.course_id = c.course_id
JOIN Lessons l       ON l.topic_id  = t.topic_id
LEFT JOIN (SELECT p.progress_id, p.lesson_id, p.status
           FROM Lesson_Progress p
           JOIN Enrollments en ON en.enrollment_id = p.enrollment_id
           WHERE en.status <> 'DROPPED') lp ON lp.lesson_id = l.lesson_id
GROUP BY c.course_id, c.course_code, t.sort_order, l.lesson_id, l.sort_order, l.lesson_title
ORDER BY c.course_code, t.sort_order, l.sort_order;

/* REPORT 9 : LEARNER ENGAGEMENT QUARTILES (NTILE) */
WITH spent AS (
    SELECT s.student_id,
           CONCAT(s.first_name, ' ', s.last_name)      AS student_name,
           COALESCE(SUM(lp.time_spent_min), 0)         AS minutes_studied
    FROM Students s
    LEFT JOIN Enrollments e      ON e.student_id = s.student_id
    LEFT JOIN Lesson_Progress lp ON lp.enrollment_id = e.enrollment_id
    GROUP BY s.student_id, s.first_name, s.last_name
)
SELECT student_id,
       student_name,
       minutes_studied,
       ROUND(minutes_studied / 60, 1)                  AS hours_studied,
       NTILE(4) OVER (ORDER BY minutes_studied DESC)   AS engagement_quartile,
       RANK()   OVER (ORDER BY minutes_studied DESC)   AS engagement_rank
FROM spent
ORDER BY engagement_rank;

/* REPORT 10 : STUDENTS AT RISK (active, unfinished, silent 14+ days) */
SET @as_of = '2026-11-30';
WITH last_activity AS (
    SELECT e.enrollment_id,
           COALESCE(DATE(MAX(lp.completed_at)), DATE(e.enrolled_at)) AS last_active_date
    FROM Enrollments e
    LEFT JOIN Lesson_Progress lp ON lp.enrollment_id = e.enrollment_id
    GROUP BY e.enrollment_id, e.enrolled_at
),
risk AS (
    SELECT ep.enrollment_id, ep.student_name, ep.course_code, ep.progress_pct,
           la.last_active_date,
           DATEDIFF(@as_of, la.last_active_date) AS days_inactive
    FROM vw_enrollment_progress ep
    JOIN last_activity la ON la.enrollment_id = ep.enrollment_id
    WHERE ep.enrollment_status = 'ACTIVE' AND ep.progress_pct < 100
)
SELECT *
FROM risk
WHERE days_inactive >= 14
ORDER BY days_inactive DESC;

/* REPORT 11 : MONTHLY ENROLLMENT TREND (cumulative + LAG) */
WITH m AS (
    SELECT DATE_FORMAT(enrolled_at, '%Y-%m') AS ym, COUNT(*) AS enrollments
    FROM Enrollments
    GROUP BY DATE_FORMAT(enrolled_at, '%Y-%m')
)
SELECT ym AS month,
       enrollments,
       SUM(enrollments) OVER (ORDER BY ym)                      AS cumulative_enrollments,
       LAG(enrollments) OVER (ORDER BY ym)                      AS prev_month,
       enrollments - LAG(enrollments) OVER (ORDER BY ym)        AS change_vs_prev
FROM m
ORDER BY ym;

/* INDEX CHECK : look at the "key" column of the EXPLAIN output */
EXPLAIN SELECT * FROM Lesson_Progress WHERE enrollment_id = 2 AND status = 'COMPLETED';
EXPLAIN SELECT * FROM Students WHERE last_name LIKE 'Ku%';

/* #####################################################################
   SECTION 3 : WORKFLOW DEMO (procedures and transaction logic)
   ##################################################################### */
USE learning_db;

-- STEP 1: student 10 enrolls in course 1 (payment + 6 progress rows are created)
CALL sp_enroll_student(10, 1, 'UPI', @enr);
SELECT @enr AS new_enrollment_id;
SELECT * FROM Payments WHERE enrollment_id = @enr;

-- STEP 2: complete the 5 mandatory lessons (lesson ids 1-5 belong to course 1)
CALL sp_update_progress(@enr, 1, 'COMPLETED', 20);
CALL sp_update_progress(@enr, 2, 'COMPLETED', 30);
CALL sp_update_progress(@enr, 3, 'COMPLETED', 25);
CALL sp_update_progress(@enr, 4, 'COMPLETED', 35);
CALL sp_update_progress(@enr, 5, 'COMPLETED', 40);

-- STEP 3: still not eligible - no assessment passed yet
SELECT fn_is_eligible(@enr) AS eligible_before_exams;

-- STEP 4: quiz fail, quiz retake pass, final exam pass
CALL sp_record_attempt(@enr, 1, 58);
CALL sp_record_attempt(@enr, 1, 74);
CALL sp_record_attempt(@enr, 2, 82);

-- STEP 5: issue the certificate (enrollment becomes COMPLETED)
CALL sp_issue_certificate(@enr);
SELECT enrollment_id, status, completed_at FROM Enrollments WHERE enrollment_id = @enr;

-- STEP 6: enroll student 4 in course 3, then drop with no progress -> automatic refund
CALL sp_enroll_student(4, 3, 'CARD', @enr2);
CALL sp_drop_enrollment(@enr2);
SELECT * FROM Payments WHERE enrollment_id = @enr2;           -- status REFUNDED

-- STEP 7: overview
SELECT * FROM vw_enrollment_progress ORDER BY enrollment_id;

/* #####################################################################
   SECTION 4 : EXPECTED-ERROR TESTS (commented out)
   Remove the leading -- from ONE statement at a time and run it with
   Ctrl+Enter. Each one SHOULD fail with the message shown.
   ##################################################################### */
USE learning_db;

-- E1: duplicate enrollment            -> Student is already enrolled in this course
-- CALL sp_enroll_student(1, 1, 'CARD', @x);

-- E2: enroll in a DRAFT course        -> Course is not open for enrollment
-- CALL sp_enroll_student(1, 5, 'CARD', @x);

-- E3: certificate before finishing    -> Student has not met all completion rules
-- CALL sp_issue_certificate(3);

-- E4: bypass the procedure            -> Student has not met all completion rules
-- INSERT INTO Certificates (enrollment_id, certificate_code) VALUES (3, 'FAKE-1');

-- E5: assessment from another course  -> Assessment does not belong to the enrolled course
-- CALL sp_record_attempt(1, 3, 70);

-- E6: score above the maximum         -> Score is outside the allowed range
-- CALL sp_record_attempt(1, 1, 150);

-- E7: progress on a dropped enrollment -> Enrollment is not active
-- CALL sp_update_progress(4, 1, 'COMPLETED', 10);

-- E8: reactivate a dropped enrollment -> A dropped enrollment cannot be reactivated
-- UPDATE Enrollments SET status = 'ACTIVE' WHERE enrollment_id = 4;

-- E9: overpay a course                -> Payment exceeds the course price
-- INSERT INTO Payments (enrollment_id, amount, method) VALUES (1, 100, 'CARD');

-- E10: 4th attempt on enrollment 13 / assessment 7 (already 2 attempts, max is 3)
--      run the first call (allowed), then the second -> Maximum number of attempts reached
-- CALL sp_record_attempt(13, 7, 70);
-- CALL sp_record_attempt(13, 7, 70);
