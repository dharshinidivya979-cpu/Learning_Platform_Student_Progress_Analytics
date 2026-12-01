# Learning Platform & Student Progress Analytics

An advanced-level MySQL project for an online education platform: learners, trainers, courses, lessons, enrolments, payments, assessments and certificate eligibility.

| | |
|---|---|
| **Database name** | `learning_db` |
| **SQL file** | `Learning_Platform_Student_Progress_Analytics.sql` |
| **Database** | MySQL 8.0 or newer |
| **Tool** | MySQL Workbench |
| **Currency in sample data** | INR |

---

## 1. Business goal

Run a learning platform database that tracks who is enrolled in what, how far each learner has progressed, how they perform in quizzes and exams, whether they have paid, and whether they have earned a certificate.

## 2. Modules covered

| Module | Where it lives |
|---|---|
| Student and trainer profiles | `Students`, `Trainers` |
| Course and topic catalogue | `Courses`, `Course_Topics`, `Lessons` |
| Enrollment and payment records | `Enrollments`, `Payments`, `sp_enroll_student` |
| Lesson progress tracking | `Lesson_Progress`, `sp_update_progress`, `fn_progress_pct` |
| Quiz and assessment attempts | `Assessments`, `Attempts`, `sp_record_attempt` |
| Completion criteria | function `fn_is_eligible` (four rules, see section 5) |
| Certificate eligibility and issuance | `Certificates`, `sp_issue_certificate` |

## 3. Database schema (12 tables)

The 11 suggested tables plus `Course_Trainers`, the link table that makes trainers and courses many-to-many.

```
Students ──< Enrollments >── Courses >──< Trainers   (via Course_Trainers)
                 │               │
                 │               ├──< Course_Topics ──< Lessons
                 │               └──< Assessments
                 ├──< Lesson_Progress >── Lessons
                 ├──< Attempts >── Assessments
                 ├──< Payments
                 └──1 Certificates
```

| Table | Purpose |
|---|---|
| `Students` | Learner profile |
| `Trainers` | Trainer profile and expertise |
| `Courses` | Code, title, level, price, minimum completion %, status (`DRAFT`, `PUBLISHED`, `ARCHIVED`) |
| `Course_Trainers` | **Many-to-many** link between courses and trainers, with role (`LEAD`, `ASSISTANT`) |
| `Course_Topics` | Ordered topics inside a course |
| `Lessons` | Ordered lessons with duration and a mandatory flag |
| `Enrollments` | **Many-to-many** link between students and courses, one row per pair |
| `Lesson_Progress` | One row per enrollment and lesson: status, minutes spent, completion time |
| `Assessments` | Quizzes and final exams with pass score and attempt limit |
| `Attempts` | Every attempt with score and pass/fail (filled by a trigger) |
| `Certificates` | One certificate per enrollment with unique code |
| `Payments` | Payments with method and status (`SUCCESS`, `FAILED`, `REFUNDED`) |

## 4. Advanced SQL topics demonstrated

| Topic | Example in the project |
|---|---|
| **Many-to-many design** | `Enrollments` (students and courses), `Course_Trainers` (trainers and courses) |
| **Progress aggregation** | `vw_enrollment_progress`, `fn_progress_pct` |
| **CTEs** | Eligibility report built from a chain of CTEs, at-risk students, monthly trends |
| **Window functions** | `RANK`, `DENSE_RANK`, `NTILE`, `LAG`, `FIRST_VALUE`, running `SUM() OVER` |
| **Stored procedures** | `sp_enroll_student`, `sp_update_progress`, `sp_record_attempt`, `sp_issue_certificate`, `sp_drop_enrollment` |
| **Triggers (7)** | Published-course check, dropped-enrollment lock, lesson-belongs-to-course check, attempt numbering and pass/fail, certificate guard, overpayment guard |
| **Views** | `vw_enrollment_progress`, `vw_student_summary`, `vw_course_revenue` |
| **Transaction logic** | Enrolment with payment and progress rows, certificate issuance, drop with automatic refund |
| **Completion-rule queries** | `fn_is_eligible` and report 5A showing each rule separately |
| **Indexing** | Student name, enrollment course/status, progress status, attempts, payments |

## 5. Completion rules (certificate eligibility)

`fn_is_eligible(enrollment_id)` returns 1 only when **all four** rules are met:

1. Every **mandatory** lesson is completed.
2. Overall progress is at least the course's `min_completion_pct` (80%, or 90% for the Web Development course).
3. Every **required** assessment has been passed at least once.
4. The course is **fully paid** (successful payments are at least the price; free courses always pass).

A certificate cannot be created unless the function returns 1. The `trg_cert_before_insert` trigger enforces this even for direct `INSERT` statements.

