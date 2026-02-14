-- 文件：02_seed_data.sql
-- 作用：写入基础字典数据（院系、专业）

USE lab2_course_selection;

INSERT INTO department (dept_code, dept_name, office_phone) VALUES
('CS',   'Computer Science', '0758-2100001'),
('MATH', 'Mathematics',      '0758-2100002'),
('PHY',  'Physics',          '0758-2100003'),
('CHEM', 'Chemistry',        '0758-2100004'),
('BIO',  'Biology',          '0758-2100005'),
('ECON', 'Economics',        '0758-2100006'),
('MGMT', 'Management',       '0758-2100007'),
('LANG', 'Foreign Languages','0758-2100008')
ON DUPLICATE KEY UPDATE
  dept_name = VALUES(dept_name),
  office_phone = VALUES(office_phone);

INSERT INTO major (department_id, major_code, major_name, degree_level) VALUES
((SELECT department_id FROM department WHERE dept_code = 'CS'),   'CS-SE',     'Software Engineering',        'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'CS'),   'CS-AI',     'Artificial Intelligence',     'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'MATH'), 'MATH-STAT', 'Statistics',                  'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'MATH'), 'MATH-AM',   'Applied Mathematics',         'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'PHY'),  'PHY-EE',    'Electronic Science',          'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'PHY'),  'PHY-APP',   'Applied Physics',             'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'CHEM'), 'CHEM-ENG',  'Chemical Engineering',        'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'CHEM'), 'CHEM-MAT',  'Materials Chemistry',         'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'BIO'),  'BIO-TEC',   'Biotechnology',               'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'BIO'),  'BIO-SCI',   'Biological Science',          'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'ECON'), 'ECON-FIN',  'Finance',                     'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'ECON'), 'ECON-INT',  'International Economics',     'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'MGMT'), 'MGMT-BUS',  'Business Administration',     'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'MGMT'), 'MGMT-ACC',  'Accounting',                  'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'LANG'), 'LANG-EN',   'English',                     'UNDERGRAD'),
((SELECT department_id FROM department WHERE dept_code = 'LANG'), 'LANG-JP',   'Japanese',                    'UNDERGRAD')
ON DUPLICATE KEY UPDATE
  major_name = VALUES(major_name),
  degree_level = VALUES(degree_level);

SELECT
  (SELECT COUNT(*) FROM department) AS department_count,
  (SELECT COUNT(*) FROM major) AS major_count;

