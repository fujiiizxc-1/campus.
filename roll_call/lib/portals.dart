part of 'main.dart';

const _mobileBackground = Color(0xfff4fafc);

class _Portal extends StatefulWidget {
  const _Portal({
    required this.api,
    required this.session,
    required this.signOut,
  });

  final RollCallApi api;
  final RecordData session;
  final VoidCallback? signOut;

  @override
  State<_Portal> createState() => _PortalState();
}

class _PortalState extends State<_Portal> {
  int _tab = 0;
  RecordData? _class;
  late String _name = widget.session['name'] as String? ?? '';
  late Future<RecordData> _subjects = widget.api.request('GET', '/subjects');
  Future<RecordData>? _profile;
  Future<List<RecordData>>? _teacherEnrollments;

  bool get _student => widget.session['role'] == 'student';

  String get _title => switch (_tab) {
    1 => _student ? 'My subjects' : 'My classes',
    2 => _student ? 'My grades' : 'Gradebook',
    3 => 'My profile',
    _ =>
      _name.trim().isEmpty
          ? 'Welcome.'
          : 'Hi, ${_name.trim().split(RegExp(r'\s+')).first}.',
  };

  void _select(int index, {RecordData? subject}) {
    if (index == _tab && subject == _class) return;
    setState(() {
      _tab = index;
      _class = subject;
      if (_student && index == 3) {
        _profile ??= widget.api.request('GET', '/profile');
      }
    });
  }

  void _refresh() {
    setState(() {
      if (_student && _tab == 3) {
        _profile = widget.api.request('GET', '/profile');
      } else {
        _subjects = widget.api.request('GET', '/subjects');
        _teacherEnrollments = null;
      }
    });
  }

  Future<void> _enroll(RecordData subject) async {
    await widget.api.request('POST', '/enroll', {'subject_id': subject['id']});
    if (!mounted) return;
    _notice(context, 'Enrolled in ${subject['title']}.');
    setState(() {
      _subjects = widget.api.request('GET', '/subjects');
    });
  }

  Future<void> _saveProfile(RecordData fields) async {
    final updated = await widget.api.request('PUT', '/profile', fields);
    if (!mounted) return;
    setState(() {
      _name = updated['name'].toString();
      _profile = Future.value(updated);
    });
    _notice(context, 'Profile saved.');
  }

  Widget _sidebar() {
    final items = [
      ('Home', '51642', 'd41bb'),
      _student ? ('Subjects', 'eb563', '5db11') : ('Classes', '66193', 'b115c'),
      (_student ? 'Grades' : 'Gradebook', 'b5946', '8210f'),
      ('Profile', '1f33c', 'c48d7'),
    ];
    final roleLabel = _student ? 'Student' : 'Teacher';
    return _CampusSidebar(
      subtitle: _student ? 'STUDENT PORTAL' : 'TEACHER PORTAL',
      items: [
        for (final (i, item) in items.indexed)
          _CampusNavItem(
            label: item.$1,
            activeIcon: item.$3,
            inactiveIcon: item.$2,
            selected: _tab == i,
            onTap: () => _select(i),
          ),
      ],
      userName: _name.trim().isEmpty ? roleLabel : _name,
      userRole: roleLabel,
      signOut: widget.signOut,
    );
  }

