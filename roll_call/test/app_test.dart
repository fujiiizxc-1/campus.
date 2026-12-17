import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roll_call/main.dart';

void main() {
  testWidgets('web entry shows campus portal and opens student registration', (
    tester,
  ) async {
    await tester.pumpWidget(const RollCallApp(isWeb: true));

    expect(find.text('CAMPUS PORTAL'), findsOneWidget);
    expect(find.text('ADMINISTRATOR PORTAL'), findsNothing);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Sign up'), findsOneWidget);

    await openRegistration(tester);

    expect(find.text('Student sign up'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign up'), findsOneWidget);
  });

  testWidgets('admin can show and hide the password', (tester) async {
    await tester.pumpWidget(const RollCallApp(isWeb: true));
    final password = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await tester.ensureVisible(find.byTooltip('Show password'));
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
  });

  testWidgets('compact admin menu opens the searchable register', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/login') {
        return http.Response(
          '{"token":"admin-session","role":"admin","name":"Office Admin"}',
          200,
        );
      }
      return switch (request.url.path) {
        '/overview' => adminOverview(),
        '/students' => adminStudents(withSecondPage: true),
        _ => http.Response('{}', 404),
      };
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
    await signIn(tester);
    expect(find.text('Total students'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Students'));
    await tester.pumpAndSettle();
    expect(find.text('Ada Reyes'), findsOneWidget);
    expect(find.text('Student 6'), findsNothing);
    final next = find.widgetWithText(TextButton, 'Next');
    await tester.dragUntilVisible(
      next.hitTestable(),
      find.byType(ListView).last,
      const Offset(0, -240),
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Student 6'), findsOneWidget);
    expect(find.text('Ada Reyes'), findsNothing);
    final search = find.byType(TextField);
    await tester.ensureVisible(search);
    await tester.pumpAndSettle();
    await tester.enterText(search, 'Ada');
    await tester.pumpAndSettle();
    expect(find.text('Ada Reyes'), findsOneWidget);
    expect(find.text('Student 6'), findsNothing);
    await tester.enterText(search, 'Biology');
    await tester.pumpAndSettle();
    expect(find.text('No students match your search.'), findsOneWidget);
  });

  testWidgets('failed server sign-out still closes the local admin portal', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/login':
          return http.Response(
            '{"token":"admin-session","role":"admin","name":"Office Admin"}',
            200,
          );
        case '/overview':
          return adminOverview();
        case '/students':
          return adminStudents();
        default:
          throw http.ClientException('Connection dropped', request.url);
      }
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
    await signIn(tester);
    expect(find.text('Total students'), findsOneWidget);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('CAMPUS PORTAL'), findsOneWidget);
    expect(find.text('ADMINISTRATOR PORTAL'), findsNothing);
    expect(find.text('Ada Reyes'), findsNothing);
  });

  testWidgets(
    'wrong-platform login explains where to sign in even if cleanup fails',
    (tester) async {
      setMobileViewport(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/login') {
          return http.Response(
            '{"token":"admin-session","role":"admin","name":"Office Admin"}',
            200,
          );
        }
        throw http.ClientException('Connection dropped', request.url);
      });
      await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
      await signIn(tester);

      expect(requests.map((request) => request.url.path), [
        '/login',
        '/logout',
      ]);
      expect(
        requests.last.headers['Authorization'],
        'Bearer admin-session',
      );
      expect(
        find.text('Use the web portal for administrator accounts.'),
        findsOneWidget,
      );
      expect(find.text('Total students'), findsNothing);
      expect(find.text('Sign in'), findsWidgets);
    },
  );

  testWidgets('signed-in student can navigate to their profile and grades', (
    tester,
  ) async {
    setMobileViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return switch (request.url.path) {
        '/login' => http.Response(
          '{"token":"student-session","role":"student","name":"Ada Reyes"}',
          200,
        ),
        '/profile' => http.Response(
          '{"name":"Ada Reyes","student_id":"st-001","course":"IT"}',
          200,
        ),
        '/subjects' => http.Response(
          '{"subjects":[{"id":"IT101","title":"Computing","enrolled":true,"grade":86.5}]}',
          200,
        ),
        _ => http.Response('{}', 404),
      };
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
    await signIn(tester);

    expect(find.byTooltip('Subjects'), findsOneWidget);
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Ada Reyes'), findsWidgets);
    expect(requests.map((request) => request.url.path), contains('/profile'));

    await tester.tap(find.byTooltip('Grades'));
    await tester.pumpAndSettle();
    expect(find.text('Computing'), findsWidgets);
    expect(find.textContaining('86.5'), findsWidgets);
  });

  testWidgets('teacher cannot submit an out-of-range grade', (tester) async {
    setMobileViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return switch (request.url.path) {
        '/login' => http.Response(
          '{"token":"teacher-session","role":"teacher","name":"Robin Cruz"}',
          200,
        ),
        '/subjects' => http.Response(
          '{"subjects":[{"id":"IT101","title":"Computing"}]}',
          200,
        ),
        '/roster' => adminStudents(),
        _ => http.Response('{}', 404),
      };
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
    await signIn(tester);
    await tester.tap(find.byTooltip('Gradebook'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Computing'));
    await tester.pumpAndSettle();
    expect(requests.last.url.queryParameters['subject_id'], 'IT101');
    await tester.tap(find.text('Ada Reyes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '101');
    await tester.tap(find.widgetWithText(FilledButton, 'Save grade'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a grade from 0 to 100.'), findsOneWidget);
    expect(requests.where((request) => request.method == 'PUT'), isEmpty);
  });

  testWidgets('blank student registration never reaches the API', (
    tester,
  ) async {
    setMobileViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{}', 500);
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
    await openRegistration(tester);

    await pressRegistration(tester);

    expect(find.text('Full name is required.'), findsOneWidget);
    expect(requests, isEmpty);
    expect(find.text('Registration complete.'), findsNothing);
  });

  testWidgets('mismatched passwords prevent a registration request', (
    tester,
  ) async {
    setMobileViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{}', 500);
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
    await openRegistration(tester);
    await enterRegistration(tester, confirmation: 'DifferentPassword123!');

    await pressRegistration(tester);

    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('duplicate student ID displays the error and keeps the form', (
    tester,
  ) async {
    setMobileViewport(tester);
    final requests = <http.Request>[];
    const error = 'That student ID already exists.';
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({'error': error}),
        409,
        headers: {'content-type': 'application/json'},
      );
    });
    await tester.pumpWidget(RollCallApp(client: client, isWeb: false));
    await openRegistration(tester);

    await enterRegistration(tester);
    await pressRegistration(tester);

    expect(requests.single.method, 'POST');
    expect(requests.single.url.path, '/register');
    final submitted = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(submitted['student_id'], 'ST-001');
    expect(
      submitted.keys,
      unorderedEquals(['name', 'student_id', 'course', 'password']),
    );
    expect(find.text(error), findsOneWidget);
    expect(find.text('Ada Reyes'), findsOneWidget);
    expect(find.text('Registration complete.'), findsNothing);
  });

  testWidgets(
    'web student registration routes to student portal instead of admin portal',
    (tester) async {
      setDesktopViewport(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return switch (request.url.path) {
          '/register' => http.Response(
            '{"token":"student-session","role":"student","name":"Ada Reyes"}',
            200,
          ),
          '/subjects' => http.Response(
            '{"subjects":[{"id":"IT101","title":"Computing","enrolled":false}]}',
            200,
          ),
          _ => http.Response('{}', 404),
        };
      });
      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await openRegistration(tester);
      await enterRegistration(tester);
      await pressRegistration(tester);

      expect(
        requests.map((request) => '${request.method} ${request.url.path}'),
        ['POST /register', 'GET /subjects'],
      );
      expect(
        requests.last.headers['Authorization'],
        'Bearer student-session',
      );
      expect(find.text('STUDENT PORTAL'), findsOneWidget);
      expect(find.text('Hi, Ada.'), findsOneWidget);
      expect(find.text('Registration complete.'), findsOneWidget);
      expect(find.text('ADMINISTRATOR PORTAL'), findsNothing);
      expect(find.text('Total students'), findsNothing);
    },
  );

  testWidgets(
    'web student registration keeps form on duplicate and server errors',
    (tester) async {
      setDesktopViewport(tester);
      var attempts = 0;
      final client = MockClient((request) async {
        if (request.url.path != '/register') return http.Response('{}', 404);
        attempts++;
        if (attempts == 1) {
          return http.Response(
            jsonEncode({'error': 'That student ID already exists.'}),
            409,
          );
        }
        return http.Response(
          jsonEncode({'error': 'Registration service unavailable.'}),
          500,
        );
      });
      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await openRegistration(tester);
      await enterRegistration(tester);

      await pressRegistration(tester);
      expect(find.text('That student ID already exists.'), findsOneWidget);
      expect(find.text('Ada Reyes'), findsOneWidget);
      expect(find.text('STUDENT PORTAL'), findsNothing);
      expect(find.text('Registration complete.'), findsNothing);

      await pressRegistration(tester);
      expect(find.text('Registration service unavailable.'), findsOneWidget);
      expect(find.text('That student ID already exists.'), findsNothing);
      expect(find.text('Student sign up'), findsOneWidget);
      expect(find.text('STUDENT PORTAL'), findsNothing);
    },
  );

  testWidgets(
    'web student desktop portal checks grades, updates profile, recovers from errors, and signs out',
    (tester) async {
      setDesktopViewport(tester);
      final requests = <http.Request>[];
      var studentName = 'Ada Reyes';
      var studentCourse = 'IT';
      var failNextProfileSave = true;
      final client = MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/login':
            return http.Response(
              '{"token":"student-session","role":"student","name":"Ada Reyes"}',
              200,
            );
          case '/subjects':
            return http.Response(
              jsonEncode({
                'subjects': [
                  {
                    'id': 'IT101',
                    'title': 'Computing',
                    'enrolled': true,
                    'grade': 86.5,
                  },
                  {
                    'id': 'CS102',
                    'title': 'Data Structures',
                    'enrolled': false,
                    'grade': null,
                  },
                  {
                    'id': 'MATH201',
                    'title': 'Linear Algebra',
                    'enrolled': true,
                    'grade': null,
                  },
                ],
              }),
              200,
            );
          case '/enroll':
            return http.Response(
              jsonEncode({'error': 'Subject is full.'}),
              409,
            );
          case '/profile':
            if (request.method == 'PUT') {
              if (failNextProfileSave) {
                failNextProfileSave = false;
                return http.Response(
                  jsonEncode({'error': 'Course name is invalid.'}),
                  400,
                );
              }
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              studentName = body['name'] as String;
              studentCourse = body['course'] as String;
            }
            return http.Response(
              jsonEncode({
                'name': studentName,
                'student_id': 'st-001',
                'course': studentCourse,
              }),
              200,
            );
          case '/logout':
            return http.Response('{}', 200);
          default:
            return http.Response('{}', 404);
        }
      });

      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await signIn(tester);

      expect(find.text('STUDENT PORTAL'), findsOneWidget);
      expect(find.text('Hi, Ada.'), findsOneWidget);
      expect(find.text('86.5'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Subjects'));
      await tester.pumpAndSettle();
      expect(find.text('Enrolled'), findsNWidgets(2));
      expect(find.widgetWithText(OutlinedButton, 'Enroll'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Enroll'));
      await tester.pumpAndSettle();
      expect(find.text('Subject is full.'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Enroll'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Grades'));
      await tester.pumpAndSettle();
      expect(find.text('Published results'), findsOneWidget);
      expect(find.text('Computing'), findsOneWidget);
      expect(find.textContaining('86.5'), findsOneWidget);
      expect(find.text('Linear Algebra'), findsOneWidget);
      expect(find.text('Ungraded'), findsOneWidget);
      expect(find.text('Data Structures'), findsNothing);

      await tester.tap(find.widgetWithText(ListTile, 'Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Student ID: st-001'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Computer Science',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
      await tester.pumpAndSettle();
      expect(find.text('Course name is invalid.'), findsOneWidget);
      expect(find.text('Profile saved.'), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile saved.'), findsOneWidget);
      final profilePut = requests.lastWhere(
        (request) => request.method == 'PUT' && request.url.path == '/profile',
      );
      expect(
        jsonDecode(profilePut.body),
        {'name': 'Ada Reyes', 'course': 'Computer Science'},
      );

      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(requests.last.url.path, '/logout');
      expect(
        requests.last.headers['Authorization'],
        'Bearer student-session',
      );
      expect(find.text('CAMPUS PORTAL'), findsOneWidget);
      expect(find.text('STUDENT PORTAL'), findsNothing);
    },
  );

  testWidgets(
    'web student enrollment refreshes subject list after successful enrollment',
    (tester) async {
      setDesktopViewport(tester);
      var enrolledCs102 = false;
      final client = MockClient((request) async {
        switch (request.url.path) {
          case '/login':
            return http.Response(
              '{"token":"student-session","role":"student","name":"Ada Reyes"}',
              200,
            );
          case '/subjects':
            return http.Response(
              jsonEncode({
                'subjects': [
                  {
                    'id': 'IT101',
                    'title': 'Computing',
                    'enrolled': true,
                    'grade': 86.5,
                  },
                  {
                    'id': 'CS102',
                    'title': 'Data Structures',
                    'enrolled': enrolledCs102,
                    'grade': null,
                  },
                ],
              }),
              200,
            );
          case '/enroll':
            enrolledCs102 = true;
            return http.Response('{"ok":true}', 200);
          default:
            return http.Response('{}', 404);
        }
      });

      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await signIn(tester);

      await tester.tap(find.widgetWithText(ListTile, 'Subjects'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, 'Enroll'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Enroll'));
      await tester.pumpAndSettle();

      expect(find.text('Enrolled in Data Structures.'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Enroll'), findsNothing);
      expect(find.text('Enrolled'), findsNWidgets(2));
    },
  );

  testWidgets(
    'web teacher desktop portal opens roster, validates and rejects failed grades in dialog, and signs out',
    (tester) async {
      setDesktopViewport(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/login':
            return http.Response(
              '{"token":"teacher-session","role":"teacher","name":"Robin Cruz"}',
              200,
            );
          case '/subjects':
            return http.Response(
              '{"subjects":[{"id":"IT101","title":"Computing"}]}',
              200,
            );
          case '/roster':
            return http.Response(
              jsonEncode({
                'students': [
                  {
                    'name': 'Ada Reyes',
                    'student_id': 'st-001',
                    'course': 'IT',
                    'grade': null,
                  },
                ],
              }),
              200,
            );
          case '/grade':
            return http.Response(
              jsonEncode({'error': 'Grade update rejected.'}),
              400,
            );
          case '/logout':
            return http.Response('{}', 200);
          default:
            return http.Response('{}', 404);
        }
      });

      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await signIn(tester);

      expect(find.text('TEACHER PORTAL'), findsOneWidget);
      expect(find.text('Hi, Robin.'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Gradebook'));
      await tester.pumpAndSettle();
      expect(
        find.text('Select a class to view and edit grades.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Computing'));
      await tester.pumpAndSettle();
      expect(requests.last.url.path, '/roster');
      expect(requests.last.url.queryParameters['subject_id'], 'IT101');
      expect(find.text('IT101 · Computing'), findsOneWidget);
      expect(find.text('Ada Reyes'), findsOneWidget);
      expect(find.text('Ungraded'), findsOneWidget);

      await tester.tap(find.text('Ada Reyes'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Edit grade'), findsNothing);

      final dialogField = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextFormField),
      );
      final dialogSave = find.descendant(
        of: find.byType(Dialog),
        matching: find.widgetWithText(FilledButton, 'Save grade'),
      );

      await tester.enterText(dialogField, '101');
      await tester.tap(dialogSave);
      await tester.pumpAndSettle();
      expect(find.text('Enter a grade from 0 to 100.'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(requests.where((request) => request.method == 'PUT'), isEmpty);

      await tester.enterText(dialogField, '91.5');
      await tester.tap(dialogSave);
      await tester.pumpAndSettle();
      expect(find.text('Grade update rejected.'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);

      await tester.tap(find.byTooltip('All gradebooks'));
      await tester.pumpAndSettle();
      expect(
        find.text('Select a class to view and edit grades.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(requests.last.url.path, '/logout');
      expect(
        requests.last.headers['Authorization'],
        'Bearer teacher-session',
      );
      expect(find.text('CAMPUS PORTAL'), findsOneWidget);
      expect(find.text('TEACHER PORTAL'), findsNothing);
    },
  );

  testWidgets(
    'web teacher saving a valid grade via desktop dialog refreshes the roster',
    (tester) async {
      setDesktopViewport(tester);
      final requests = <http.Request>[];
      double? savedGrade;
      final client = MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/login':
            return http.Response(
              '{"token":"teacher-session","role":"teacher","name":"Robin Cruz"}',
              200,
            );
          case '/subjects':
            return http.Response(
              '{"subjects":[{"id":"IT101","title":"Computing"}]}',
              200,
            );
          case '/roster':
            return http.Response(
              jsonEncode({
                'students': [
                  {
                    'name': 'Ada Reyes',
                    'student_id': 'st-001',
                    'course': 'IT',
                    'grade': savedGrade,
                  },
                ],
              }),
              200,
            );
          case '/grade':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            savedGrade = (body['grade'] as num).toDouble();
            return http.Response('{"ok":true}', 200);
          default:
            return http.Response('{}', 404);
        }
      });

      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await signIn(tester);

      await tester.tap(find.widgetWithText(ListTile, 'Gradebook'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Computing'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ada Reyes'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextFormField),
        ),
        '91.5',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(FilledButton, 'Save grade'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Grade saved.'), findsOneWidget);
      expect(find.textContaining('91.5'), findsOneWidget);
      final gradePut = requests.lastWhere(
        (request) => request.method == 'PUT' && request.url.path == '/grade',
      );
      expect(
        gradePut.headers['Authorization'],
        'Bearer teacher-session',
      );
      expect(
        jsonDecode(gradePut.body),
        {'subject_id': 'IT101', 'student_id': 'st-001', 'grade': 91.5},
      );
    },
  );

  testWidgets(
    'unexpected role on web triggers logout and rejects campus portal login',
    (tester) async {
      setDesktopViewport(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/login') {
          return http.Response(
            '{"token":"guest-session","role":"auditor","name":"Guest User"}',
            200,
          );
        }
        if (request.url.path == '/logout') {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(RollCallApp(client: client, isWeb: true));
      await signIn(tester);

      expect(
        requests.map((request) => '${request.method} ${request.url.path}'),
        ['POST /login', 'POST /logout'],
      );
      expect(
        requests.last.headers['Authorization'],
        'Bearer guest-session',
      );
      expect(
        find.text('This account cannot sign in to the campus portal.'),
        findsOneWidget,
      );
      expect(find.text('CAMPUS PORTAL'), findsOneWidget);
      expect(find.text('STUDENT PORTAL'), findsNothing);
      expect(find.text('TEACHER PORTAL'), findsNothing);
      expect(find.text('ADMINISTRATOR PORTAL'), findsNothing);
    },
  );
}

Future<void> signIn(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'school-user');
  await tester.enterText(fields.at(1), 'Classroom123!');
  final button = find.widgetWithText(FilledButton, 'Sign in');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void setMobileViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 640);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void setDesktopViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1366, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> openRegistration(WidgetTester tester) async {
  final link = find.text('Sign up').last;
  await tester.ensureVisible(link);
  await tester.tap(link);
  await tester.pumpAndSettle();
}

Future<void> enterRegistration(
  WidgetTester tester, {
  String confirmation = 'Classroom123!',
}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Ada Reyes');
  await tester.enterText(fields.at(1), 'ST-001');
  await tester.enterText(fields.at(2), 'Information Technology');
  await tester.enterText(fields.at(3), 'Classroom123!');
  await tester.enterText(fields.at(4), confirmation);
}

Future<void> pressRegistration(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Sign up');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

http.Response adminOverview() => http.Response(
  jsonEncode({
    'student_count': 1,
    'enrolled_student_count': 0,
    'teacher_count': 2,
    'subject_count': 3,
    'registration_months': [
      {'month': '2026-12', 'count': 1},
    ],
    'recent_students': [
      {
        'name': 'Ada Reyes',
        'student_id': 'st-001',
        'course': 'IT',
        'registered_at': '2026-12-05T02:00:00Z',
      },
    ],
    'undated_student_count': 0,
  }),
  200,
);

http.Response adminStudents({bool withSecondPage = false}) => http.Response(
  jsonEncode({
    'students': [
      {'name': 'Ada Reyes', 'student_id': 'st-001', 'course': 'IT'},
      if (withSecondPage)
        for (var i = 1; i <= 6; i++)
          {'name': 'Student $i', 'student_id': 'it-00$i', 'course': 'IT'},
    ],
  }),
  200,
);
