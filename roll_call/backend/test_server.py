"""Black-box checks for the lab server using temporary classroom records."""

from contextlib import closing
from datetime import datetime, timezone
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from server import Handler, connect, initialize_database


class RollCallIntegrationTests(unittest.TestCase):
    def setUp(self):
        workspace = TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.database = Path(workspace.name) / "classroom.db"
        self.start_server()

    def start_server(self):
        with closing(connect(self.database)) as db, db:
            initialize_database(db, demo=True)
        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        server.db_path = self.database
        server.origins = set()
        self.base_url = f"http://127.0.0.1:{server.server_port}"
        self.server = server
        self.server_thread = Thread(target=server.serve_forever, daemon=True)
        self.server_thread.start()
        self.addCleanup(self.stop_server)

    def stop_server(self):
        if self.server_thread.is_alive():
            self.server.shutdown()
            self.server_thread.join(timeout=3)
            self.server.server_close()

    def send_raw(self, method, path, data=None, token=None, headers=None):
        req_headers = dict(headers or {})
        if data is not None and "Content-Type" not in req_headers:
            req_headers["Content-Type"] = "application/json"
        if token:
            req_headers["Authorization"] = f"Bearer {token}"
        request = Request(
            self.base_url + path,
            method=method,
            headers=req_headers,
            data=json.dumps(data).encode() if data is not None else None,
        )
        try:
            with urlopen(request, timeout=10) as response:
                return response.status, response.headers, response.read()
        except HTTPError as response:
            with response:
                return response.code, response.headers, response.read()

    def request(self, method, path, data=None, token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        status, _, body = self.send_raw(method, path, data=data, headers=headers)
        return status, json.loads(body)

    def register(self, **changes):
        record = {
            "name": "Ada Reyes",
            "student_id": "ST-001",
            "course": "Information Technology",
            "password": "Classroom123!",
        }
        return self.request("POST", "/register", {**record, **changes})

    def login(self, username, password):
        status, details = self.request(
            "POST", "/login", {"username": username, "password": password}
        )
        self.assertEqual(200, status, details)
        return details["token"]

    def test_invalid_registration_then_duplicate_does_not_replace_saved_profile(self):
        status, _ = self.register(name="   ")
        self.assertEqual(400, status)
        status, session = self.register()
        self.assertEqual(201, status, session)
        self.assertEqual("student", session["role"])
        status, _ = self.register(name="Different Person")
        self.assertEqual(409, status)
        status, profile = self.request("GET", "/profile", token=session["token"])
        self.assertEqual(200, status, profile)
        self.assertEqual("Ada Reyes", profile["name"])

    def test_wrong_password_and_logout_deny_profile_access(self):
        status, _ = self.request("GET", "/profile")
        self.assertEqual(401, status)
        status, session = self.register()
        self.assertEqual(201, status, session)
        status, _ = self.request(
            "POST", "/login", {"username": "ST-001", "password": "WrongPassword123!"}
        )
        self.assertEqual(401, status)
        status, details = self.request("POST", "/logout", token=session["token"])
        self.assertEqual(200, status, details)
        status, _ = self.request("GET", "/profile", token=session["token"])
        self.assertEqual(401, status)

    def test_student_cannot_open_admin_records_or_manage_grades(self):
        status, session = self.register()
        self.assertEqual(201, status, session)
        student = session["token"]
        status, _ = self.request("GET", "/students", token=student)
        self.assertEqual(403, status)
        status, _ = self.request(
            "PUT", "/grade", {"subject_id": "unknown", "student_id": "ST-001", "grade": 90},
            token=student,
        )
        self.assertEqual(403, status)

    def test_rejected_profile_change_keeps_previously_saved_values(self):
        status, session = self.register()
        self.assertEqual(201, status, session)
        student = session["token"]
        status, original = self.request("GET", "/profile", token=student)
        self.assertEqual(200, status, original)
        status, _ = self.request(
            "PUT", "/profile", {"name": "Ada Changed", "course": "   "}, token=student
        )
        self.assertEqual(400, status)
        status, current = self.request("GET", "/profile", token=student)
        self.assertEqual(200, status, current)
        self.assertEqual(original, current)

    def test_grade_validation_and_cross_role_persistence_after_restart(self):
        status, session = self.register()
        self.assertEqual(201, status, session)
        student = session["token"]
        teacher = self.login("teacher", "Teacher123!")
        status, result = self.request("GET", "/subjects", token=teacher)
        self.assertEqual(200, status, result)
        subject_id = result["subjects"][0]["id"]
        status, result = self.request(
            "POST", "/enroll", {"subject_id": subject_id}, token=student
        )
        self.assertEqual(200, status, result)
        grade = {"subject_id": subject_id, "student_id": "ST-001", "grade": 86.5}
        status, result = self.request("PUT", "/grade", grade, token=teacher)
        self.assertEqual(200, status, result)
        second_teacher = self.login("teacher2", "Teacher234!")
        status, _ = self.request("PUT", "/grade", grade, token=second_teacher)
        self.assertEqual(403, status)
        status, _ = self.request("PUT", "/grade", {**grade, "grade": -1}, token=teacher)
        self.assertEqual(400, status)
        self.stop_server()
        self.start_server()
        student = self.login("ST-001", "Classroom123!")
        status, result = self.request("GET", "/subjects", token=student)
        self.assertEqual(200, status, result)
        subject = next(row for row in result["subjects"] if row["id"] == subject_id)
        self.assertTrue(subject["enrolled"])
        self.assertEqual(86.5, subject["grade"])
        admin = self.login("admin", "Admin123!")
        status, result = self.request("GET", "/students", token=admin)
        self.assertEqual(200, status, result)
        self.assertIn("st-001", [row["student_id"].casefold() for row in result["students"]])


    def test_overview_counts_enrolled_students_once_and_restricts_viewers(self):
        status, _ = self.request("GET", "/overview")
        self.assertEqual(401, status)
        status, student = self.register()
        self.assertEqual(201, status, student)
        status, _ = self.request("GET", "/overview", token=student["token"])
        self.assertEqual(403, status)
        teacher = self.login("teacher", "Teacher123!")
        status, _ = self.request("GET", "/overview", token=teacher)
        self.assertEqual(403, status)
        for subject in ("IT101", "IT202"):
            status, details = self.request(
                "POST", "/enroll", {"subject_id": subject}, token=student["token"]
            )
            self.assertEqual(200, status, details)

        admin = self.login("admin", "Admin123!")
        status, overview = self.request("GET", "/overview", token=admin)
        self.assertEqual(200, status, overview)
        self.assertEqual(1, overview["student_count"])
        self.assertEqual(1, overview["enrolled_student_count"])
        self.assertEqual(2, overview["teacher_count"])
        self.assertEqual(3, overview["subject_count"])
        self.assertEqual(0, overview["undated_student_count"])
        self.assertEqual(6, len(overview["registration_months"]))
        self.assertEqual(1, sum(item["count"] for item in overview["registration_months"]))
        recent = overview["recent_students"]
        self.assertEqual(["st-001"], [item["student_id"] for item in recent])
        registered = datetime.fromisoformat(recent[0]["registered_at"])
        self.assertEqual(timezone.utc, registered.tzinfo)
        self.assertEqual(
            1,
            next(item["count"] for item in overview["registration_months"]
                 if item["month"] == registered.strftime("%Y-%m")),
        )

        self.stop_server()
        self.start_server()
        status, persisted = self.request("GET", "/overview", token=admin)
        self.assertEqual(200, status, persisted)
        self.assertEqual(recent, persisted["recent_students"])

    def test_legacy_registrations_remain_undated_after_schema_migration(self):
        status, student = self.register()
        self.assertEqual(201, status, student)
        self.stop_server()
        with closing(connect(self.database)) as db, db:
            db.execute("ALTER TABLE accounts DROP COLUMN registered_at")
        self.start_server()
        status, student = self.register(student_id="ST-002", name="Lina Cruz")
        self.assertEqual(201, status, student)

        admin = self.login("admin", "Admin123!")
        status, overview = self.request("GET", "/overview", token=admin)
        self.assertEqual(200, status, overview)
        self.assertEqual(2, overview["student_count"])
        self.assertEqual(1, overview["undated_student_count"])
        self.assertEqual(
            ["st-002"], [item["student_id"] for item in overview["recent_students"]]
        )
        status, directory = self.request("GET", "/students", token=admin)
        self.assertEqual(200, status, directory)
        self.assertEqual({"st-001", "st-002"}, {item["student_id"] for item in directory["students"]})

    def test_browser_cors_preflight_and_student_teacher_endpoints(self):
        for origin in ("http://localhost:5173", "http://127.0.0.1:5173"):
            for method, path, req_headers in (
                ("POST", "/register", "content-type"),
                ("POST", "/login", "content-type"),
                ("POST", "/logout", "authorization"),
                ("GET", "/subjects", "authorization"),
                ("POST", "/enroll", "authorization, content-type"),
                ("GET", "/profile", "authorization"),
                ("PUT", "/profile", "authorization, content-type"),
                ("GET", "/roster?subject_id=IT101", "authorization"),
                ("PUT", "/grade", "authorization, content-type"),
            ):
                status, headers, body = self.send_raw(
                    "OPTIONS",
                    path,
                    headers={
                        "Origin": origin,
                        "Access-Control-Request-Method": method,
                        "Access-Control-Request-Headers": req_headers,
                    },
                )
                self.assertEqual(204, status, (origin, method, path))
                self.assertEqual(b"", body)
                self.assertEqual(origin, headers.get("Access-Control-Allow-Origin"))
                self.assertEqual("Origin", headers.get("Vary"))
                allowed_methods = {m.strip() for m in headers.get("Access-Control-Allow-Methods", "").split(",")}
                self.assertIn(method, allowed_methods)
                allowed_headers = {h.strip().lower() for h in headers.get("Access-Control-Allow-Headers", "").split(",")}
                self.assertTrue({"content-type", "authorization"}.issubset(allowed_headers))

        status, headers, _ = self.send_raw(
            "OPTIONS",
            "/login",
            headers={
                "Origin": "https://evil.example",
                "Access-Control-Request-Method": "POST",
                "Access-Control-Request-Headers": "content-type",
            },
        )
        self.assertEqual(403, status)
        self.assertIsNone(headers.get("Access-Control-Allow-Origin"))

        origin = "http://localhost:5173"

        def browser_call(method, path, data=None, token=None, expected=200):
            req_headers = {"Origin": origin}
            if data is not None:
                req_headers["Content-Type"] = "application/json; charset=utf-8"
            status, headers, body = self.send_raw(
                method, path, data=data, token=token, headers=req_headers
            )
            self.assertEqual(expected, status, (method, path, body))
            self.assertEqual(origin, headers.get("Access-Control-Allow-Origin"))
            self.assertEqual("Origin", headers.get("Vary"))
            return json.loads(body)

        student = browser_call(
            "POST",
            "/register",
            {
                "name": "Ada Reyes",
                "student_id": "ST-010",
                "course": "Computer Science",
                "password": "Classroom123!",
            },
            expected=201,
        )
        student_token = student["token"]
        profile = browser_call("GET", "/profile", token=student_token)
        self.assertEqual("Ada Reyes", profile["name"])
        updated = browser_call(
            "PUT",
            "/profile",
            {"name": "Ada R.", "course": "Information Technology"},
            token=student_token,
        )
        self.assertEqual("Ada R.", updated["name"])
        subjects = browser_call("GET", "/subjects", token=student_token)
        self.assertTrue(any(row["id"] == "IT101" for row in subjects["subjects"]))
        browser_call("POST", "/enroll", {"subject_id": "IT101"}, token=student_token)
        browser_call("POST", "/logout", token=student_token)
        browser_call("GET", "/profile", token=student_token, expected=401)

        teacher = browser_call(
            "POST",
            "/login",
            {"username": "teacher", "password": "Teacher123!"},
        )
        teacher_token = teacher["token"]
        teacher_subjects = browser_call("GET", "/subjects", token=teacher_token)
        self.assertIn("IT101", [row["id"] for row in teacher_subjects["subjects"]])
        roster = browser_call("GET", "/roster?subject_id=IT101", token=teacher_token)
        self.assertEqual(["st-010"], [row["student_id"] for row in roster["students"]])
        browser_call(
            "PUT",
            "/grade",
            {"subject_id": "IT101", "student_id": "ST-010", "grade": 92},
            token=teacher_token,
        )
        updated_roster = browser_call("GET", "/roster?subject_id=IT101", token=teacher_token)
        self.assertEqual(92, updated_roster["students"][0]["grade"])
        browser_call("POST", "/logout", token=teacher_token)


if __name__ == "__main__":
    unittest.main()
