-- origin(MySQL employees) → source.<table>(EMP_AS_OF_DAY 하루에 유효한 행만)
-- 이력 표(dept_emp, dept_manager, titles, salaries)는 from_date <= 날짜 < to_date 인 행만 남긴다(현재 행은 to_date = 9999-01-01).
-- 직원은 그날 부서에 속한 사람만, 부서는 전체. 열 이름과 값 표기(날짜 YYYY-MM-DD)는 원천 그대로 둔다.
-- MySQL 이 떠 있어야 한다(README 2장). source 를 쓰는 단계라 _sample.sql(source view)은 읽지 않는다.
.read _init/base.sql
.read employees/_sample/_origin.sql
-- 참조 테이블(층 · 읽기/쓰기 · 이름 · 쓰임)
--   origin  읽기  emp_origin.employees.<table>             MySQL employees 6개 표(departments, employees, dept_emp, dept_manager, titles, salaries)
--   source  쓰기  <source_root>/employees/<table>.csv      스냅샷 날짜로 자른 6개 표

SET VARIABLE d = getvariable('emp_as_of_day');

CREATE TEMP TABLE dept_emp     AS FROM emp_origin.employees.dept_emp     WHERE from_date <= getvariable('d') AND to_date > getvariable('d');  -- 그날의 소속
CREATE TEMP TABLE dept_manager AS FROM emp_origin.employees.dept_manager WHERE from_date <= getvariable('d') AND to_date > getvariable('d');  -- 그날의 부서장
CREATE TEMP TABLE employees    AS FROM emp_origin.employees.employees    WHERE emp_no IN (SELECT emp_no FROM dept_emp);                      -- 그날 재직자
CREATE TEMP TABLE titles       AS FROM emp_origin.employees.titles
  WHERE from_date <= getvariable('d') AND to_date > getvariable('d') AND emp_no IN (SELECT emp_no FROM dept_emp);                -- 그날의 직급
CREATE TEMP TABLE salaries     AS FROM emp_origin.employees.salaries
  WHERE from_date <= getvariable('d') AND to_date > getvariable('d') AND emp_no IN (SELECT emp_no FROM dept_emp);                -- 그날의 급여
CREATE TEMP TABLE departments  AS FROM emp_origin.employees.departments;                                                         -- 부서 전체

COPY departments  TO (getvariable('source_root') || '/employees/departments.csv')  (FORMAT csv, HEADER true);
COPY employees    TO (getvariable('source_root') || '/employees/employees.csv')    (FORMAT csv, HEADER true);
COPY dept_emp     TO (getvariable('source_root') || '/employees/dept_emp.csv')     (FORMAT csv, HEADER true);
COPY dept_manager TO (getvariable('source_root') || '/employees/dept_manager.csv') (FORMAT csv, HEADER true);
COPY titles       TO (getvariable('source_root') || '/employees/titles.csv')       (FORMAT csv, HEADER true);
COPY salaries     TO (getvariable('source_root') || '/employees/salaries.csv')     (FORMAT csv, HEADER true);

SELECT * FROM (VALUES
  ('source.departments',  (SELECT count(*) FROM departments)),
  ('source.employees',    (SELECT count(*) FROM employees)),
  ('source.dept_emp',     (SELECT count(*) FROM dept_emp)),
  ('source.dept_manager', (SELECT count(*) FROM dept_manager)),
  ('source.titles',       (SELECT count(*) FROM titles)),
  ('source.salaries',     (SELECT count(*) FROM salaries))
) v(written, rows);
