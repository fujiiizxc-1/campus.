# campus. API

From the Flutter project folder, start the classroom API with Python 3.10 or newer.

```powershell
python backend/server.py --demo
```

The API listens on `127.0.0.1:8000` and stores data in `backend/roll_call_demo.sqlite3` by default. Use `--db PATH` for a separate SQLite file and `--port PORT` to choose another port. The health check is `GET /health`. Flutter web development origins on loopback are enabled. Use `--origin http://HOST:PORT` to allow another browser origin.

| Role | Username | Demo password |
| --- | --- | --- |
| Student | Register a new student ID | Choose a password of at least 8 characters |
| Teacher | teacher | Teacher123! |
| Teacher | teacher2 | Teacher234! |
| Administrator | admin | Admin123! |

The first teacher owns IT101 and IT202. The second teacher owns MATH101. A student may enroll in these subjects, edit their own profile, and see their grades. A teacher may grade only enrolled students in assigned subjects. The admin may view all student records and subject rosters.

SQLite commits writes before the API returns success. Passwords use salted PBKDF2 hashes and session tokens expire after eight hours. Logout revokes the current token.

`GET /overview` returns the administrator's student, enrolled student, teacher, and subject counts, six calendar months of registration totals in UTC, and up to five latest dated registrations. Enrollment counts each student once across their subjects. Existing databases are upgraded on startup. Any earlier student records without registration dates remain in the totals and are counted separately as undated.

The server is a local lab demo and uses HTTP. For a mobile demo over a trusted LAN, add `--host 0.0.0.0` and use the host computer's LAN IP in the Flutter API URL. Use synthetic records. The demo credentials are public, so keep demo databases and a LAN-bound API out of public deployments.
