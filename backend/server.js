// ============================================================
// ONLINE SKILL ASSESSMENT SYSTEM - BACKEND (Node.js + Express)
// ============================================================
// Install dependencies:
//   npm install express mysql2 bcryptjs jsonwebtoken cors dotenv express-rate-limit helmet
// ============================================================

const express    = require('express');
const mysql      = require('mysql2/promise');
const bcrypt     = require('bcryptjs');
const jwt        = require('jsonwebtoken');
const cors       = require('cors');
const helmet     = require('helmet');
const rateLimit  = require('express-rate-limit');
require('dotenv').config();

const app  = express();
const PORT = process.env.PORT || 5000;
const JWT_SECRET = process.env.JWT_SECRET || 'skill_assessment_secret_key_2024';

// ============================================================
// MIDDLEWARE
// ============================================================
app.use(helmet());
app.use(cors({ origin: process.env.FRONTEND_URL || 'http://localhost:3000', credentials: true }));
app.use(express.json());

// Rate limiting
const limiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 200 });
app.use('/api/', limiter);

// ============================================================
// DATABASE CONNECTION POOL
// ============================================================
const pool = mysql.createPool({
    host     : process.env.DB_HOST     || 'localhost',
    user     : process.env.DB_USER     || 'root',
    password : process.env.DB_PASSWORD || '',
    database : process.env.DB_NAME     || 'skill_assessment_db',
    waitForConnections: true,
    connectionLimit   : 10,
});

// Test DB connection
(async () => {
    try {
        const conn = await pool.getConnection();
        console.log('✅ Database connected successfully');
        conn.release();
    } catch (err) {
        console.error('❌ Database connection failed:', err.message);
    }
})();

// ============================================================
// AUTH MIDDLEWARE
// ============================================================
const authenticateToken = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    const token = authHeader && authHeader.split(' ')[1];
    if (!token) return res.status(401).json({ error: 'Access token required' });

    jwt.verify(token, JWT_SECRET, (err, user) => {
        if (err) return res.status(403).json({ error: 'Invalid or expired token' });
        req.user = user;
        next();
    });
};

const requireAdmin = (req, res, next) => {
    if (req.user.role !== 'admin') return res.status(403).json({ error: 'Admin access required' });
    next();
};

// ============================================================
// HELPER FUNCTIONS
// ============================================================
const generateToken = (user) => jwt.sign(
    { user_id: user.user_id, email: user.email, role: user.role, full_name: user.full_name },
    JWT_SECRET, { expiresIn: '8h' }
);

// ============================================================
// AUTH ROUTES
// ============================================================

