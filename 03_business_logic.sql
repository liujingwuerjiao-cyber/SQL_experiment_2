-- 文件：03_business_logic.sql
-- 作用：创建业务逻辑对象（存储过程、触发器、视图）并生成默认规模数据

USE lab2_course_selection;

DROP VIEW IF EXISTS v_student_gpa;
DROP VIEW IF EXISTS v_course_enrollment_stat;
DROP VIEW IF EXISTS v_teacher_teaching_load;

DROP TRIGGER IF EXISTS trg_enrollment_capacity_check;
DROP TRIGGER IF EXISTS trg_enrollment_score_check;
DROP TRIGGER IF EXISTS trg_enrollment_score_check_update;

DROP PROCEDURE IF EXISTS sp_enroll_student;
DROP PROCEDURE IF EXISTS sp_record_score;
DROP PROCEDURE IF EXISTS sp_seed_demo_data;

DELIMITER $$

CREATE PROCEDURE sp_seed_demo_data(
  IN p_student_count INT,
  IN p_teacher_count INT,
  IN p_course_count INT,
  IN p_section_count INT,
  IN p_enrollment_count INT
)
proc: BEGIN
  DECLARE v_i INT DEFAULT 1;
  DECLARE v_k INT DEFAULT 0;
  DECLARE v_department_total INT DEFAULT 0;
  DECLARE v_major_offset INT DEFAULT 0;
  DECLARE v_department_id BIGINT UNSIGNED DEFAULT 0;
  DECLARE v_major_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_target_avg INT DEFAULT 0;
  DECLARE v_base_target INT DEFAULT 0;
  DECLARE v_extra INT DEFAULT 0;
  DECLARE v_per_section INT DEFAULT 0;
  DECLARE v_created INT DEFAULT 0;
  DECLARE v_year_start INT DEFAULT 2023;
  DECLARE v_semester_code INT DEFAULT 0;
  DECLARE v_credit DECIMAL(3,1) DEFAULT 2.0;
  DECLARE v_score DECIMAL(5,2);
  DECLARE v_status_text VARCHAR(16);

  IF p_student_count <= 0 OR p_teacher_count <= 0 OR p_course_count <= 0 OR p_section_count <= 0 OR p_enrollment_count <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'All input counts must be positive.';
  END IF;

  IF p_enrollment_count > (p_student_count * p_section_count) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enrollment count exceeds unique (student,section) combination limit.';
  END IF;

  SELECT COUNT(*) INTO v_department_total FROM department;
  IF v_department_total = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No departments found. Please run 02_seed_data.sql first.';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM department d
    LEFT JOIN major m ON m.department_id = d.department_id
    GROUP BY d.department_id
    HAVING COUNT(m.major_id) = 0
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Every department must have at least one major.';
  END IF;

  DELETE FROM enrollment;
  DELETE FROM course_prerequisite;
  DELETE FROM section;
  DELETE FROM course;
  DELETE FROM teacher;
  DELETE FROM student;

  ALTER TABLE student AUTO_INCREMENT = 1;
  ALTER TABLE teacher AUTO_INCREMENT = 1;
  ALTER TABLE course AUTO_INCREMENT = 1;
  ALTER TABLE section AUTO_INCREMENT = 1;
  ALTER TABLE enrollment AUTO_INCREMENT = 1;

  SET v_i = 1;
  WHILE v_i <= p_student_count DO
    SET v_department_id = MOD(v_i - 1, v_department_total) + 1;
    SET v_major_offset = MOD(FLOOR((v_i - 1) / v_department_total), 2);
    SET v_major_id = NULL;

    SELECT m.major_id INTO v_major_id
    FROM major m
    WHERE m.department_id = v_department_id
    ORDER BY m.major_id
    LIMIT v_major_offset, 1;

    IF v_major_id IS NULL THEN
      SELECT m.major_id INTO v_major_id
      FROM major m
      WHERE m.department_id = v_department_id
      ORDER BY m.major_id
      LIMIT 1;
    END IF;

    INSERT INTO student (
      student_no, full_name, gender, department_id, major_id,
      admission_year, class_name, date_of_birth, email
    )
    VALUES (
      CONCAT('S', LPAD(v_i, 6, '0')),
      CONCAT('Student_', LPAD(v_i, 4, '0')),
      IF(MOD(v_i, 2) = 0, 'F', 'M'),
      v_department_id,
      v_major_id,
      2020 + MOD(v_i, 6),
      CONCAT('Class-', 2020 + MOD(v_i, 6), '-', LPAD(MOD(v_i, 8) + 1, 2, '0')),
      DATE_ADD('1999-01-01', INTERVAL MOD(v_i * 37, 3000) DAY),
      CONCAT('student', LPAD(v_i, 4, '0'), '@lab2.edu.cn')
    );

    SET v_i = v_i + 1;
  END WHILE;

  SET v_i = 1;
  WHILE v_i <= p_teacher_count DO
    SET v_department_id = MOD(v_i - 1, v_department_total) + 1;

    INSERT INTO teacher (
      teacher_no, full_name, title, department_id, hire_year, email
    )
    VALUES (
      CONCAT('T', LPAD(v_i, 6, '0')),
      CONCAT('Teacher_', LPAD(v_i, 4, '0')),
      CASE MOD(v_i, 4)
        WHEN 0 THEN 'ASSISTANT'
        WHEN 1 THEN 'LECTURER'
        WHEN 2 THEN 'ASSOCIATE_PROFESSOR'
        ELSE 'PROFESSOR'
      END,
      v_department_id,
      2005 + MOD(v_i, 18),
      CONCAT('teacher', LPAD(v_i, 4, '0'), '@lab2.edu.cn')
    );

    SET v_i = v_i + 1;
  END WHILE;

  SET v_i = 1;
  WHILE v_i <= p_course_count DO
    SET v_department_id = MOD(v_i - 1, v_department_total) + 1;
    SET v_credit = CASE MOD(v_i, 4)
      WHEN 0 THEN 2.0
      WHEN 1 THEN 2.5
      WHEN 2 THEN 3.0
      ELSE 3.5
    END;

    INSERT INTO course (
      course_code, course_name, department_id, credit, total_hours, course_type
    )
    VALUES (
      CONCAT('C', LPAD(v_i, 5, '0')),
      CONCAT('Course_', LPAD(v_i, 3, '0')),
      v_department_id,
      v_credit,
      CAST(v_credit * 16 AS UNSIGNED),
      IF(MOD(v_i, 3) = 0, 'ELECTIVE', 'REQUIRED')
    );

    SET v_i = v_i + 1;
  END WHILE;

  SET v_i = 2;
  WHILE v_i <= p_course_count DO
    IF MOD(v_i, 3) = 0 THEN
      INSERT INTO course_prerequisite (course_id, prerequisite_course_id, required_score)
      VALUES (v_i, v_i - 1, 60 + MOD(v_i, 15));
    END IF;
    SET v_i = v_i + 1;
  END WHILE;

  SET v_target_avg = CEIL(p_enrollment_count / p_section_count);
  SET v_i = 1;
  WHILE v_i <= p_section_count DO
    SET v_year_start = 2023 + MOD(FLOOR((v_i - 1) / 80), 3);
    SET v_semester_code = MOD(v_i - 1, 3);

    INSERT INTO section (
      course_id, teacher_id, academic_year, semester, section_no,
      capacity, room, schedule_text, start_week, end_week
    )
    VALUES (
      MOD(v_i - 1, p_course_count) + 1,
      MOD(v_i * 3 - 1, p_teacher_count) + 1,
      CONCAT(v_year_start, '-', v_year_start + 1),
      CASE v_semester_code
        WHEN 0 THEN 'SPRING'
        WHEN 1 THEN 'SUMMER'
        ELSE 'FALL'
      END,
      CONCAT('SEC', LPAD(v_i, 4, '0')),
      LEAST(300, GREATEST(35, v_target_avg + 10 + MOD(v_i, 15))),
      CONCAT('B', MOD(v_i, 8) + 1, '-', LPAD(100 + MOD(v_i, 60), 3, '0')),
      CASE MOD(v_i, 4)
        WHEN 0 THEN 'Mon 08:00-09:40'
        WHEN 1 THEN 'Tue 10:00-11:40'
        WHEN 2 THEN 'Wed 14:00-15:40'
        ELSE 'Thu 16:00-17:40'
      END,
      1,
      16
    );

    SET v_i = v_i + 1;
  END WHILE;

  SET v_base_target = FLOOR(p_enrollment_count / p_section_count);
  SET v_extra = MOD(p_enrollment_count, p_section_count);
  SET v_created = 0;
  SET v_i = 1;

  WHILE v_i <= p_section_count DO
    SET v_per_section = v_base_target + IF(v_i <= v_extra, 1, 0);
    SET v_k = 0;

    WHILE v_k < v_per_section DO
      SET v_score = NULL;
      SET v_status_text = 'ENROLLED';

      IF MOD(v_created, 5) <> 0 THEN
        SET v_score = ROUND(55 + MOD(v_created * 7, 45) + (MOD(v_created, 10) / 10), 2);
        SET v_status_text = 'COMPLETED';
      END IF;

      INSERT INTO enrollment (
        student_id, section_id, enrolled_at, score, status, attempt_no, remarks
      )
      VALUES (
        MOD(v_k + v_i * 7, p_student_count) + 1,
        v_i,
        DATE_ADD('2025-02-17 08:00:00', INTERVAL MOD(v_created * 3, 120) DAY),
        v_score,
        v_status_text,
        1,
        'seeded'
      );

      SET v_k = v_k + 1;
      SET v_created = v_created + 1;
    END WHILE;

    SET v_i = v_i + 1;
  END WHILE;

  SELECT
    0 AS status_code,
    'SEED_COMPLETED' AS status_message,
    (SELECT COUNT(*) FROM student) AS students,
    (SELECT COUNT(*) FROM teacher) AS teachers,
    (SELECT COUNT(*) FROM course) AS courses,
    (SELECT COUNT(*) FROM section) AS sections,
    (SELECT COUNT(*) FROM enrollment) AS enrollments;
