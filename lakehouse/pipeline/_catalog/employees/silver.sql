-- 카탈로그: silver.employees. 이름·읽기 규칙은 _catalog/jaffle_shop/bronze.sql 머리말과 같다.
-- employee_snapshot: 한 행 = 스냅샷 날짜에 재직 중인 직원 한 명(부서, 직급, 급여, 부서장).
-- 부서에 직원이 없으면 직원 열이 NULL인 한 행. dt, hr 는 폴더 이름이라 열이 아니다.
CREATE SCHEMA IF NOT EXISTS silver.employees;

CREATE VIEW IF NOT EXISTS silver.employees.employee_snapshot AS
  FROM read_csv(lake_csv_pattern('silver.employees.employee_snapshot'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, allow_empty = getvariable('csv_allow_empty'),
                types = {
                  'snapshot_at': 'TIMESTAMP', 'bronze_run': 'VARCHAR',
                  'dept_no': 'VARCHAR', 'dept_name': 'VARCHAR', 'dept_manager_emp_no': 'INTEGER',
                  'emp_no': 'INTEGER', 'first_name': 'VARCHAR', 'last_name': 'VARCHAR', 'gender': 'VARCHAR',
                  'birth_date': 'DATE', 'hire_date': 'DATE', 'title': 'VARCHAR', 'salary': 'INTEGER'});
