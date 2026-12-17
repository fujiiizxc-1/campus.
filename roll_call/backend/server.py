"""campus.'s JSON API for the system integration lab."""

import argparse
from contextlib import closing
from datetime import datetime, timezone
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import logging
from pathlib import Path
import re
import secrets
import sqlite3
import time
from urllib.parse import parse_qs, urlsplit

SCHEMA = """
CREATE TABLE IF NOT EXISTS accounts (
    username TEXT PRIMARY KEY CHECK (length(username) BETWEEN 1 AND 32),
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('student', 'teacher', 'admin')),
    name TEXT NOT NULL,
    course TEXT,
    registered_at TEXT,
    CHECK ((role = 'student') = (course IS NOT NULL))
);
CREATE TABLE IF NOT EXISTS subjects (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    teacher TEXT NOT NULL REFERENCES accounts(username)
);
CREATE TABLE IF NOT EXISTS enrollments (
    student TEXT REFERENCES accounts(username),
    subject TEXT REFERENCES subjects(id),
    grade REAL CHECK (grade BETWEEN 0 AND 100),
    PRIMARY KEY (student, subject)
);
CREATE TABLE IF NOT EXISTS sessions (
    token_hash TEXT PRIMARY KEY,
    username TEXT NOT NULL REFERENCES accounts(username),
    expires INTEGER NOT NULL
);
"""

SESSION_SECONDS = 8 * 60 * 60
MAX_BODY_BYTES = 8192
IDENTIFIER = re.compile(r'[a-zA-Z0-9_-]{1,32}')
DEV_ORIGIN = re.compile(r'http://(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?')
DUMMY_PASSWORD_HASH = f'{"00" * 16}:{"00" * 32}'
STAFF_DEMO = (
    ('teacher', 'Teacher123!', 'Alex Rivera', 'teacher'),
    ('teacher2', 'Teacher234!', 'Maya Cruz', 'teacher'),
    ('admin', 'Admin123!', 'School Registrar', 'admin'),
)
RESERVED_IDS = {account[0] for account in STAFF_DEMO}


class ApiError(Exception):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


def connect(path):
    db = sqlite3.connect(path)
    db.row_factory = sqlite3.Row
    db.execute('PRAGMA foreign_keys = ON')
    return db


def password_hash(password, salt=None):
    if salt is None:
        salt = secrets.token_bytes(16)
    digest = hashlib.pbkdf2_hmac('sha256', password.encode(), salt, 600_000)
    return f'{salt.hex()}:{digest.hex()}'


def token_hash(token):
    return hashlib.sha256(token.encode()).hexdigest()


def required_text(data, key, limit=100):
    value = data.get(key)
    if not isinstance(value, str) or not value.strip() or len(value.strip()) > limit:
        raise ApiError(400, f'Enter {key.replace("_", " ")} (up to {limit} characters).')
    value = value.strip()
    if not value.isprintable():
        raise ApiError(400, f'Enter printable characters for {key.replace("_", " ")}.')
    return value


def identifier(data, key):
    value = required_text(data, key, 32)
    if not IDENTIFIER.fullmatch(value):
        raise ApiError(400, f'Use only letters, numbers, hyphens and underscores for {key.replace("_", " ")}.')
    return value


def password_from(data, min_length=1):
    value = data.get('password')
    if not isinstance(value, str) or not min_length <= len(value) <= 128:
        raise ApiError(400, f'Enter a password between {min_length} and 128 characters.')
    return value


def session_for(db, account):
    token = secrets.token_urlsafe(32)
    now = int(time.time())
    db.execute('DELETE FROM sessions WHERE expires <= ?', (now,))
    db.execute(
        'INSERT INTO sessions VALUES (?, ?, ?)',
        (token_hash(token), account['username'], now + SESSION_SECONDS),
    )
    return {**{key: account[key] for key in ('role', 'name')}, 'token': token}


