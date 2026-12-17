# campus.

campus. is a Flutter student information system for a system integration lab. The mobile app serves students and teachers on Android and iOS. The Flutter web portal serves administrators. Both use one Python JSON API and SQLite database.

| Role | Platform | Tasks |
| --- | --- | --- |
| Student | Android and iOS | Create an account, edit profile, enroll in subjects, and view grades |
| Teacher | Android and iOS | View assigned classes, check rosters, and enter grades |
| Administrator | Web | Browse and search registered students |

## Run locally

Install Flutter and Python 3.10 or newer. Open two terminals in this folder.

Start the API in the first terminal.

```powershell
python backend/server.py --demo
```

Start the administrator portal in the second terminal.

```powershell
flutter pub get
flutter run -d chrome
```

For the mobile app, boot an Android emulator or an iOS simulator, then run:

```powershell
flutter devices
flutter run -d <device-id>
```

The Android emulator uses http://10.0.2.2:8000. The iOS simulator and the browser use http://127.0.0.1:8000. iOS builds require macOS and Xcode. To provide another API endpoint, append `--dart-define=ROLL_CALL_API_URL=https://your-api.example` to the Flutter run or build command. For physical devices, use a reachable HTTPS endpoint. Android debug builds also support local HTTP on a private test network if the API binds to a reachable interface.

## Demonstrate the registration workflow

1. On mobile, create a student account with a synthetic name, unique student ID, course, and password. The API validates the submission and saves it in SQLite.
2. Sign in on the web as `admin` using `Admin123!` and open the student register. The new student appears in the shared records. Refresh if the register was already open.
3. On mobile, enroll the student in Introduction to Computing (IT101), then sign out.
4. Sign in on mobile as `teacher` using `Teacher123!`, open the IT101 roster, and save a grade. Sign back in as the student to see the grade.

See the [backend setup](backend/README.md) for API options and role permissions.

The demo seeds public staff account credentials and stores its records in `backend/roll_call_demo.sqlite3`. Use synthetic records in this local lab. The app keeps the sign-in session in memory, so reloading or restarting requires another sign-in.

## Verify

```powershell
flutter analyze
flutter test
python -m unittest discover -s backend -p 'test_*.py' -v
```

The lab diagram and answers are under [output/pdf](output/pdf). Replace the `Surname` placeholder in the report filename before submission.

The repository includes custom Codex agents in `.codex/agents` for backend development, frontend design, and failure-first QA.