END proc$$

CREATE PROCEDURE sp_enroll_student(
  IN p_student_no VARCHAR(20),
  IN p_section_id BIGINT UNSIGNED
)
proc: BEGIN
  DECLARE v_student_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_section_exists INT DEFAULT 0;
  DECLARE v_status_code INT DEFAULT 0;
  DECLARE v_status_message VARCHAR(255) DEFAULT 'ENROLL_SUCCESS';
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_errmsg TEXT DEFAULT '';

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_errmsg = MESSAGE_TEXT;
    SET v_status_code = CASE
      WHEN v_errno = 1062 THEN 409
      WHEN v_errno = 1452 THEN 404
      WHEN v_errno = 1644 THEN 422
      ELSE 500
    END;
    SET v_status_message = CONCAT('ENROLL_FAILED: ', v_errmsg);
  END;

  SELECT s.student_id INTO v_student_id
  FROM student s
  WHERE s.student_no = p_student_no
  LIMIT 1;

  IF v_student_id IS NULL THEN
    SELECT 404 AS status_code, 'STUDENT_NOT_FOUND' AS status_message;
    LEAVE proc;
  END IF;

  SELECT COUNT(*) INTO v_section_exists
  FROM section sc
  WHERE sc.section_id = p_section_id;

  IF v_section_exists = 0 THEN
    SELECT 404 AS status_code, 'SECTION_NOT_FOUND' AS status_message;
    LEAVE proc;
  END IF;

  INSERT INTO enrollment (
    student_id, section_id, enrolled_at, score, status, attempt_no, remarks
  )
  VALUES (
    v_student_id, p_section_id, NOW(), NULL, 'ENROLLED', 1, 'enrolled_via_procedure'
  );

  IF v_status_code <> 0 THEN
    SELECT v_status_code AS status_code, v_status_message AS status_message;
    LEAVE proc;
  END IF;

  SELECT 0 AS status_code, 'ENROLL_SUCCESS' AS status_message;