def register(db, data):
    student_id = identifier(data, 'student_id').lower()
    if student_id in RESERVED_IDS:
        raise ApiError(409, 'That student ID is reserved.')
    name = required_text(data, 'name')
    course = required_text(data, 'course')
    digest = password_hash(password_from(data, 8))
    result = db.execute(
        """INSERT INTO accounts(username, password_hash, role, name, course, registered_at)
           VALUES (?, ?, 'student', ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
           ON CONFLICT(username) DO NOTHING""",
        (student_id, digest, name, course),
    )
    if result.rowcount == 0:
        raise ApiError(409, 'That student ID is already registered.')
    return 201, session_for(db, {'username': student_id, 'role': 'student', 'name': name})


def login(db, data):
    username = identifier(data, 'username').lower()
    password = password_from(data)
    account = db.execute('SELECT * FROM accounts WHERE username = ?', (username,)).fetchone()
    stored_hash = account['password_hash'] if account else DUMMY_PASSWORD_HASH
    salt = bytes.fromhex(stored_hash.split(':', 1)[0])
    if not secrets.compare_digest(password_hash(password, salt), stored_hash) or account is None:
        raise ApiError(401, 'The username or password is incorrect.')
    return 200, session_for(db, account)


def authenticate(db, header):
    scheme, _, token = header.partition(' ')
    if scheme.lower() != 'bearer' or not re.fullmatch(r'[A-Za-z0-9_-]{43}', token):
        raise ApiError(401, 'Sign in to continue.')
    digest = token_hash(token)
    account = db.execute(
        """SELECT accounts.* FROM accounts JOIN sessions USING(username)
           WHERE token_hash = ? AND expires > ?""",
        (digest, int(time.time())),
    ).fetchone()
    if account is None:
        raise ApiError(401, 'Your session expired. Sign in again.')
    return account, digest


def require_role(account, *roles):
    if account['role'] not in roles:
        raise ApiError(403, 'Your account does not have access to this action.')


def profile(db, account, data):
    require_role(account, 'student')
    student_id = account['username']
    if data is None:
        name, course = account['name'], account['course']
    else:
        name = required_text(data, 'name')
        course = required_text(data, 'course')
        db.execute('UPDATE accounts SET name = ?, course = ? WHERE username = ?', (name, course, student_id))
    return {'student_id': student_id, 'name': name, 'course': course}


def subjects(db, account):
    username = account['username']
    if account['role'] == 'student':
        rows = db.execute(
            """SELECT subjects.id, title, enrollments.student IS NOT NULL AS enrolled, grade
               FROM subjects LEFT JOIN enrollments ON subject = id AND student = ?
               ORDER BY id""",
            (username,),
        )
        return {'subjects': [{**dict(row), 'enrolled': bool(row['enrolled'])} for row in rows]}
    if account['role'] == 'teacher':
        rows = db.execute('SELECT id, title FROM subjects WHERE teacher = ? ORDER BY id', (username,))
    else:
        rows = db.execute('SELECT id, title FROM subjects ORDER BY id')
    return {'subjects': [dict(row) for row in rows]}


def enroll(db, account, data):
    require_role(account, 'student')
    subject_id = identifier(data, 'subject_id').upper()
    if not db.execute('SELECT 1 FROM subjects WHERE id = ?', (subject_id,)).fetchone():
        raise ApiError(404, 'That subject does not exist.')
    result = db.execute(
        'INSERT INTO enrollments(student, subject) VALUES (?, ?) ON CONFLICT DO NOTHING',
        (account['username'], subject_id),
    )
    if result.rowcount == 0:
        raise ApiError(409, 'You are already enrolled in that subject.')
    return {}


def check_subject_access(db, account, subject_id):
    subject = db.execute('SELECT teacher FROM subjects WHERE id = ?', (subject_id,)).fetchone()
    if subject is None:
        raise ApiError(404, 'That subject does not exist.')
    if account['role'] == 'teacher' and subject['teacher'] != account['username']:
        raise ApiError(403, 'You can access your assigned subjects only.')


def roster(db, account, query):
    require_role(account, 'teacher', 'admin')
    ids = query.get('subject_id', [])
    subject_id = identifier({'subject_id': ids[0] if len(ids) == 1 else ''}, 'subject_id').upper()
    check_subject_access(db, account, subject_id)
    rows = db.execute(
        """SELECT username AS student_id, name, course, grade
           FROM enrollments JOIN accounts ON student = username
           WHERE subject = ? ORDER BY name, username""",
        (subject_id,),
    )
    return {'students': [dict(row) for row in rows]}


