-- 로컬 시험용 원본: source(스냅샷 날짜 하루 기준으로 자른 MySQL 표). tier가 아니다. 규칙은 jaffle_shop/_sample/_sample.sql 머리말과 같다.
-- 경로: <source_root>/employees/<table>.csv. 00 이 같은 경로로 쓴다.
-- 원본 형식을 바꾸지 않으므로 모든 열은 문자열로 읽는다(날짜는 YYYY-MM-DD).
CREATE VIEW IF NOT EXISTS source_departments AS
  FROM read_csv(getvariable('source_root') || '/employees/departments.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'dept_no': 'VARCHAR', 'dept_name': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_employees AS
  FROM read_csv(getvariable('source_root') || '/employees/employees.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'emp_no': 'VARCHAR', 'birth_date': 'VARCHAR', 'first_name': 'VARCHAR', 'last_name': 'VARCHAR',
                         'gender': 'VARCHAR', 'hire_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_dept_emp AS
  FROM read_csv(getvariable('source_root') || '/employees/dept_emp.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'emp_no': 'VARCHAR', 'dept_no': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_dept_manager AS
  FROM read_csv(getvariable('source_root') || '/employees/dept_manager.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'emp_no': 'VARCHAR', 'dept_no': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_titles AS
  FROM read_csv(getvariable('source_root') || '/employees/titles.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'emp_no': 'VARCHAR', 'title': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_salaries AS
  FROM read_csv(getvariable('source_root') || '/employees/salaries.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'emp_no': 'VARCHAR', 'salary': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});