END proc$$

CREATE PROCEDURE sp_record_score(
  IN p_student_no VARCHAR(20),
  IN p_section_id BIGINT UNSIGNED,
  IN p_score DECIMAL(5,2)
)
proc: BEGIN
  DECLARE v_student_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_exists INT DEFAULT 0;
  DECLARE v_status_code INT DEFAULT 0;
  DECLARE v_status_message VARCHAR(255) DEFAULT 'SCORE_RECORDED';
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_errmsg TEXT DEFAULT '';

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_errmsg = MESSAGE_TEXT;
    SET v_status_code = CASE
      WHEN v_errno = 1062 THEN 409
      WHEN v_errno = 1452 THEN 404
      WHEN v_errno = 1644 THEN 422
      ELSE 500
    END;
    SET v_status_message = CONCAT('SCORE_FAILED: ', v_errmsg);
  END;

  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    SELECT 422 AS status_code, 'SCORE_OUT_OF_RANGE' AS status_message;
    LEAVE proc;
  END IF;

  SELECT s.student_id INTO v_student_id
  FROM student s
  WHERE s.student_no = p_student_no
  LIMIT 1;

  IF v_student_id IS NULL THEN
    SELECT 404 AS status_code, 'STUDENT_NOT_FOUND' AS status_message;
    LEAVE proc;
  END IF;

  SELECT COUNT(*) INTO v_exists
  FROM enrollment e
  WHERE e.student_id = v_student_id
    AND e.section_id = p_section_id;

  IF v_exists = 0 THEN
    SELECT 404 AS status_code, 'ENROLLMENT_NOT_FOUND' AS status_message;
    LEAVE proc;
  END IF;

  UPDATE enrollment
  SET score = p_score,
      status = 'COMPLETED',
      remarks = 'score_recorded_via_procedure'
  WHERE student_id = v_student_id
    AND section_id = p_section_id;

  IF v_status_code <> 0 THEN
    SELECT v_status_code AS status_code, v_status_message AS status_message;
    LEAVE proc;
  END IF;

  SELECT 0 AS status_code, 'SCORE_RECORDED' AS status_message;