// POST /api/auth/register
app.post('/api/auth/register', async (req, res) => {
    const { full_name, email, password, phone } = req.body;
    if (!full_name || !email || !password)
        return res.status(400).json({ error: 'Name, email and password are required' });

    try {
        const [existing] = await pool.query('SELECT user_id FROM users WHERE email = ?', [email]);
        if (existing.length > 0) return res.status(409).json({ error: 'Email already registered' });

        const hash = await bcrypt.hash(password, 10);
        const [result] = await pool.query(
            'INSERT INTO users (full_name, email, password_hash, phone) VALUES (?, ?, ?, ?)',
            [full_name, email, hash, phone || null]
        );
        const user = { user_id: result.insertId, email, role: 'student', full_name };
        res.status(201).json({ message: 'Registration successful', token: generateToken(user), user });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/auth/login
app.post('/api/auth/login', async (req, res) => {
    const { email, password } = req.body;
    if (!email || !password) return res.status(400).json({ error: 'Email and password required' });

    try {
        const [rows] = await pool.query('SELECT * FROM users WHERE email = ? AND is_active = TRUE', [email]);
        if (rows.length === 0) return res.status(401).json({ error: 'Invalid credentials' });

        const user = rows[0];
        const valid = await bcrypt.compare(password, user.password_hash);
        if (!valid) return res.status(401).json({ error: 'Invalid credentials' });

        const tokenUser = { user_id: user.user_id, email: user.email, role: user.role, full_name: user.full_name };
        res.json({
            message: 'Login successful',
            token: generateToken(tokenUser),
            user: { user_id: user.user_id, full_name: user.full_name, email: user.email, role: user.role, phone: user.phone }
        });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/auth/me
app.get('/api/auth/me', authenticateToken, async (req, res) => {
    try {
        const [rows] = await pool.query(
            'SELECT user_id, full_name, email, role, phone, created_at FROM users WHERE user_id = ?',
            [req.user.user_id]
        );
        if (rows.length === 0) return res.status(404).json({ error: 'User not found' });
        res.json(rows[0]);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// ============================================================
// EXAM ROUTES
// ============================================================

// GET /api/exams - list all active exams
app.get('/api/exams', authenticateToken, async (req, res) => {
    try {
        const [exams] = await pool.query(`
            SELECT e.*, c.name AS category_name,
                   (SELECT COUNT(*) FROM exam_registrations er WHERE er.exam_id = e.exam_id) AS registered_count,
                   (SELECT status FROM exam_registrations WHERE user_id = ? AND exam_id = e.exam_id LIMIT 1) AS my_status
            FROM exams e
            LEFT JOIN categories c ON e.category_id = c.category_id
            WHERE e.is_active = TRUE
            ORDER BY e.created_at DESC`, [req.user.user_id]);
        res.json(exams);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/exams/:id - exam details with sections
app.get('/api/exams/:id', authenticateToken, async (req, res) => {
    try {
        const [exams] = await pool.query(`
            SELECT e.*, c.name AS category_name
            FROM exams e
            LEFT JOIN categories c ON e.category_id = c.category_id
            WHERE e.exam_id = ?`, [req.params.id]);
        if (exams.length === 0) return res.status(404).json({ error: 'Exam not found' });

        const [sections] = await pool.query(
            'SELECT * FROM sections WHERE exam_id = ? ORDER BY display_order', [req.params.id]);

        res.json({ ...exams[0], sections });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/exams/:id/register
app.post('/api/exams/:id/register', authenticateToken, async (req, res) => {
    try {
        const [existing] = await pool.query(
            'SELECT * FROM exam_registrations WHERE user_id = ? AND exam_id = ?',
            [req.user.user_id, req.params.id]);
        if (existing.length > 0) return res.status(409).json({ error: 'Already registered' });

        await pool.query(
            'INSERT INTO exam_registrations (user_id, exam_id) VALUES (?, ?)',
            [req.user.user_id, req.params.id]);
        res.json({ message: 'Registered successfully' });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// ============================================================
// ATTEMPT ROUTES
// ============================================================

// POST /api/attempts/start - start exam
app.post('/api/attempts/start', authenticateToken, async (req, res) => {
    const { exam_id } = req.body;
    try {
        // Check registration
        const [reg] = await pool.query(
            'SELECT * FROM exam_registrations WHERE user_id = ? AND exam_id = ?',
            [req.user.user_id, exam_id]);
        if (reg.length === 0) return res.status(403).json({ error: 'Not registered for this exam' });
        if (reg[0].status === 'completed') return res.status(403).json({ error: 'Already completed this exam' });

        // Check for existing in-progress attempt
        const [existing] = await pool.query(
            'SELECT * FROM exam_attempts WHERE user_id = ? AND exam_id = ? AND status = "in_progress"',
            [req.user.user_id, exam_id]);
        if (existing.length > 0) return res.json({ attempt_id: existing[0].attempt_id, message: 'Resuming attempt' });

        // Create new attempt
        const ip = req.ip || req.connection.remoteAddress;
        const browser = req.headers['user-agent'];
        const [result] = await pool.query(
            'INSERT INTO exam_attempts (user_id, exam_id, ip_address, browser_info) VALUES (?, ?, ?, ?)',
            [req.user.user_id, exam_id, ip, browser]);

        // Update registration status
        await pool.query(
            'UPDATE exam_registrations SET status = "started" WHERE user_id = ? AND exam_id = ?',
            [req.user.user_id, exam_id]);

        res.json({ attempt_id: result.insertId, message: 'Exam started' });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/attempts/:id/questions - get all questions for an attempt
app.get('/api/attempts/:id/questions', authenticateToken, async (req, res) => {
    try {
        const [attempt] = await pool.query(
            'SELECT * FROM exam_attempts WHERE attempt_id = ? AND user_id = ?',
            [req.params.id, req.user.user_id]);
        if (attempt.length === 0) return res.status(404).json({ error: 'Attempt not found' });

        const examId = attempt[0].exam_id;

        // Get exam with duration
        const [exam] = await pool.query('SELECT * FROM exams WHERE exam_id = ?', [examId]);

        // Get sections with questions and options
        const [sections] = await pool.query(
            'SELECT * FROM sections WHERE exam_id = ? ORDER BY display_order', [examId]);

        const [questions] = await pool.query(`
            SELECT q.question_id, q.section_id, q.question_text, q.question_type,
                   q.marks, q.negative_marks, q.image_url, q.display_order
            FROM questions q
            WHERE q.exam_id = ? AND q.is_active = TRUE
            ORDER BY q.section_id, q.display_order`, [examId]);

        const [options] = await pool.query(`
            SELECT o.option_id, o.question_id, o.option_text, o.display_order
            FROM options o
            JOIN questions q ON o.question_id = q.question_id
            WHERE q.exam_id = ?
            ORDER BY o.display_order`, [examId]);

        // Get existing answers
        const [answers] = await pool.query(
            'SELECT * FROM user_answers WHERE attempt_id = ?', [req.params.id]);

        // Map options to questions
        const optionMap = {};
        options.forEach(o => {
            if (!optionMap[o.question_id]) optionMap[o.question_id] = [];
            optionMap[o.question_id].push(o);
        });

        const answerMap = {};
        answers.forEach(a => { answerMap[a.question_id] = a; });

        const questionsWithOptions = questions.map(q => ({
            ...q,
            options: optionMap[q.question_id] || [],
            saved_answer: answerMap[q.question_id] || null,
        }));

        const sectionsWithQuestions = sections.map(s => ({
            ...s,
            questions: questionsWithOptions.filter(q => q.section_id === s.section_id)
        }));

        // Calculate time remaining
        const startTime = new Date(attempt[0].start_time);
        const elapsed = Math.floor((Date.now() - startTime) / 1000);
        const totalSeconds = exam[0].duration_minutes * 60;
        const timeRemaining = Math.max(0, totalSeconds - elapsed);

        res.json({
            attempt: attempt[0],
            exam: exam[0],
            sections: sectionsWithQuestions,
            time_remaining: timeRemaining
        });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/attempts/:id/answer - save/update answer
app.post('/api/attempts/:id/answer', authenticateToken, async (req, res) => {
    const { question_id, selected_option, text_answer, is_marked_review, time_spent_secs } = req.body;
    try {
        const [attempt] = await pool.query(
            'SELECT * FROM exam_attempts WHERE attempt_id = ? AND user_id = ? AND status = "in_progress"',
            [req.params.id, req.user.user_id]);
        if (attempt.length === 0) return res.status(403).json({ error: 'Invalid or expired attempt' });

        const [question] = await pool.query(
            'SELECT * FROM questions WHERE question_id = ?', [question_id]);
        if (question.length === 0) return res.status(404).json({ error: 'Question not found' });

        let is_correct = null;
        let marks_awarded = 0;

        if (selected_option) {
            const [option] = await pool.query(
                'SELECT is_correct FROM options WHERE option_id = ?', [selected_option]);
            if (option.length > 0) {
                is_correct = option[0].is_correct;
                marks_awarded = is_correct ? question[0].marks : -question[0].negative_marks;
            }
        }

        await pool.query(`
            INSERT INTO user_answers 
                (attempt_id, question_id, selected_option, text_answer, is_correct, marks_awarded, is_marked_review, time_spent_secs)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE
                selected_option = VALUES(selected_option),
                text_answer     = VALUES(text_answer),
                is_correct      = VALUES(is_correct),
                marks_awarded   = VALUES(marks_awarded),
                is_marked_review = VALUES(is_marked_review),
                time_spent_secs = VALUES(time_spent_secs)`,
            [req.params.id, question_id, selected_option || null, text_answer || null,
             is_correct, marks_awarded, is_marked_review || false, time_spent_secs || 0]);

        res.json({ message: 'Answer saved', is_correct, marks_awarded });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/attempts/:id/submit - submit exam
app.post('/api/attempts/:id/submit', authenticateToken, async (req, res) => {
    try {
        const [attempt] = await pool.query(
            'SELECT * FROM exam_attempts WHERE attempt_id = ? AND user_id = ?',
            [req.params.id, req.user.user_id]);
        if (attempt.length === 0) return res.status(404).json({ error: 'Attempt not found' });
        if (attempt[0].status !== 'in_progress')
            return res.status(400).json({ error: 'Exam already submitted' });

        // Calculate result using stored procedure
        await pool.query('CALL CalculateResult(?)', [req.params.id]);

        // Get result
        const [result] = await pool.query(
            'SELECT * FROM results WHERE attempt_id = ?', [req.params.id]);

        // Update registration
        await pool.query(
            'UPDATE exam_registrations SET status = "completed" WHERE user_id = ? AND exam_id = ?',
            [req.user.user_id, attempt[0].exam_id]);

        res.json({ message: 'Exam submitted successfully', result: result[0] });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/attempts/:id/proctor - log proctoring event
app.post('/api/attempts/:id/proctor', authenticateToken, async (req, res) => {
    const { event_type, description } = req.body;
    try {
        await pool.query(
            'INSERT INTO proctoring_logs (attempt_id, event_type, description) VALUES (?, ?, ?)',
            [req.params.id, event_type, description]);

        if (event_type === 'tab_switch') {
            await pool.query(
                'UPDATE exam_attempts SET tab_switches = tab_switches + 1 WHERE attempt_id = ?',
                [req.params.id]);
        }
        res.json({ message: 'Event logged' });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// ============================================================
// RESULTS ROUTES
// ============================================================

// GET /api/results/:attempt_id
app.get('/api/results/:attempt_id', authenticateToken, async (req, res) => {
    try {
        const [result] = await pool.query(`
            SELECT r.*, e.title AS exam_title, e.pass_marks, e.duration_minutes,
                   ea.start_time, ea.end_time, ea.time_taken_secs, ea.tab_switches
            FROM results r
            JOIN exams e ON r.exam_id = e.exam_id
            JOIN exam_attempts ea ON r.attempt_id = ea.attempt_id
            WHERE r.attempt_id = ? AND r.user_id = ?`,
            [req.params.attempt_id, req.user.user_id]);

        if (result.length === 0) return res.status(404).json({ error: 'Result not found' });

        const [sectionScores] = await pool.query(`
            SELECT ss.*, s.name AS section_name
            FROM section_scores ss
            JOIN sections s ON ss.section_id = s.section_id
            WHERE ss.result_id = ?`, [result[0].result_id]);

        res.json({ ...result[0], section_scores: sectionScores });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/results/user/history - user's exam history
app.get('/api/results/user/history', authenticateToken, async (req, res) => {
    try {
        const [history] = await pool.query(`
            SELECT r.*, e.title AS exam_title, e.duration_minutes, ea.start_time
            FROM results r
            JOIN exams e ON r.exam_id = e.exam_id
            JOIN exam_attempts ea ON r.attempt_id = ea.attempt_id
            WHERE r.user_id = ?
            ORDER BY r.generated_at DESC`, [req.user.user_id]);
        res.json(history);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/leaderboard/:exam_id
app.get('/api/leaderboard/:exam_id', authenticateToken, async (req, res) => {
    try {
        const [rows] = await pool.query(`
            SELECT full_name, email, total_score, max_score, percentage, pass_fail, rank_in_exam, correct, wrong
            FROM leaderboard
            WHERE exam_id = ?
            ORDER BY rank_in_exam
            LIMIT 50`, [req.params.exam_id]);
        res.json(rows);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// ============================================================
// ADMIN ROUTES
// ============================================================

// GET /api/admin/dashboard
app.get('/api/admin/dashboard', authenticateToken, requireAdmin, async (req, res) => {
    try {
        const [[users]] = await pool.query('SELECT COUNT(*) AS total FROM users WHERE role = "student"');
        const [[exams]] = await pool.query('SELECT COUNT(*) AS total FROM exams WHERE is_active = TRUE');
        const [[attempts]] = await pool.query('SELECT COUNT(*) AS total FROM exam_attempts');
        const [[completed]] = await pool.query('SELECT COUNT(*) AS total FROM results');
        const [recentAttempts] = await pool.query(`
            SELECT ea.attempt_id, u.full_name, e.title, ea.status, ea.start_time
            FROM exam_attempts ea
            JOIN users u ON ea.user_id = u.user_id
            JOIN exams e ON ea.exam_id = e.exam_id
            ORDER BY ea.start_time DESC LIMIT 10`);

        res.json({
            stats: {
                total_students: users.total,
                active_exams  : exams.total,
                total_attempts: attempts.total,
                completed     : completed.total,
            },
            recent_attempts: recentAttempts
        });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/admin/exam-stats
app.get('/api/admin/exam-stats', authenticateToken, requireAdmin, async (req, res) => {
    try {
        const [stats] = await pool.query('SELECT * FROM exam_stats');
        res.json(stats);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/admin/exams - create exam
app.post('/api/admin/exams', authenticateToken, requireAdmin, async (req, res) => {
    const { title, description, category_id, total_marks, pass_marks, duration_minutes,
            total_questions, difficulty, instructions } = req.body;
    try {
        const [result] = await pool.query(
            `INSERT INTO exams (title, description, category_id, total_marks, pass_marks, 
             duration_minutes, total_questions, difficulty, instructions, created_by)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
            [title, description, category_id, total_marks, pass_marks,
             duration_minutes, total_questions, difficulty, instructions, req.user.user_id]);
        res.status(201).json({ exam_id: result.insertId, message: 'Exam created' });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/admin/questions - add question
app.post('/api/admin/questions', authenticateToken, requireAdmin, async (req, res) => {
    const { section_id, exam_id, question_text, question_type, marks, negative_marks,
            difficulty, explanation, options } = req.body;
    const conn = await pool.getConnection();
    try {
        await conn.beginTransaction();
        const [qResult] = await conn.query(
            `INSERT INTO questions (section_id, exam_id, question_text, question_type, marks, 
             negative_marks, difficulty, explanation) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
            [section_id, exam_id, question_text, question_type, marks, negative_marks, difficulty, explanation]);

        const questionId = qResult.insertId;
        if (options && options.length > 0) {
            for (const [i, opt] of options.entries()) {
                await conn.query(
                    'INSERT INTO options (question_id, option_text, is_correct, display_order) VALUES (?, ?, ?, ?)',
                    [questionId, opt.text, opt.is_correct, i + 1]);
            }
        }
        await conn.commit();
        res.status(201).json({ question_id: questionId, message: 'Question added' });
    } catch (err) {
        await conn.rollback();
        res.status(500).json({ error: err.message });
    } finally {
        conn.release();
    }
});

// ============================================================
// CATEGORIES
// ============================================================
app.get('/api/categories', async (req, res) => {
    try {
        const [rows] = await pool.query('SELECT * FROM categories ORDER BY name');
        res.json(rows);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// Health check
app.get('/api/health', (req, res) => res.json({ status: 'ok', timestamp: new Date() }));

// 404 handler
app.use((req, res) => res.status(404).json({ error: 'Route not found' }));

// Error handler
app.use((err, req, res, next) => {
    console.error(err.stack);
    res.status(500).json({ error: 'Internal server error' });
});

app.listen(PORT, () => console.log(`🚀 Server running on http://localhost:${PORT}`));