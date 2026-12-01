-- 카탈로그: bronze.employees(수집 결과, 원본 형식 그대로). 이름·읽기 규칙은 _catalog/jaffle_shop/bronze.sql 머리말과 같다.
-- 폴더 규칙은 jaffle_shop 과 같다: <table>/dt=/hr=/<실행 시각>_<실행 ID>.csv. 쓰기는 lake_path('bronze.employees.<table>') 하나다.
CREATE SCHEMA IF NOT EXISTS bronze.employees;

CREATE VIEW IF NOT EXISTS bronze.employees.departments AS
  FROM read_csv(lake_csv_pattern('bronze.employees.departments'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'dept_no': 'VARCHAR', 'dept_name': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.employees.employees AS
  FROM read_csv(lake_csv_pattern('bronze.employees.employees'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'emp_no': 'VARCHAR', 'birth_date': 'VARCHAR', 'first_name': 'VARCHAR', 'last_name': 'VARCHAR',
                         'gender': 'VARCHAR', 'hire_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.employees.dept_emp AS
  FROM read_csv(lake_csv_pattern('bronze.employees.dept_emp'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'emp_no': 'VARCHAR', 'dept_no': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.employees.dept_manager AS
  FROM read_csv(lake_csv_pattern('bronze.employees.dept_manager'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'emp_no': 'VARCHAR', 'dept_no': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.employees.titles AS
  FROM read_csv(lake_csv_pattern('bronze.employees.titles'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'emp_no': 'VARCHAR', 'title': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.employees.salaries AS
  FROM read_csv(lake_csv_pattern('bronze.employees.salaries'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'emp_no': 'VARCHAR', 'salary': 'VARCHAR', 'from_date': 'VARCHAR', 'to_date': 'VARCHAR'});
