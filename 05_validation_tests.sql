-- 文件：05_validation_tests.sql
-- 作用：验收脚本（输出 PASS/FAIL）

USE lab2_course_selection;

DROP TEMPORARY TABLE IF EXISTS validation_results;
CREATE TEMPORARY TABLE validation_results (
  test_name VARCHAR(100) NOT NULL,
  result ENUM('PASS', 'FAIL') NOT NULL,
  detail VARCHAR(255) NOT NULL
);

-- 1) 默认规模数据校验
INSERT INTO validation_results (test_name, result, detail)
SELECT
  'seed_row_counts' AS test_name,
  IF(
    (SELECT COUNT(*) FROM student) = 300 AND
    (SELECT COUNT(*) FROM teacher) = 40 AND
    (SELECT COUNT(*) FROM course) = 80 AND
    (SELECT COUNT(*) FROM section) = 240 AND
    (SELECT COUNT(*) FROM enrollment) = 5000,
    'PASS',
    'FAIL'
  ) AS result,
  CONCAT(
    'student=', (SELECT COUNT(*) FROM student),
    ', teacher=', (SELECT COUNT(*) FROM teacher),
    ', course=', (SELECT COUNT(*) FROM course),
    ', section=', (SELECT COUNT(*) FROM section),
    ', enrollment=', (SELECT COUNT(*) FROM enrollment)
  ) AS detail;

-- 2) 外键完整性校验
INSERT INTO validation_results (test_name, result, detail)
SELECT
  'fk_student_major' AS test_name,
  IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result,
  CONCAT('orphan_rows=', COUNT(*)) AS detail
FROM student s
LEFT JOIN major m ON m.major_id = s.major_id
WHERE m.major_id IS NULL;

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'fk_student_department' AS test_name,
  IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result,
  CONCAT('orphan_rows=', COUNT(*)) AS detail
FROM student s
LEFT JOIN department d ON d.department_id = s.department_id
WHERE d.department_id IS NULL;

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'fk_enrollment_refs' AS test_name,
  IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result,
  CONCAT('orphan_rows=', COUNT(*)) AS detail
FROM enrollment e
LEFT JOIN student s ON s.student_id = e.student_id
LEFT JOIN section sc ON sc.section_id = e.section_id
WHERE s.student_id IS NULL OR sc.section_id IS NULL;

-- 3) 唯一约束校验（静态）
INSERT INTO validation_results (test_name, result, detail)
SELECT
  'unique_enrollment_pairs' AS test_name,
  IF(COALESCE(SUM(CASE WHEN t.cnt > 1 THEN 1 ELSE 0 END), 0) = 0, 'PASS', 'FAIL') AS result,
  CONCAT('duplicate_pairs=', COALESCE(SUM(CASE WHEN t.cnt > 1 THEN 1 ELSE 0 END), 0)) AS detail
FROM (
  SELECT student_id, section_id, COUNT(*) AS cnt
  FROM enrollment
  GROUP BY student_id, section_id
) t;

