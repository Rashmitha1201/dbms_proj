-- ============================================================
-- ONLINE SKILL ASSESSMENT SYSTEM - DATABASE SCHEMA
-- Compatible with MySQL 8.0+ / PostgreSQL 14+
-- ============================================================

CREATE DATABASE IF NOT EXISTS skill_assessment_db;
USE skill_assessment_db;

-- ============================================================
-- USERS TABLE
-- ============================================================
CREATE TABLE users (
    user_id       INT AUTO_INCREMENT PRIMARY KEY,
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role          ENUM('student', 'admin', 'proctor') DEFAULT 'student',
    phone         VARCHAR(20),
    profile_pic   VARCHAR(255),
    is_active     BOOLEAN DEFAULT TRUE,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- ============================================================
-- CATEGORIES TABLE (e.g., Aptitude, Coding, Verbal, etc.)
-- ============================================================
CREATE TABLE categories (
    category_id   INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    description   TEXT,
    icon          VARCHAR(50),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- EXAMS TABLE
-- ============================================================
CREATE TABLE exams (
    exam_id          INT AUTO_INCREMENT PRIMARY KEY,
    title            VARCHAR(200) NOT NULL,
    description      TEXT,
    category_id      INT,
    total_marks      INT NOT NULL DEFAULT 0,
    pass_marks       INT NOT NULL DEFAULT 0,
    duration_minutes INT NOT NULL DEFAULT 60,
    total_questions  INT NOT NULL DEFAULT 0,
    difficulty       ENUM('Easy', 'Medium', 'Hard') DEFAULT 'Medium',
    instructions     TEXT,
    is_active        BOOLEAN DEFAULT TRUE,
    start_time       DATETIME,
    end_time         DATETIME,
    created_by       INT,
    created_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at       DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)  REFERENCES users(user_id) ON DELETE SET NULL
);

-- ============================================================
-- SECTIONS TABLE (each exam can have multiple sections)
-- ============================================================
CREATE TABLE sections (
    section_id      INT AUTO_INCREMENT PRIMARY KEY,
    exam_id         INT NOT NULL,
    name            VARCHAR(100) NOT NULL,
    description     TEXT,
    duration_minutes INT DEFAULT NULL,
    total_questions INT DEFAULT 0,
    marks_per_question DECIMAL(5,2) DEFAULT 1.00,
    negative_marks  DECIMAL(5,2) DEFAULT 0.00,
    display_order   INT DEFAULT 1,
    FOREIGN KEY (exam_id) REFERENCES exams(exam_id) ON DELETE CASCADE
);

-- ============================================================
-- QUESTIONS TABLE
-- ============================================================
CREATE TABLE questions (
    question_id    INT AUTO_INCREMENT PRIMARY KEY,
    section_id     INT NOT NULL,
    exam_id        INT NOT NULL,
    question_text  TEXT NOT NULL,
    question_type  ENUM('MCQ', 'MSQ', 'TRUE_FALSE', 'FILL_BLANK', 'CODING') DEFAULT 'MCQ',
    marks          DECIMAL(5,2) DEFAULT 1.00,
    negative_marks DECIMAL(5,2) DEFAULT 0.00,
    difficulty     ENUM('Easy', 'Medium', 'Hard') DEFAULT 'Medium',
    explanation    TEXT,
    image_url      VARCHAR(255),
    display_order  INT DEFAULT 1,
    is_active      BOOLEAN DEFAULT TRUE,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (section_id) REFERENCES sections(section_id) ON DELETE CASCADE,
    FOREIGN KEY (exam_id)    REFERENCES exams(exam_id) ON DELETE CASCADE
);

-- ============================================================
-- OPTIONS TABLE (choices for MCQ/MSQ questions)
-- ============================================================
CREATE TABLE options (
    option_id      INT AUTO_INCREMENT PRIMARY KEY,
    question_id    INT NOT NULL,
    option_text    TEXT NOT NULL,
    is_correct     BOOLEAN DEFAULT FALSE,
    display_order  INT DEFAULT 1,
    FOREIGN KEY (question_id) REFERENCES questions(question_id) ON DELETE CASCADE
);

-- ============================================================
-- EXAM REGISTRATIONS
-- ============================================================
CREATE TABLE exam_registrations (
    registration_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id         INT NOT NULL,
    exam_id         INT NOT NULL,
    registered_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    status          ENUM('registered', 'started', 'completed', 'disqualified') DEFAULT 'registered',
    UNIQUE KEY unique_reg (user_id, exam_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (exam_id) REFERENCES exams(exam_id) ON DELETE CASCADE
);

-- ============================================================
-- EXAM ATTEMPTS TABLE
-- ============================================================
CREATE TABLE exam_attempts (
    attempt_id      INT AUTO_INCREMENT PRIMARY KEY,
    user_id         INT NOT NULL,
    exam_id         INT NOT NULL,
    start_time      DATETIME DEFAULT CURRENT_TIMESTAMP,
    end_time        DATETIME,
    time_taken_secs INT,
    total_score     DECIMAL(8,2) DEFAULT 0,
    max_score       DECIMAL(8,2) DEFAULT 0,
    percentage      DECIMAL(5,2) DEFAULT 0,
    status          ENUM('in_progress', 'submitted', 'auto_submitted', 'terminated') DEFAULT 'in_progress',
    ip_address      VARCHAR(45),
    browser_info    VARCHAR(255),
    tab_switches    INT DEFAULT 0,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (exam_id) REFERENCES exams(exam_id) ON DELETE CASCADE
);

-- ============================================================
-- USER ANSWERS TABLE
-- ============================================================
CREATE TABLE user_answers (
    answer_id       INT AUTO_INCREMENT PRIMARY KEY,
    attempt_id      INT NOT NULL,
    question_id     INT NOT NULL,
    selected_option INT,                    -- for MCQ
    selected_options JSON,                  -- for MSQ (array of option_ids)
    text_answer     TEXT,                   -- for fill-in or coding
    is_correct      BOOLEAN,
    marks_awarded   DECIMAL(5,2) DEFAULT 0,
    is_marked_review BOOLEAN DEFAULT FALSE,
    time_spent_secs INT DEFAULT 0,
    answered_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (attempt_id)      REFERENCES exam_attempts(attempt_id) ON DELETE CASCADE,
    FOREIGN KEY (question_id)     REFERENCES questions(question_id) ON DELETE CASCADE,
    FOREIGN KEY (selected_option) REFERENCES options(option_id) ON DELETE SET NULL
);

-- ============================================================
-- RESULTS TABLE (finalized results)
-- ============================================================
CREATE TABLE results (
    result_id        INT AUTO_INCREMENT PRIMARY KEY,
    attempt_id       INT NOT NULL UNIQUE,
    user_id          INT NOT NULL,
    exam_id          INT NOT NULL,
    total_questions  INT,
    attempted        INT,
    correct          INT,
    wrong            INT,
    skipped          INT,
    total_score      DECIMAL(8,2),
    max_score        DECIMAL(8,2),
    percentage       DECIMAL(5,2),
    rank_in_exam     INT,
    pass_fail        ENUM('PASS', 'FAIL') DEFAULT 'FAIL',
    generated_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (attempt_id) REFERENCES exam_attempts(attempt_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id)    REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (exam_id)    REFERENCES exams(exam_id) ON DELETE CASCADE
);

-- ============================================================
-- SECTION-WISE SCORES
-- ============================================================
CREATE TABLE section_scores (
    score_id        INT AUTO_INCREMENT PRIMARY KEY,
    result_id       INT NOT NULL,
    section_id      INT NOT NULL,
    attempted       INT DEFAULT 0,
    correct         INT DEFAULT 0,
    wrong           INT DEFAULT 0,
    score           DECIMAL(8,2) DEFAULT 0,
    FOREIGN KEY (result_id)  REFERENCES results(result_id) ON DELETE CASCADE,
    FOREIGN KEY (section_id) REFERENCES sections(section_id) ON DELETE CASCADE
);

-- ============================================================
-- PROCTORING LOGS
-- ============================================================
CREATE TABLE proctoring_logs (
    log_id       INT AUTO_INCREMENT PRIMARY KEY,
    attempt_id   INT NOT NULL,
    event_type   ENUM('tab_switch', 'copy_paste', 'window_blur', 'fullscreen_exit', 'suspicious_activity') NOT NULL,
    event_time   DATETIME DEFAULT CURRENT_TIMESTAMP,
    description  TEXT,
    FOREIGN KEY (attempt_id) REFERENCES exam_attempts(attempt_id) ON DELETE CASCADE
);

-- ============================================================
-- NOTIFICATIONS
-- ============================================================
CREATE TABLE notifications (
    notif_id     INT AUTO_INCREMENT PRIMARY KEY,
    user_id      INT NOT NULL,
    title        VARCHAR(200),
    message      TEXT,
    is_read      BOOLEAN DEFAULT FALSE,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

-- ============================================================
-- SAMPLE DATA
-- ============================================================

-- Insert categories
INSERT INTO categories (name, description, icon) VALUES
('Quantitative Aptitude', 'Numerical ability and problem solving', 'calculator'),
('Verbal Ability', 'English language comprehension and grammar', 'book-open'),
('Logical Reasoning', 'Analytical and logical thinking', 'brain'),
('Programming Fundamentals', 'Core CS and programming concepts', 'code'),
('Data Structures & Algorithms', 'DSA problems and analysis', 'git-branch');

-- Insert admin user (password: Admin@123 - bcrypt hashed placeholder)
INSERT INTO users (full_name, email, password_hash, role) VALUES
('Admin User', 'admin@skilltest.com', '$2b$10$examplehashadmin', 'admin'),
('John Doe', 'john@example.com', '$2b$10$examplehashstudent', 'student'),
('Jane Smith', 'jane@example.com', '$2b$10$examplehashstudent2', 'student');

-- Insert a sample exam
INSERT INTO exams (title, description, category_id, total_marks, pass_marks, duration_minutes, total_questions, difficulty, instructions, created_by) VALUES
('TCS NQT Mock Test 2024', 
 'Full length mock test simulating TCS National Qualifier Test pattern',
 NULL, 100, 40, 90, 50, 'Medium',
 '1. This test contains 50 questions across 3 sections.\n2. Each correct answer carries 2 marks.\n3. There is 0.5 negative marking for wrong answers.\n4. You can navigate between questions freely.\n5. Do NOT switch tabs or windows during the exam.\n6. Click Submit only when you are done.',
 1);

-- Insert sections
INSERT INTO sections (exam_id, name, description, total_questions, marks_per_question, negative_marks, display_order) VALUES
(1, 'Verbal Ability', 'Reading comprehension, grammar, vocabulary', 15, 2.00, 0.50, 1),
(1, 'Quantitative Aptitude', 'Arithmetic, algebra, geometry, data interpretation', 20, 2.00, 0.50, 2),
(1, 'Logical Reasoning', 'Puzzles, patterns, analytical reasoning', 15, 2.00, 0.50, 3);

-- Insert sample questions - Verbal Section (section_id=1)
INSERT INTO questions (section_id, exam_id, question_text, question_type, marks, negative_marks, difficulty, display_order) VALUES
(1, 1, 'Choose the word most similar in meaning to "BENEVOLENT":', 'MCQ', 2, 0.5, 'Easy', 1),
(1, 1, 'Identify the grammatically correct sentence:', 'MCQ', 2, 0.5, 'Medium', 2),
(1, 1, 'Choose the antonym of "VERBOSE":', 'MCQ', 2, 0.5, 'Easy', 3),
(1, 1, 'Select the correctly spelled word:', 'MCQ', 2, 0.5, 'Easy', 4),
(1, 1, 'The passage suggests that the author''s primary concern is:', 'MCQ', 2, 0.5, 'Hard', 5);

-- Options for Q1 (Benevolent)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(1, 'Malicious', FALSE, 1),
(1, 'Kind-hearted', TRUE, 2),
(1, 'Indifferent', FALSE, 3),
(1, 'Arrogant', FALSE, 4);

-- Options for Q2 (Grammar)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(2, 'She don''t know the answer.', FALSE, 1),
(2, 'He have completed his work.', FALSE, 2),
(2, 'They are working on the project.', TRUE, 3),
(2, 'I has been waiting since morning.', FALSE, 4);

-- Options for Q3 (Verbose antonym)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(3, 'Talkative', FALSE, 1),
(3, 'Concise', TRUE, 2),
(3, 'Elaborate', FALSE, 3),
(3, 'Wordy', FALSE, 4);

-- Options for Q4 (Spelling)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(4, 'Accomodation', FALSE, 1),
(4, 'Accommodation', TRUE, 2),
(4, 'Acommodation', FALSE, 3),
(4, 'Acomodation', FALSE, 4);

-- Options for Q5 (Passage)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(5, 'Economic growth at any cost', FALSE, 1),
(5, 'Environmental sustainability', TRUE, 2),
(5, 'Technological advancement', FALSE, 3),
(5, 'Political stability', FALSE, 4);

-- Insert sample questions - Quant Section (section_id=2)
INSERT INTO questions (section_id, exam_id, question_text, question_type, marks, negative_marks, difficulty, display_order) VALUES
(2, 1, 'A train travels 360 km in 4 hours. What is its speed in m/s?', 'MCQ', 2, 0.5, 'Easy', 1),
(2, 1, 'If 20% of a number is 80, what is 35% of that number?', 'MCQ', 2, 0.5, 'Medium', 2),
(2, 1, 'The average of 5 consecutive even numbers is 30. What is the largest number?', 'MCQ', 2, 0.5, 'Medium', 3),
(2, 1, 'A shopkeeper buys goods for ₹800 and sells at 25% profit. What is the selling price?', 'MCQ', 2, 0.5, 'Easy', 4),
(2, 1, 'In how many ways can the letters of the word "ASSESS" be arranged?', 'MCQ', 2, 0.5, 'Hard', 5);

-- Options for Q6 (Train speed)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(6, '20 m/s', FALSE, 1),
(6, '25 m/s', TRUE, 2),
(6, '30 m/s', FALSE, 3),
(6, '22.5 m/s', FALSE, 4);

-- Options for Q7 (20% of number)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(7, '120', FALSE, 1),
(7, '140', TRUE, 2),
(7, '160', FALSE, 3),
(7, '180', FALSE, 4);

-- Options for Q8 (Consecutive even)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(8, '32', FALSE, 1),
(8, '34', TRUE, 2),
(8, '36', FALSE, 3),
(8, '38', FALSE, 4);

-- Options for Q9 (Profit)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(9, '₹900', FALSE, 1),
(9, '₹950', FALSE, 2),
(9, '₹1000', TRUE, 3),
(9, '₹1050', FALSE, 4);

-- Options for Q10 (Permutation ASSESS)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(10, '60', FALSE, 1),
(10, '120', TRUE, 2),
(10, '180', FALSE, 3),
(10, '240', FALSE, 4);

-- Insert sample questions - Logical Section (section_id=3)
INSERT INTO questions (section_id, exam_id, question_text, question_type, marks, negative_marks, difficulty, display_order) VALUES
(3, 1, 'Find the next number in the series: 2, 6, 12, 20, 30, ?', 'MCQ', 2, 0.5, 'Medium', 1),
(3, 1, 'If A is the brother of B, B is the sister of C, C is the father of D, then what is A to D?', 'MCQ', 2, 0.5, 'Medium', 2),
(3, 1, 'All roses are flowers. Some flowers fade quickly. Which conclusion is valid?', 'MCQ', 2, 0.5, 'Hard', 3),
(3, 1, 'In a row of 40 students, Ravi is 15th from the left. What is his position from the right?', 'MCQ', 2, 0.5, 'Easy', 4),
(3, 1, 'A is 3 years older than B. B is twice the age of C. If C is 10, what is A''s age?', 'MCQ', 2, 0.5, 'Medium', 5);

-- Options for Q11 (Series)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(11, '40', FALSE, 1),
(11, '42', TRUE, 2),
(11, '44', FALSE, 3),
(11, '46', FALSE, 4);

-- Options for Q12 (Family relation)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(12, 'Father', FALSE, 1),
(12, 'Uncle', TRUE, 2),
(12, 'Brother', FALSE, 3),
(12, 'Grandfather', FALSE, 4);

-- Options for Q13 (Syllogism)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(13, 'All roses fade quickly', FALSE, 1),
(13, 'Some roses may fade quickly', TRUE, 2),
(13, 'No roses fade quickly', FALSE, 3),
(13, 'All flowers are roses', FALSE, 4);

-- Options for Q14 (Position)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(14, '24th', FALSE, 1),
(14, '25th', FALSE, 2),
(14, '26th', TRUE, 3),
(14, '27th', FALSE, 4);

-- Options for Q15 (Age problem)
INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES
(15, '20', FALSE, 1),
(15, '23', TRUE, 2),
(15, '25', FALSE, 3),
(15, '21', FALSE, 4);

-- ============================================================
-- USEFUL VIEWS
-- ============================================================

-- Leaderboard view
CREATE OR REPLACE VIEW leaderboard AS
SELECT 
    r.result_id,
    r.exam_id,
    e.title AS exam_title,
    u.full_name,
    u.email,
    r.total_score,
    r.max_score,
    r.percentage,
    r.pass_fail,
    r.correct,
    r.wrong,
    r.skipped,
    r.rank_in_exam,
    r.generated_at
FROM results r
JOIN users u ON r.user_id = u.user_id
JOIN exams e ON r.exam_id = e.exam_id
ORDER BY r.exam_id, r.percentage DESC;

-- Exam stats view
CREATE OR REPLACE VIEW exam_stats AS
SELECT 
    e.exam_id,
    e.title,
    COUNT(DISTINCT ea.attempt_id) AS total_attempts,
    COUNT(DISTINCT CASE WHEN ea.status = 'submitted' THEN ea.attempt_id END) AS completed,
    AVG(r.percentage) AS avg_percentage,
    MAX(r.percentage) AS highest_score,
    MIN(r.percentage) AS lowest_score,
    COUNT(DISTINCT CASE WHEN r.pass_fail = 'PASS' THEN r.result_id END) AS pass_count
FROM exams e
LEFT JOIN exam_attempts ea ON e.exam_id = ea.exam_id
LEFT JOIN results r ON ea.attempt_id = r.attempt_id
GROUP BY e.exam_id, e.title;

-- ============================================================
-- STORED PROCEDURES
-- ============================================================

DELIMITER $$

-- Calculate and insert result after exam submission
CREATE PROCEDURE CalculateResult(IN p_attempt_id INT)
BEGIN
    DECLARE v_user_id INT;
    DECLARE v_exam_id INT;
    DECLARE v_total INT DEFAULT 0;
    DECLARE v_attempted INT DEFAULT 0;
    DECLARE v_correct INT DEFAULT 0;
    DECLARE v_wrong INT DEFAULT 0;
    DECLARE v_skipped INT DEFAULT 0;
    DECLARE v_score DECIMAL(8,2) DEFAULT 0;
    DECLARE v_max_score DECIMAL(8,2) DEFAULT 0;
    DECLARE v_pct DECIMAL(5,2) DEFAULT 0;
    DECLARE v_pass_marks INT;
    DECLARE v_pass_fail ENUM('PASS','FAIL');

    -- Get attempt info
    SELECT user_id, exam_id INTO v_user_id, v_exam_id
    FROM exam_attempts WHERE attempt_id = p_attempt_id;

    -- Count stats
    SELECT 
        COUNT(*),
        SUM(CASE WHEN is_correct = TRUE THEN 1 ELSE 0 END),
        SUM(CASE WHEN is_correct = FALSE AND selected_option IS NOT NULL THEN 1 ELSE 0 END),
        SUM(CASE WHEN selected_option IS NULL AND text_answer IS NULL THEN 1 ELSE 0 END),
        SUM(marks_awarded)
    INTO v_total, v_correct, v_wrong, v_skipped, v_score
    FROM user_answers WHERE attempt_id = p_attempt_id;

    SET v_attempted = v_correct + v_wrong;
    SET v_max_score = (SELECT total_marks FROM exams WHERE exam_id = v_exam_id);
    SET v_pct = IF(v_max_score > 0, (v_score / v_max_score) * 100, 0);
    
    SELECT pass_marks INTO v_pass_marks FROM exams WHERE exam_id = v_exam_id;
    SET v_pass_fail = IF(v_score >= v_pass_marks, 'PASS', 'FAIL');

    -- Insert result
    INSERT INTO results (attempt_id, user_id, exam_id, total_questions, attempted, correct, wrong, skipped,
                         total_score, max_score, percentage, pass_fail)
    VALUES (p_attempt_id, v_user_id, v_exam_id, v_total, v_attempted, v_correct, v_wrong, v_skipped,
            v_score, v_max_score, v_pct, v_pass_fail)
    ON DUPLICATE KEY UPDATE
        total_score = v_score, percentage = v_pct, pass_fail = v_pass_fail;

    -- Update attempt
    UPDATE exam_attempts
    SET status = 'submitted', end_time = NOW(), 
        total_score = v_score, percentage = v_pct
    WHERE attempt_id = p_attempt_id;

    -- Update ranks
    UPDATE results r1
    JOIN (
        SELECT result_id,
               RANK() OVER (PARTITION BY exam_id ORDER BY percentage DESC) AS rnk
        FROM results WHERE exam_id = v_exam_id
    ) r2 ON r1.result_id = r2.result_id
    SET r1.rank_in_exam = r2.rnk
    WHERE r1.exam_id = v_exam_id;

END$$

DELIMITER ;

-- ============================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================
CREATE INDEX idx_questions_section ON questions(section_id);
CREATE INDEX idx_answers_attempt   ON user_answers(attempt_id);
CREATE INDEX idx_attempts_user     ON exam_attempts(user_id);
CREATE INDEX idx_results_exam      ON results(exam_id);
CREATE INDEX idx_reg_user_exam     ON exam_registrations(user_id, exam_id);