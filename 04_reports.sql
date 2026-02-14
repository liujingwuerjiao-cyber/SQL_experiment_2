-- 文件：04_reports.sql
-- 作用：报表与图表查询（DataGrip 结果网格可直接切换 Bar/Line/Pie）

USE lab2_course_selection;

-- 报表0：核心表记录数总览
SELECT 'department' AS x_axis, 'row_count' AS series, COUNT(*) AS value FROM department
UNION ALL
SELECT 'major', 'row_count', COUNT(*) FROM major
UNION ALL
SELECT 'student', 'row_count', COUNT(*) FROM student
UNION ALL
SELECT 'teacher', 'row_count', COUNT(*) FROM teacher
UNION ALL
SELECT 'course', 'row_count', COUNT(*) FROM course
UNION ALL
SELECT 'section', 'row_count', COUNT(*) FROM section
UNION ALL
SELECT 'enrollment', 'row_count', COUNT(*) FROM enrollment;

-- 报表1：院系维度（学生规模与平均成绩）
SELECT d.dept_name AS x_axis, 'student_count' AS series, COUNT(DISTINCT s.student_id) AS value
FROM department d
LEFT JOIN student s ON s.department_id = d.department_id
GROUP BY d.dept_name
UNION ALL
SELECT d.dept_name AS x_axis, 'avg_score' AS series, ROUND(COALESCE(AVG(e.score), 0), 2) AS value
FROM department d
LEFT JOIN student s ON s.department_id = d.department_id
LEFT JOIN enrollment e ON e.student_id = s.student_id
GROUP BY d.dept_name
ORDER BY x_axis, series;

-- 报表2：学期维度选课趋势
SELECT
  CONCAT(sc.academic_year, '-', sc.semester) AS x_axis,
  'enrollment_count' AS series,
  COUNT(e.enrollment_id) AS value
FROM section sc
LEFT JOIN enrollment e ON e.section_id = sc.section_id
GROUP BY sc.academic_year, sc.semester
ORDER BY sc.academic_year, FIELD(sc.semester, 'SPRING', 'SUMMER', 'FALL', 'WINTER');

-- 报表3：课程维度通过率 Top 10（仅统计有15条以上有效成绩的课程）
SELECT
  t.x_axis,
  'pass_rate' AS series,
  t.pass_rate AS value
FROM (
  SELECT
    c.course_name AS x_axis,
    ROUND(
      COALESCE(
        SUM(CASE WHEN e.score >= 60 THEN 1 ELSE 0 END) /
        NULLIF(SUM(CASE WHEN e.score IS NOT NULL THEN 1 ELSE 0 END), 0) * 100,
        0
      ),
      2
    ) AS pass_rate,
    SUM(CASE WHEN e.score IS NOT NULL THEN 1 ELSE 0 END) AS scored_count
  FROM course c
  JOIN section sc ON sc.course_id = c.course_id
  LEFT JOIN enrollment e ON e.section_id = sc.section_id
  GROUP BY c.course_id, c.course_name
) AS t
WHERE t.scored_count >= 15
ORDER BY value DESC, x_axis
LIMIT 10;

-- 报表4：教师维度教学负载 Top 15
SELECT
  v.teacher_name AS x_axis,
  'section_count' AS series,
  v.section_count AS value
FROM v_teacher_teaching_load v
ORDER BY value DESC, x_axis
LIMIT 15;

-- 报表5：学生 GPA Top 20
SELECT
  v.student_name AS x_axis,
  'gpa' AS series,
  v.weighted_gpa AS value
FROM v_student_gpa v
ORDER BY value DESC, v.average_score DESC, x_axis
LIMIT 20;