  Widget _desktopHeader() => _AdminSurface(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          if (_class != null) ...[
            IconButton(
              tooltip: 'All gradebooks',
              onPressed: () => _select(2),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _campusHeading(context, _title, size: 34),
                if (_tab == 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    _student ? 'Student portal' : 'Teacher portal',
                    style: const TextStyle(color: _campusMuted),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh records',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      if (bounds.maxWidth >= 900) {
        return Scaffold(
          backgroundColor: _paper,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  SizedBox(width: 240, child: _sidebar()),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ListView(
                      key: ValueKey((_tab, _class?['id'])),
                      children: [
                        _desktopHeader(),
                        const SizedBox(height: 20),
                        if (_tab == 3)
                          Align(
                            alignment: Alignment.topLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: _content(),
                            ),
                          )
                        else
                          _content(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _mobileBackground,
          bottomNavigationBar: _MobileNav(
            student: _student,
            index: _tab,
            onSelect: _select,
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: ListView(
              key: ValueKey((_tab, _class?['id'])),
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                _MobileHeader(
                  title: _title,
                  name: _name,
                  subtitle: _student ? 'Student portal' : 'Teacher portal',
                  home: _tab == 0,
                  openProfile: () => _select(3),
                  back: _class == null ? null : () => _select(2),
                  profile: _tab == 3,
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        _tab == 3 ? 0 : 12,
                        20,
                        0,
                      ),
                      child: _content(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _content() {
    if (_tab == 3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_student)
            _DataView(
              data: _profile!,
              retry: _refresh,
              content: (data) => _profilePanel(data),
            )
          else
            _profilePanel(),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
            onPressed: widget.signOut,
            child: const Text('Sign out'),
          ),
        ],
      );
    }
    final subject = _class;
    if (!_student && subject != null) {
      return _Roster(
        api: widget.api,
        subject: subject,
        gradeSaved: () => _teacherEnrollments = null,
      );
    }
    return _DataView(
      data: _subjects,
      retry: _refresh,
      content: (data) {
        final subjects = records(data, 'subjects');
        final enrolled = subjects
            .where((row) => row['enrolled'] == true)
            .toList();
        return switch (_tab) {
          1 => _subjectList(subjects),
          2 when _student => _grades(enrolled),
          2 => _subjectList(subjects, gradebook: true),
          _ => _home(subjects, enrolled),
        };
      },
    );
  }

  Widget _home(List<RecordData> subjects, List<RecordData> enrolled) {
    final grades = enrolled
        .map((item) => item['grade'])
        .whereType<num>()
        .toList();
    final average = grades.isEmpty
        ? '—'
        : (grades.reduce((a, b) => a + b) / grades.length).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _campusHeading(context, 'Overview', size: 20),
        const SizedBox(height: 8),
        if (_student)
          _MobileMetrics(
            values: [
              ('Subjects', '${enrolled.length}'),
              ('Average', average),
              ('Published grades', '${grades.length}'),
              ('Awaiting a grade', '${enrolled.length - grades.length}'),
            ],
          )
        else
          FutureBuilder<List<RecordData>>(
            future: _teacherEnrollments ??= _loadEnrollments(subjects),
            builder: (context, snapshot) {
              final enrollments = snapshot.data;
              return _MobileMetrics(
                values: [
                  ('My classes', '${subjects.length}'),
                  (
                    'Students',
                    enrollments == null
                        ? '—'
                        : '${enrollments.map((row) => row['student_id']).toSet().length}',
                  ),
                  (
                    'Graded enrollments',
                    enrollments == null
                        ? '—'
                        : '${enrollments.where((row) => row['grade'] != null).length}',
                  ),
                  (
                    'Awaiting a grade',
                    enrollments == null
                        ? '—'
                        : '${enrollments.where((row) => row['grade'] == null).length}',
                  ),
                ],
              );
            },
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _campusHeading(
                context,
                _student ? 'My subjects' : 'My classes',
                size: 22,
              ),
            ),
            TextButton(
              onPressed: () => _select(1),
              child: const Text('View all'),
            ),
          ],
        ),
        if ((_student ? enrolled : subjects).isEmpty)
          const _MobileCard(child: Text('No subjects to show yet.'))
        else
          for (final (index, item)
              in (_student ? enrolled : subjects).take(3).indexed)
            _MobileRecord(
              title: item['title'].toString(),
              subtitle: item['id'].toString(),
              highlighted: index == 0,
              action: _student ? null : 'Open',
              onTap: _student ? null : () => _select(2, subject: item),
            ),
      ],
    );
  }

  Future<List<RecordData>> _loadEnrollments(List<RecordData> subjects) async {
    final rosters = await Future.wait(
      subjects.map((subject) => _loadClassRoster(widget.api, subject)),
    );
    return [for (final roster in rosters) ...records(roster, 'students')];
  }

  Widget _subjectList(List<RecordData> subjects, {bool gradebook = false}) {
    if (subjects.isEmpty) {
      return _MobileCard(
        child: Text(
          _student
              ? 'No subjects are available for enrollment.'
              : 'No subjects have been assigned to you.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gradebook)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Select a class to view and edit grades.',
              style: TextStyle(color: _campusMuted),
            ),
          ),
        for (final item in subjects)
          _MobileRecord(
            title: item['title'].toString(),
            subtitle: item['id'].toString(),
            action: _student ? null : 'Open',
            onTap: _student ? null : () => _select(2, subject: item),
            trailing: !_student
                ? null
                : item['enrolled'] == true
                ? const Text('Enrolled', style: TextStyle(color: _teal))
                : _Enroll(
                    key: ValueKey(item['id']),
                    enroll: () => _enroll(item),
                  ),
          ),
      ],
    );
  }

  Widget _grades(List<RecordData> enrolled) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text(
            'Published results',
            style: TextStyle(color: _campusMuted),
          ),
        ),
        if (enrolled.isEmpty)
          const _MobileCard(
            child: Text('Enroll in a subject to see your grades here.'),
          ),
        for (final item in enrolled)
          _MobileRecord(
            title: item['title'].toString(),
            subtitle: item['id'].toString(),
            trailing: _MobileGrade(grade: item['grade']),
          ),
      ],
    );
  }

  Widget _profilePanel([RecordData? data]) {
    final name = data?['name']?.toString() ?? _name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _MobileMonogram(name: name),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _campusHeading(context, name, size: 22),
                        const SizedBox(height: 5),
                        Text(
                          data?['course']?.toString() ?? 'Faculty',
                          style: const TextStyle(color: _campusMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (data != null) ...[
                const SizedBox(height: 16),
                Text('Student ID: ${data['student_id']}'),
              ],
            ],
          ),
        ),
        if (data != null)
          _MobileCard(
            child: _Fields(
              key: ValueKey(data),
              labels: const {'name': 'Full name', 'course': 'Course'},
              initial: {'name': name, 'course': data['course'].toString()},
              action: 'Save profile',
              onSave: _saveProfile,
            ),
          ),
      ],
    );
  }
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.title,
    required this.name,
    required this.subtitle,
    required this.home,
    required this.openProfile,
    required this.profile,
    this.back,
  });

  final String title;
  final String name;
  final String subtitle;
  final bool home;
  final VoidCallback openProfile;
  final bool profile;
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          bounds.maxWidth > 640 ? (bounds.maxWidth - 600) / 2 : 20,
          MediaQuery.paddingOf(context).top + (home ? 10 : 18),
          bounds.maxWidth > 640 ? (bounds.maxWidth - 600) / 2 : 20,
          profile
              ? 30
              : home
              ? 12
              : 16,
        ),
        decoration: const BoxDecoration(
          color: _navy,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (home) ...[
              Row(
                children: [
                  const Expanded(child: _CampusWordmark(size: 23)),
                  IconButton(
                    onPressed: openProfile,
                    tooltip: 'Open profile',
                    icon: _MobileMonogram(name: name, small: true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                if (back != null)
                  IconButton(
                    onPressed: back,
                    tooltip: 'All gradebooks',
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: home ? 34 : 28,
                        height: 1.14,
                        letterSpacing: -.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (home) ...[
              const SizedBox(height: 5),
              Text(subtitle, style: const TextStyle(color: _campusSky)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MobileMonogram extends StatelessWidget {
  const _MobileMonogram({required this.name, this.small = false});
  final String name;
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      minWidth: small ? 48 : 72,
      minHeight: small ? 44 : 72,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: small ? Colors.white : _campusIce,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Text(
      _initials(name),
      style: TextStyle(
        fontSize: small ? 15 : 25,
        fontWeight: FontWeight.w700,
        color: _navy,
      ),
    ),
  );
}

class _MobileNav extends StatelessWidget {
  const _MobileNav({
    required this.student,
    required this.index,
    required this.onSelect,
  });
  final bool student;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Home', '51642', 'd41bb'),
      student ? ('Subjects', 'eb563', '5db11') : ('Classes', '66193', 'b115c'),
      (student ? 'Grades' : 'Gradebook', 'b5946', '8210f'),
      ('Profile', '1f33c', 'c48d7'),
    ];
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(10, 4, 10, 12),
      child: Center(
        heightFactor: 1,
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _navy,
            borderRadius: BorderRadius.circular(36),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2403045e),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              for (final (i, item) in items.indexed)
                Expanded(
                  child: Semantics(
                    selected: index == i,
                    child: IconButton(
                      tooltip: item.$1,
                      style: IconButton.styleFrom(
                        backgroundColor: index == i
                            ? Colors.white
                            : Colors.transparent,
                        minimumSize: const Size(48, 48),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => onSelect(i),
                      icon: _campusIcon(index == i ? item.$3 : item.$2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileCard extends StatelessWidget {
  const _MobileCard({
    required this.child,
    this.highlighted = false,
    this.onTap,
  });
  final Widget child;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(24));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: highlighted ? _campusIce : Colors.white,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(18), child: child),
        ),
      ),
    );
  }
}

class _MobileMetrics extends StatelessWidget {
  const _MobileMetrics({required this.values});
  final List<(String, String)> values;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scaler = MediaQuery.textScalerOf(context).scale(16);
      final columns = scaler > 24
          ? 1
          : bounds.maxWidth >= 720
          ? 4
          : bounds.maxWidth >= 300
          ? 2
          : 1;
      return Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          for (final (index, metric) in values.indexed)
            SizedBox(
              width: (bounds.maxWidth - 12 * (columns - 1)) / columns,
              child: _MobileMetric(
                label: metric.$1,
                value: metric.$2,
                highlight: index == 0,
              ),
            ),
        ],
      );
    },
  );
}

class _MobileMetric extends StatelessWidget {
  const _MobileMetric({
    required this.label,
    required this.value,
    required this.highlight,
  });
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
    decoration: BoxDecoration(
      color: highlight ? _campusSky : Colors.white,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _campusMuted, fontSize: 13)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: _navy,
            fontSize: 34,
            height: 1.05,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _MobileRecord extends StatelessWidget {
  const _MobileRecord({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.action,
    this.onTap,
    this.highlighted = false,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final String? action;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(subtitle, style: const TextStyle(color: _campusMuted)),
      ],
    );
    final end =
        trailing ??
        (action == null
            ? null
            : Container(
                constraints: const BoxConstraints(minWidth: 78),
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  color: _campusIce,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  action!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ));
    return _MobileCard(
      highlighted: highlighted,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, bounds) {
          if (end == null) return label;
          if (bounds.maxWidth < 250 ||
              MediaQuery.textScalerOf(context).scale(16) > 24) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 8), end],
            );
          }
          return Row(
            children: [
              Expanded(child: label),
              const SizedBox(width: 12),
              end,
            ],
          );
        },
      ),
    );
  }
}