-- 4) 视图可用性校验
INSERT INTO validation_results (test_name, result, detail)
SELECT
  'view_v_student_gpa_non_empty',
  IF((SELECT COUNT(*) FROM v_student_gpa) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', (SELECT COUNT(*) FROM v_student_gpa));

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'view_v_course_enrollment_stat_non_empty',
  IF((SELECT COUNT(*) FROM v_course_enrollment_stat) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', (SELECT COUNT(*) FROM v_course_enrollment_stat));

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'view_v_teacher_teaching_load_non_empty',
  IF((SELECT COUNT(*) FROM v_teacher_teaching_load) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', (SELECT COUNT(*) FROM v_teacher_teaching_load));

DROP PROCEDURE IF EXISTS sp_test_duplicate_enrollment;
DROP PROCEDURE IF EXISTS sp_test_capacity_guard;
DROP PROCEDURE IF EXISTS sp_test_invalid_score_guard;
DROP PROCEDURE IF EXISTS sp_test_normal_flow;

DELIMITER $$

CREATE PROCEDURE sp_test_duplicate_enrollment(OUT p_result VARCHAR(10), OUT p_detail VARCHAR(255))
BEGIN
  DECLARE v_student_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_section_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_msg TEXT DEFAULT '';

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
  END;

  SELECT e.student_id, e.section_id
  INTO v_student_id, v_section_id
  FROM enrollment e
  JOIN section sc ON sc.section_id = e.section_id
  WHERE (
    SELECT COUNT(*)
    FROM enrollment ex
    WHERE ex.section_id = e.section_id
      AND ex.status <> 'DROPPED'
  ) < sc.capacity
  ORDER BY e.enrollment_id
  LIMIT 1;

  IF v_student_id IS NULL THEN
    SET p_result = 'FAIL';
    SET p_detail = 'No suitable enrollment row for duplicate test';
  ELSE
    INSERT INTO enrollment (
      student_id, section_id, enrolled_at, score, status, attempt_no, remarks
    )
    VALUES (
      v_student_id, v_section_id, NOW(), NULL, 'ENROLLED', 1, 'dup_test'
    );

    IF v_errno = 1062 THEN
      SET p_result = 'PASS';
      SET p_detail = 'Duplicate enrollment blocked by unique constraint';
    ELSE
      SET p_result = 'FAIL';
      SET p_detail = CONCAT('Expected errno=1062, actual errno=', v_errno, ', msg=', IFNULL(v_msg, ''));
      DELETE FROM enrollment
      WHERE student_id = v_student_id
        AND section_id = v_section_id
        AND remarks = 'dup_test';
    END IF;
  END IF;
END$$

CREATE PROCEDURE sp_test_capacity_guard(OUT p_result VARCHAR(10), OUT p_detail VARCHAR(255))
BEGIN
  DECLARE v_course_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_teacher_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_section_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_student_1 BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_student_2 BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_msg TEXT DEFAULT '';
  DECLARE v_section_no VARCHAR(20);

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
  END;

  SELECT MIN(course_id) INTO v_course_id FROM course;
  SELECT MIN(teacher_id) INTO v_teacher_id FROM teacher;
  SELECT student_id INTO v_student_1 FROM student ORDER BY student_id LIMIT 1;
  SELECT student_id INTO v_student_2 FROM student ORDER BY student_id LIMIT 1 OFFSET 1;

  IF v_course_id IS NULL OR v_teacher_id IS NULL OR v_student_1 IS NULL OR v_student_2 IS NULL THEN
    SET p_result = 'FAIL';
    SET p_detail = 'Not enough base data for capacity test';
  ELSE
    SET v_section_no = LEFT(CONCAT('CAP', DATE_FORMAT(NOW(6), '%H%i%s%f')), 20);

    SET v_errno = 0;
    INSERT INTO section (
      course_id, teacher_id, academic_year, semester, section_no, capacity,
      room, schedule_text, start_week, end_week
    )
    VALUES (
      v_course_id, v_teacher_id, '2025-2026', 'SPRING', v_section_no, 1,
      'TEST-001', 'Fri 08:00-09:40', 1, 16
    );

    SET v_section_id = LAST_INSERT_ID();

    SET v_errno = 0;
    INSERT INTO enrollment (
      student_id, section_id, enrolled_at, score, status, attempt_no, remarks
    )
    VALUES (
      v_student_1, v_section_id, NOW(), NULL, 'ENROLLED', 1, 'cap_test_1'
    );

    IF v_errno <> 0 THEN
      SET p_result = 'FAIL';
      SET p_detail = CONCAT('First insert failed unexpectedly, errno=', v_errno, ', msg=', IFNULL(v_msg, ''));
    ELSE
      SET v_errno = 0;
      SET v_msg = '';

      INSERT INTO enrollment (
        student_id, section_id, enrolled_at, score, status, attempt_no, remarks
      )
      VALUES (
        v_student_2, v_section_id, NOW(), NULL, 'ENROLLED', 1, 'cap_test_2'
      );

      IF v_errno = 1644 THEN
        SET p_result = 'PASS';
        SET p_detail = 'Capacity guard blocked second enrollment';
      ELSE
        SET p_result = 'FAIL';
        SET p_detail = CONCAT('Expected errno=1644, actual errno=', v_errno, ', msg=', IFNULL(v_msg, ''));
      END IF;
    END IF;

    DELETE FROM enrollment WHERE section_id = v_section_id;
    DELETE FROM section WHERE section_id = v_section_id;
  END IF;
END$$

CREATE PROCEDURE sp_test_invalid_score_guard(OUT p_result VARCHAR(10), OUT p_detail VARCHAR(255))
BEGIN
  DECLARE v_enrollment_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_old_score DECIMAL(5,2) DEFAULT NULL;
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_msg TEXT DEFAULT '';

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
  END;

  SELECT enrollment_id, score
  INTO v_enrollment_id, v_old_score
  FROM enrollment
  WHERE score IS NOT NULL
  ORDER BY enrollment_id
  LIMIT 1;

  IF v_enrollment_id IS NULL THEN
    SET p_result = 'FAIL';
    SET p_detail = 'No scored enrollment found for invalid score test';
  ELSE
    SET v_errno = 0;
    UPDATE enrollment
    SET score = 120.00
    WHERE enrollment_id = v_enrollment_id;

    IF v_errno IN (1644, 3819) THEN
      SET p_result = 'PASS';
      SET p_detail = CONCAT('Invalid score blocked, errno=', v_errno);
    ELSE
      SET p_result = 'FAIL';
      SET p_detail = CONCAT('Invalid score unexpectedly accepted, errno=', v_errno, ', msg=', IFNULL(v_msg, ''));
      UPDATE enrollment
      SET score = v_old_score
      WHERE enrollment_id = v_enrollment_id;
    END IF;
  END IF;
END$$

CREATE PROCEDURE sp_test_normal_flow(OUT p_result VARCHAR(10), OUT p_detail VARCHAR(255))
BEGIN
  DECLARE v_section_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_student_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_student_no VARCHAR(20) DEFAULT NULL;
  DECLARE v_before INT DEFAULT 0;
  DECLARE v_after INT DEFAULT 0;
  DECLARE v_score DECIMAL(5,2) DEFAULT NULL;
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_msg TEXT DEFAULT '';

  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
  END;

  SELECT sc.section_id
  INTO v_section_id
  FROM section sc
  LEFT JOIN enrollment e
    ON e.section_id = sc.section_id
   AND e.status <> 'DROPPED'
  GROUP BY sc.section_id, sc.capacity
  HAVING COUNT(e.enrollment_id) < sc.capacity
  ORDER BY sc.section_id
  LIMIT 1;

  IF v_section_id IS NULL THEN
    SET p_result = 'FAIL';
    SET p_detail = 'No section with available capacity';
  ELSE
    SELECT s.student_id, s.student_no
    INTO v_student_id, v_student_no
    FROM student s
    WHERE NOT EXISTS (
      SELECT 1
      FROM enrollment e2
      WHERE e2.student_id = s.student_id
        AND e2.section_id = v_section_id
    )
    ORDER BY s.student_id
    LIMIT 1;

    IF v_student_id IS NULL THEN
      SET p_result = 'FAIL';
      SET p_detail = 'No candidate student for normal flow test';
    ELSE
      SELECT COUNT(*) INTO v_before
      FROM enrollment
      WHERE student_id = v_student_id
        AND section_id = v_section_id;

      CALL sp_enroll_student(v_student_no, v_section_id);

      SELECT COUNT(*) INTO v_after
      FROM enrollment
      WHERE student_id = v_student_id
        AND section_id = v_section_id;

      IF v_after = v_before + 1 THEN
        CALL sp_record_score(v_student_no, v_section_id, 88.50);
        SELECT score INTO v_score
        FROM enrollment
        WHERE student_id = v_student_id
          AND section_id = v_section_id;

        IF v_score = 88.50 THEN
          SET p_result = 'PASS';
          SET p_detail = 'Enroll + score record succeeded';
        ELSE
          SET p_result = 'FAIL';
          SET p_detail = CONCAT('Score write failed, current score=', IFNULL(v_score, -1));
        END IF;
      ELSE
        SET p_result = 'FAIL';
        SET p_detail = CONCAT('Enrollment count not increased, errno=', v_errno, ', msg=', IFNULL(v_msg, ''));
      END IF;
    END IF;
  END IF;
END$$

DELIMITER ;

CALL sp_test_duplicate_enrollment(@dup_result, @dup_detail);
INSERT INTO validation_results (test_name, result, detail)
VALUES (
  'duplicate_enrollment_interception',
  IF(@dup_result = 'PASS', 'PASS', 'FAIL'),
  @dup_detail
);

CALL sp_test_capacity_guard(@cap_result, @cap_detail);
INSERT INTO validation_results (test_name, result, detail)
VALUES (
  'capacity_interception',
  IF(@cap_result = 'PASS', 'PASS', 'FAIL'),
  @cap_detail
);

CALL sp_test_invalid_score_guard(@score_result, @score_detail);
INSERT INTO validation_results (test_name, result, detail)
VALUES (
  'invalid_score_interception',
  IF(@score_result = 'PASS', 'PASS', 'FAIL'),
  @score_detail
);

CALL sp_test_normal_flow(@flow_result, @flow_detail);
INSERT INTO validation_results (test_name, result, detail)
VALUES (
  'normal_flow_procedure',
  IF(@flow_result = 'PASS', 'PASS', 'FAIL'),
  @flow_detail
);

-- 5) 报表可出数校验（对应 04_reports.sql 的核心查询）
INSERT INTO validation_results (test_name, result, detail)
SELECT
  'report_department_metric_non_empty',
  IF(COUNT(*) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', COUNT(*))
FROM (
  SELECT d.dept_name
  FROM department d
  LEFT JOIN student s ON s.department_id = d.department_id
  GROUP BY d.dept_name
) t;

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'report_term_trend_non_empty',
  IF(COUNT(*) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', COUNT(*))
FROM (
  SELECT sc.academic_year, sc.semester
  FROM section sc
  LEFT JOIN enrollment e ON e.section_id = sc.section_id
  GROUP BY sc.academic_year, sc.semester
) t;

INSERT INTO validation_results (test_name, result, detail)
SELECT
  'report_gpa_top_non_empty',
  IF(COUNT(*) > 0, 'PASS', 'FAIL'),
  CONCAT('rows=', COUNT(*))
FROM (
  SELECT student_id
  FROM v_student_gpa
  ORDER BY weighted_gpa DESC
  LIMIT 20
) t;

DROP PROCEDURE IF EXISTS sp_test_duplicate_enrollment;
DROP PROCEDURE IF EXISTS sp_test_capacity_guard;
DROP PROCEDURE IF EXISTS sp_test_invalid_score_guard;
DROP PROCEDURE IF EXISTS sp_test_normal_flow;

SELECT test_name, result, detail
FROM validation_results
ORDER BY test_name;