def save_grade(db, account, data):
    require_role(account, 'teacher')
    subject_id = identifier(data, 'subject_id').upper()
    student_id = identifier(data, 'student_id').lower()
    grade = data.get('grade')
    if type(grade) not in (int, float) or not 0 <= grade <= 100:
        raise ApiError(400, 'Enter a grade between 0 and 100.')
    check_subject_access(db, account, subject_id)
    result = db.execute(
        'UPDATE enrollments SET grade = ? WHERE subject = ? AND student = ?',
        (grade, subject_id, student_id),
    )
    if result.rowcount == 0:
        raise ApiError(404, 'That student is not enrolled in this subject.')
    return {}


def students(db, account):
    require_role(account, 'admin')
    rows = db.execute(
        """SELECT username AS student_id, name, course
           FROM accounts WHERE role = 'student' ORDER BY name, username"""
    )
    return {'students': [dict(row) for row in rows]}


def registration_months(db):
    now = datetime.now(timezone.utc)
    current_month = now.year * 12 + now.month - 1
    months = []
    for index in range(current_month - 5, current_month + 1):
        year, month = divmod(index, 12)
        months.append(f'{year:04d}-{month + 1:02d}')
    counts = dict(db.execute(
        """SELECT substr(registered_at, 1, 7), count(*) FROM accounts
           WHERE role = 'student' AND registered_at >= ?
           GROUP BY substr(registered_at, 1, 7)""",
        (months[0],),
    ))
    return [{'month': month, 'count': counts.get(month, 0)} for month in months]


def overview(db, account):
    require_role(account, 'admin')
    db.execute('BEGIN')
    totals = db.execute(
        """SELECT
              (SELECT count(*) FROM accounts WHERE role = 'student') AS student_count,
              (SELECT count(DISTINCT student) FROM enrollments) AS enrolled_student_count,
              (SELECT count(*) FROM accounts WHERE role = 'teacher') AS teacher_count,
              (SELECT count(*) FROM subjects) AS subject_count,
              (SELECT count(*) FROM accounts WHERE role = 'student'
               AND registered_at IS NULL) AS undated_student_count"""
    ).fetchone()
    recent = db.execute(
        """SELECT username AS student_id, name, course, registered_at FROM accounts
           WHERE role = 'student' AND registered_at IS NOT NULL
           ORDER BY registered_at DESC, username LIMIT 5"""
    )
    return {
        **dict(totals),
        'registration_months': registration_months(db),
        'recent_students': [dict(row) for row in recent],
    }