## 6. Other business rules

- Only `PUBLISHED` courses accept enrollments.
- A student can enrol in a course only once.
- A lesson can only be tracked for the course the student is enrolled in.
- Each assessment allows at most 3 attempts. Scores must be between 0 and the maximum score.
- Successful payments can never exceed the course price.
- A dropped enrollment cannot be reactivated.
- Dropping an enrollment with **no completed lesson** refunds all successful payments automatically.

## 7. How to connect and run

### Requirements
- MySQL Server 8.0 or newer and MySQL Workbench installed
- A MySQL account that can create databases (`root` is simplest)

### Steps in MySQL Workbench
1. Open Workbench and click the **+** next to *MySQL Connections*.
2. Enter a name (for example `Local`), hostname `127.0.0.1`, port `3306`, username `root`.
3. Click **Test Connection**, enter the password, then **OK**.
4. Double-click the connection to open it.
5. Choose **File → Open SQL Script** and select `Learning_Platform_Student_Progress_Analytics.sql`.
6. Click the **lightning bolt** (or **Ctrl+Shift+Enter**) to run the whole file once.
7. Check the result tabs at the bottom. The first tabs show the certificates issued while loading, followed by a row-count table and then every report.
8. Right-click the *Schemas* panel and choose **Refresh All** to see `learning_db`.

### Optional: run from the command line
```
mysql -u root -p < Learning_Platform_Student_Progress_Analytics.sql
```

> **Warning:** the file runs `DROP DATABASE IF EXISTS learning_db` first, so re-running it resets all data.

## 8. File layout

| Section | Content |
|---|---|
| 1 | Tables, indexes, functions, triggers, procedures, views, sample data |
| 2 | Reports |
| 3 | Workflow demo |
| 4 | Expected-error tests (commented out) |

## 9. Sample data

10 students, 4 trainers, 5 courses (the fifth is a `DRAFT` course used to test the enrollment guard), 24 lessons, 8 assessments, 15 enrollments, 29 quiz and exam attempts and 7 issued certificates. Enrollment 14 is deliberately eligible but left without a certificate so the eligibility report shows an `ELIGIBLE - NOT ISSUED` row. Dates run from August to November 2026.

## 10. Reports (Section 2)

| Report | What it shows |
|---|---|
| 1 | Course enrollment totals, share % and popularity rank |
| 2 | Completion rate, dropout rate and average days to complete |
| 3A | Student progress per enrollment, ranked inside each course |
| 3B | One student's progress lesson by lesson (change `@enrollment_id`) |
| 3C | One row per student: enrollments, certificates, average progress |
| 4A | Trainer activity: learners, certificates, assessment scores |
| 4B | Trainer content: topics, lessons, hours |
| 5A | **Certificate eligibility** with every rule shown and the blocking reasons |
| 5B | Certificate summary by course |
| 6A | Course revenue with share % and rank |
| 6B | Monthly revenue, running total and growth |
| 7A, 7B | Assessment difficulty and score improvement between attempts |
| 8 | Lesson completion funnel (where learners drop off) |
| 9 | Engagement quartiles by study time |
| 10 | Students at risk: active, unfinished and silent for 14+ days |
| 11 | Monthly enrollment trend |

## 11. Workflow demo (Section 3)

Student 10 enrols in course 1 and pays. They complete the five mandatory lessons, fail the quiz once then pass it on retake, pass the final exam, and receive a certificate. Then student 4 enrols in course 3 and drops it with no progress, which triggers an automatic refund.

## 12. Expected-error tests (Section 4)

Commented out so that *Execute All* never stops. Remove the leading `--` from one statement at a time and run it with Ctrl+Enter. The ten tests cover:

- Duplicate enrollment and enrolling in a draft course
- Certificate before the rules are met, through the procedure and through a direct `INSERT`
- Assessment from another course and a score above the maximum
- Progress update on a dropped enrollment and reactivating a dropped enrollment
- Overpaying a course
- Exceeding the 3-attempt limit

## 13. Troubleshooting

| Problem | Fix |
|---|---|
| Error 1175 (safe update mode) | Already handled by `SET SQL_SAFE_UPDATES = 0` at the top. Run that line again in a new tab. |
| Error 1418 when creating a function | Connect as `root`. Functions are already declared `READS SQL DATA`. |
| *Unknown database `learning_db`* | Run the whole file first (Section 1). |
| `WITH`, `OVER` or `NTILE` syntax errors | MySQL is older than 8.0. Upgrade. |
| Data looks changed after the demo | Run the whole file again to reset. |

## 14. Ideas to extend

- Certificate expiry and renewal
- Course reviews and ratings
- Discount coupons applied in `sp_enroll_student`
- A web or Python front end that calls the stored procedures