END proc$$

CREATE TRIGGER trg_enrollment_capacity_check
BEFORE INSERT ON enrollment
FOR EACH ROW
BEGIN
  DECLARE v_capacity INT DEFAULT 0;
  DECLARE v_current INT DEFAULT 0;

  IF NEW.status <> 'DROPPED' THEN
    SELECT sc.capacity INTO v_capacity
    FROM section sc
    WHERE sc.section_id = NEW.section_id;

    IF v_capacity IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SECTION_NOT_FOUND';
    END IF;

    SELECT COUNT(*) INTO v_current
    FROM enrollment e
    WHERE e.section_id = NEW.section_id
      AND e.status <> 'DROPPED';

    IF v_current >= v_capacity THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SECTION_CAPACITY_EXCEEDED';
    END IF;
  END IF;
END$$

CREATE TRIGGER trg_enrollment_score_check
BEFORE INSERT ON enrollment
FOR EACH ROW
BEGIN
  IF NEW.score IS NOT NULL AND (NEW.score < 0 OR NEW.score > 100) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SCORE_OUT_OF_RANGE';
  END IF;

  IF NEW.score IS NOT NULL AND NEW.status = 'ENROLLED' THEN
    SET NEW.status = 'COMPLETED';
  END IF;
END$$

CREATE TRIGGER trg_enrollment_score_check_update
BEFORE UPDATE ON enrollment
FOR EACH ROW
BEGIN
  IF NEW.score IS NOT NULL AND (NEW.score < 0 OR NEW.score > 100) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SCORE_OUT_OF_RANGE';
  END IF;

  IF NEW.score IS NOT NULL AND NEW.status = 'ENROLLED' THEN
    SET NEW.status = 'COMPLETED';
  END IF;