class _MobileGrade extends StatelessWidget {
  const _MobileGrade({required this.grade});
  final Object? grade;

  @override
  Widget build(BuildContext context) {
    final score = grade;
    if (score is! num) {
      return const Text('Ungraded', style: TextStyle(color: _campusMuted));
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: score % 1 == 0 ? score.toStringAsFixed(0) : '$score',
            style: const TextStyle(
              color: _navy,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          const TextSpan(
            text: ' / 100',
            style: TextStyle(color: _campusMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _DataView extends StatelessWidget {
  const _DataView({
    required this.data,
    required this.retry,
    required this.content,
  });

  final Future<RecordData> data;
  final VoidCallback retry;
  final Widget Function(RecordData) content;

  @override
  Widget build(BuildContext context) => FutureBuilder<RecordData>(
    future: data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Align(
          alignment: Alignment.centerLeft,
          child: CircularProgressIndicator.adaptive(
            semanticsLabel: 'Loading records',
          ),
        );
      }
      if (snapshot.hasError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(liveRegion: true, child: Text('${snapshot.error}')),
            TextButton(onPressed: retry, child: const Text('Try again')),
          ],
        );
      }
      return content(snapshot.requireData);
    },
  );
}

class _Enroll extends StatefulWidget {
  const _Enroll({super.key, required this.enroll});
  final Future<void> Function() enroll;

  @override
  State<_Enroll> createState() => _EnrollState();
}

class _EnrollState extends State<_Enroll> {
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await widget.enroll();
    } catch (error) {
      if (mounted) _notice(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: _busy ? null : _submit,
    child: Text(_busy ? 'Enrolling...' : 'Enroll'),
  );
}

Future<RecordData> _loadClassRoster(
  RollCallApi api,
  RecordData subject,
) => api.request(
  'GET',
  '/roster?subject_id=${Uri.encodeQueryComponent(subject['id'].toString())}',
);

class _Roster extends StatefulWidget {
  const _Roster({
    required this.api,
    required this.subject,
    required this.gradeSaved,
  });
  final RollCallApi api;
  final RecordData subject;
  final VoidCallback gradeSaved;

  @override
  State<_Roster> createState() => _RosterState();
}

class _RosterState extends State<_Roster> {
  late Future<RecordData> _data = _load();

  Future<RecordData> _load() => _loadClassRoster(widget.api, widget.subject);

  void _refresh() => setState(() {
    _data = _load();
  });

  Future<void> _editGrade(RecordData student) async {
    Widget buildForm(BuildContext routeContext) => _Fields(
      labels: const {'grade': 'Grade'},
      initial: {'grade': student['grade']?.toString() ?? ''},
      numeric: true,
      action: 'Save grade',
      onSave: (fields) async {
        await widget.api.request('PUT', '/grade', {
          'subject_id': widget.subject['id'],
          'student_id': student['student_id'],
          ...fields,
        });
        if (routeContext.mounted) Navigator.of(routeContext).pop(true);
      },
    );

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final saved = wide
        ? await showDialog<bool>(
            context: context,
            builder: (dialogContext) => Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _campusHeading(
                              dialogContext,
                              student['name'].toString(),
                              size: 22,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.subject['id']} · ${widget.subject['title']}',
                        style: const TextStyle(color: _campusMuted),
                      ),
                      const SizedBox(height: 20),
                      buildForm(dialogContext),
                    ],
                  ),
                ),
              ),
            ),
          )
        : await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (routeContext) => Scaffold(
                backgroundColor: _mobileBackground,
                appBar: AppBar(title: const Text('Edit grade')),
                body: _page(routeContext, [
                  _campusHeading(routeContext, student['name'].toString()),
                  const SizedBox(height: 6),
                  Text(widget.subject['title'].toString()),
                  const SizedBox(height: 20),
                  _MobileCard(child: buildForm(routeContext)),
                ], width: 400),
              ),
            ),
          );
    if (!mounted || saved != true) return;
    widget.gradeSaved();
    _notice(context, 'Grade saved.');
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          '${widget.subject['id']} · ${widget.subject['title']}',
          style: const TextStyle(color: _campusMuted),
        ),
      ),
      _DataView(
        data: _data,
        retry: _refresh,
        content: (data) {
          final students = records(data, 'students');
          if (students.isEmpty) {
            return const _MobileCard(child: Text('No students enrolled yet.'));
          }
          return Column(
            children: [
              for (final student in students)
                _MobileRecord(
                  title: student['name'].toString(),
                  subtitle: student['student_id'].toString(),
                  trailing: _MobileGrade(grade: student['grade']),
                  onTap: () => _editGrade(student),
                ),
            ],
          );
        },
      ),
    ],
  );
}
