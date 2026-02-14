-- 实验2：数据库模型设计与ER图
-- 文件：01_schema.sql
-- 作用：创建数据库与核心表结构（MySQL 8.0）

DROP DATABASE IF EXISTS lab2_course_selection;
CREATE DATABASE lab2_course_selection
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE lab2_course_selection;

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

CREATE TABLE department (
  department_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  dept_code VARCHAR(20) NOT NULL,
  dept_name VARCHAR(100) NOT NULL,
  office_phone VARCHAR(30) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (department_id),
  UNIQUE KEY uk_department_code (dept_code),
  UNIQUE KEY uk_department_name (dept_name)
) ENGINE=InnoDB;

CREATE TABLE major (
  major_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  department_id BIGINT UNSIGNED NOT NULL,
  major_code VARCHAR(20) NOT NULL,
  major_name VARCHAR(100) NOT NULL,
  degree_level ENUM('UNDERGRAD', 'MASTER', 'PHD') NOT NULL DEFAULT 'UNDERGRAD',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (major_id),
  UNIQUE KEY uk_major_code (major_code),
  UNIQUE KEY uk_major_dept_name (department_id, major_name),
  CONSTRAINT fk_major_department
    FOREIGN KEY (department_id) REFERENCES department(department_id)
) ENGINE=InnoDB;

CREATE TABLE student (
  student_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  student_no VARCHAR(20) NOT NULL,
  full_name VARCHAR(80) NOT NULL,
  gender ENUM('M', 'F') NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  major_id BIGINT UNSIGNED NOT NULL,
  admission_year SMALLINT NOT NULL,
  class_name VARCHAR(40) NOT NULL,
  date_of_birth DATE NULL,
  email VARCHAR(120) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (student_id),
  UNIQUE KEY uk_student_no (student_no),
  UNIQUE KEY uk_student_email (email),
  KEY idx_student_department (department_id),
  KEY idx_student_major (major_id),
  CONSTRAINT fk_student_department
    FOREIGN KEY (department_id) REFERENCES department(department_id),
  CONSTRAINT fk_student_major
    FOREIGN KEY (major_id) REFERENCES major(major_id),
  CONSTRAINT chk_student_admission_year
    CHECK (admission_year BETWEEN 2010 AND 2035)
) ENGINE=InnoDB;

CREATE TABLE teacher (
  teacher_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  teacher_no VARCHAR(20) NOT NULL,
  full_name VARCHAR(80) NOT NULL,
  title ENUM('ASSISTANT', 'LECTURER', 'ASSOCIATE_PROFESSOR', 'PROFESSOR') NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  hire_year SMALLINT NOT NULL,
  email VARCHAR(120) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (teacher_id),
  UNIQUE KEY uk_teacher_no (teacher_no),
  UNIQUE KEY uk_teacher_email (email),
  KEY idx_teacher_department (department_id),
  CONSTRAINT fk_teacher_department
    FOREIGN KEY (department_id) REFERENCES department(department_id),
  CONSTRAINT chk_teacher_hire_year
    CHECK (hire_year BETWEEN 1990 AND 2035)
) ENGINE=InnoDB;

CREATE TABLE course (
  course_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  course_code VARCHAR(20) NOT NULL,
  course_name VARCHAR(120) NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  credit DECIMAL(3,1) NOT NULL,
  total_hours SMALLINT NOT NULL,
  course_type ENUM('REQUIRED', 'ELECTIVE') NOT NULL DEFAULT 'REQUIRED',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (course_id),
  UNIQUE KEY uk_course_code (course_code),
  KEY idx_course_department (department_id),
  CONSTRAINT fk_course_department
    FOREIGN KEY (department_id) REFERENCES department(department_id),
  CONSTRAINT chk_course_credit
    CHECK (credit BETWEEN 0.5 AND 10.0),
  CONSTRAINT chk_course_total_hours
    CHECK (total_hours BETWEEN 8 AND 200)
) ENGINE=InnoDB;

CREATE TABLE section (
  section_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  course_id BIGINT UNSIGNED NOT NULL,
  teacher_id BIGINT UNSIGNED NOT NULL,
  academic_year CHAR(9) NOT NULL,
  semester ENUM('SPRING', 'SUMMER', 'FALL', 'WINTER') NOT NULL,
  section_no VARCHAR(20) NOT NULL,
  capacity INT UNSIGNED NOT NULL DEFAULT 40,
  room VARCHAR(40) NULL,
  schedule_text VARCHAR(120) NULL,
  start_week TINYINT UNSIGNED NOT NULL DEFAULT 1,
  end_week TINYINT UNSIGNED NOT NULL DEFAULT 16,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (section_id),
  UNIQUE KEY uk_section_term (course_id, academic_year, semester, section_no),
  KEY idx_section_teacher (teacher_id),
  KEY idx_section_year_semester (academic_year, semester),
  CONSTRAINT fk_section_course
    FOREIGN KEY (course_id) REFERENCES course(course_id),
  CONSTRAINT fk_section_teacher
    FOREIGN KEY (teacher_id) REFERENCES teacher(teacher_id),
  CONSTRAINT chk_section_capacity
    CHECK (capacity BETWEEN 1 AND 300),
  CONSTRAINT chk_section_week
    CHECK (start_week <= end_week AND end_week <= 30)
) ENGINE=InnoDB;

CREATE TABLE course_prerequisite (
  course_id BIGINT UNSIGNED NOT NULL,
  prerequisite_course_id BIGINT UNSIGNED NOT NULL,
  required_score DECIMAL(5,2) NOT NULL DEFAULT 60.00,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (course_id, prerequisite_course_id),
  CONSTRAINT fk_prereq_course
    FOREIGN KEY (course_id) REFERENCES course(course_id),
  CONSTRAINT fk_prereq_required
    FOREIGN KEY (prerequisite_course_id) REFERENCES course(course_id),
  CONSTRAINT chk_prereq_not_self
    CHECK (course_id <> prerequisite_course_id),
  CONSTRAINT chk_required_score
    CHECK (required_score BETWEEN 0 AND 100)
) ENGINE=InnoDB;

CREATE TABLE enrollment (
  enrollment_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  student_id BIGINT UNSIGNED NOT NULL,
  section_id BIGINT UNSIGNED NOT NULL,
  enrolled_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  score DECIMAL(5,2) NULL,
  status ENUM('ENROLLED', 'COMPLETED', 'DROPPED') NOT NULL DEFAULT 'ENROLLED',
  attempt_no TINYINT UNSIGNED NOT NULL DEFAULT 1,
  remarks VARCHAR(255) NULL,
  PRIMARY KEY (enrollment_id),
  UNIQUE KEY uk_enrollment_student_section (student_id, section_id),
  KEY idx_enrollment_section (section_id),
  KEY idx_enrollment_score (score),
  CONSTRAINT fk_enrollment_student
    FOREIGN KEY (student_id) REFERENCES student(student_id),
  CONSTRAINT fk_enrollment_section
    FOREIGN KEY (section_id) REFERENCES section(section_id),
  CONSTRAINT chk_enrollment_score
    CHECK (score IS NULL OR (score >= 0 AND score <= 100))
) ENGINE=InnoDB;