class Handler(BaseHTTPRequestHandler):
    timeout = 10

    def allowed_origin(self):
        origin = self.headers.get('Origin', '')
        if origin in self.server.origins or DEV_ORIGIN.fullmatch(origin):
            return origin
        return None

    def reply(self, status, data=None):
        self.send_response(status)
        origin = self.allowed_origin()
        self.send_header('Vary', 'Origin')
        if origin:
            self.send_header('Access-Control-Allow-Origin', origin)
        self.send_header('Cache-Control', 'no-store')
        if data is None:
            self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, OPTIONS')
            self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
            self.end_headers()
            return
        body = json.dumps(data, allow_nan=False).encode('utf-8')
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        if self.allowed_origin():
            self.reply(204)
        else:
            self.reply(403, {'error': 'That web origin is not allowed.'})

    def read_object(self):
        length = self.headers.get('Content-Length', '')
        if self.headers.get_content_type() != 'application/json':
            raise ApiError(415, 'Send an application/json body.')
        if not re.fullmatch(r'[0-9]{1,10}', length) or not 1 <= int(length) <= MAX_BODY_BYTES:
            raise ApiError(400, 'Send a JSON body of up to 8 KB.')
        try:
            data = json.loads(self.rfile.read(int(length)).decode('utf-8'))
            if not isinstance(data, dict):
                raise ValueError
        except (ValueError, RecursionError):
            raise ApiError(400, 'Send a valid JSON object.') from None
        return data

    def route(self, db):
        address = urlsplit(self.path)
        endpoint = (self.command, address.path)
        if endpoint == ('GET', '/health'):
            db.execute('SELECT 1 FROM accounts LIMIT 1')
            return 200, {'status': 'ok'}
        if endpoint == ('POST', '/register'):
            return register(db, self.read_object())
        if endpoint == ('POST', '/login'):
            return login(db, self.read_object())
        account, digest = authenticate(db, self.headers.get('Authorization', ''))
        match endpoint:
            case ('POST', '/logout'):
                db.execute('DELETE FROM sessions WHERE token_hash = ?', (digest,))
                return 200, {}
            case ('GET', '/profile'):
                return 200, profile(db, account, None)
            case ('PUT', '/profile'):
                return 200, profile(db, account, self.read_object())
            case ('GET', '/subjects'):
                return 200, subjects(db, account)
            case ('POST', '/enroll'):
                return 200, enroll(db, account, self.read_object())
            case ('GET', '/roster'):
                return 200, roster(db, account, parse_qs(address.query))
            case ('PUT', '/grade'):
                return 200, save_grade(db, account, self.read_object())
            case ('GET', '/students'):
                return 200, students(db, account)
            case ('GET', '/overview'):
                return 200, overview(db, account)
            case _:
                raise ApiError(404, 'That endpoint does not exist.')

    def do_GET(self):
        try:
            with closing(connect(self.server.db_path)) as db, db:
                status, data = self.route(db)
        except ApiError as error:
            status, data = error.status, {'error': str(error)}
        except ValueError:
            status, data = 400, {'error': 'The request is invalid.'}
        except sqlite3.OperationalError:
            logging.exception('Database operation failed')
            status, data = 503, {'error': 'The database is temporarily unavailable. Try again.'}
        self.reply(status, data)

    do_POST = do_PUT = do_GET


def seed_demo(db):
    for username, password, name, role in STAFF_DEMO:
        existing = db.execute('SELECT role FROM accounts WHERE username = ?', (username,)).fetchone()
        if existing is None:
            db.execute(
                'INSERT INTO accounts(username, password_hash, role, name) VALUES (?, ?, ?, ?)',
                (username, password_hash(password), role, name),
            )
        elif existing['role'] != role:
            raise ValueError(f'Demo account {username} conflicts with an existing account.')
    db.executemany(
        'INSERT INTO subjects VALUES (?, ?, ?) ON CONFLICT DO NOTHING',
        [
            ('IT101', 'Introduction to Computing', 'teacher'),
            ('IT202', 'Systems Integration', 'teacher'),
            ('MATH101', 'Discrete Mathematics', 'teacher2'),
        ],
    )


def initialize_database(db, demo):
    db.executescript(SCHEMA)
    db.execute('BEGIN IMMEDIATE')
    if not any(column['name'] == 'registered_at' for column in db.execute('PRAGMA table_info(accounts)')):
        db.execute('ALTER TABLE accounts ADD COLUMN registered_at TEXT')
    if demo:
        seed_demo(db)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--demo', action='store_true', help='Seed public classroom demo accounts.')
    parser.add_argument('--db', type=Path, help='SQLite file. Defaults to a file in this folder.')
    parser.add_argument('--host', default='127.0.0.1', help='Server bind address.')
    parser.add_argument('--port', type=int, default=8000)
    parser.add_argument('--origin', action='append', default=[], help='Allow an additional web origin.')
    args = parser.parse_args()
    filename = 'roll_call_demo.sqlite3' if args.demo else 'roll_call.sqlite3'
    db_path = args.db or Path(__file__).with_name(filename)
    with closing(connect(db_path)) as db, db:
        initialize_database(db, args.demo)
    with ThreadingHTTPServer((args.host, args.port), Handler) as server:
        server.db_path = db_path
        server.origins = set(args.origin)
        print(f'campus. API listening on http://{args.host}:{server.server_port}', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == '__main__':
    main()