END$$

DELIMITER ;

CALL sp_seed_demo_data(300, 40, 80, 240, 5000);

CREATE VIEW v_student_gpa AS
SELECT
  s.student_id,
  s.student_no,
  s.full_name AS student_name,
  d.dept_name AS department_name,
  COUNT(CASE WHEN e.score IS NOT NULL THEN 1 END) AS completed_courses,
  ROUND(COALESCE(SUM(CASE WHEN e.score IS NOT NULL THEN c.credit ELSE 0 END), 0), 1) AS total_credits,
  ROUND(
    COALESCE(
      SUM(
        CASE
          WHEN e.score >= 90 THEN 4.0
          WHEN e.score >= 85 THEN 3.7
          WHEN e.score >= 82 THEN 3.3
          WHEN e.score >= 78 THEN 3.0
          WHEN e.score >= 75 THEN 2.7
          WHEN e.score >= 72 THEN 2.3
          WHEN e.score >= 68 THEN 2.0
          WHEN e.score >= 64 THEN 1.5
          WHEN e.score >= 60 THEN 1.0
          ELSE 0.0
        END * c.credit
      ) / NULLIF(SUM(CASE WHEN e.score IS NOT NULL THEN c.credit ELSE 0 END), 0),
      0
    ),
    2
  ) AS weighted_gpa,
  ROUND(COALESCE(AVG(e.score), 0), 2) AS average_score
FROM student s
JOIN department d ON d.department_id = s.department_id
LEFT JOIN enrollment e
  ON e.student_id = s.student_id
  AND e.status <> 'DROPPED'
LEFT JOIN section sc ON sc.section_id = e.section_id
LEFT JOIN course c ON c.course_id = sc.course_id
GROUP BY s.student_id, s.student_no, s.full_name, d.dept_name;

CREATE VIEW v_course_enrollment_stat AS
SELECT
  sc.section_id,
  c.course_code,
  c.course_name,
  CONCAT(sc.academic_year, ' ', sc.semester) AS term_label,
  t.full_name AS teacher_name,
  sc.capacity,
  COUNT(e.enrollment_id) AS enrolled_count,
  ROUND(COALESCE(AVG(e.score), 0), 2) AS avg_score,
  ROUND(
    COALESCE(
      SUM(CASE WHEN e.score >= 60 THEN 1 ELSE 0 END) /
      NULLIF(SUM(CASE WHEN e.score IS NOT NULL THEN 1 ELSE 0 END), 0) * 100,
      0
    ),
    2
  ) AS pass_rate
FROM section sc
JOIN course c ON c.course_id = sc.course_id
JOIN teacher t ON t.teacher_id = sc.teacher_id
LEFT JOIN enrollment e ON e.section_id = sc.section_id
GROUP BY
  sc.section_id,
  c.course_code,
  c.course_name,
  sc.academic_year,
  sc.semester,
  t.full_name,
  sc.capacity;

CREATE VIEW v_teacher_teaching_load AS
SELECT
  t.teacher_id,
  t.teacher_no,
  t.full_name AS teacher_name,
  d.dept_name AS department_name,
  COUNT(DISTINCT sc.section_id) AS section_count,
  COUNT(e.enrollment_id) AS student_enrollment_count,
  ROUND(COALESCE(AVG(e.score), 0), 2) AS avg_score
FROM teacher t
JOIN department d ON d.department_id = t.department_id
LEFT JOIN section sc ON sc.teacher_id = t.teacher_id
LEFT JOIN enrollment e ON e.section_id = sc.section_id
GROUP BY
  t.teacher_id,
  t.teacher_no,
  t.full_name,
  d.dept_name;

