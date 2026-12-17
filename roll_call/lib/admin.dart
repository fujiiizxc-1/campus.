part of 'main.dart';

const _campusIce = Color(0xffcaf0f8);
const _campusSky = Color(0xff90e0ef);
const _campusSurf = Color(0xff00b4d8);
const _campusMuted = Color(0xff465b70);

class _CampusAuth extends StatelessWidget {
  const _CampusAuth({
    required this.web,
    required this.registering,
    required this.toggle,
    required this.form,
  });

  final bool web;
  final bool registering;
  final VoidCallback? toggle;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _campusHeading(
          context,
          registering ? 'Student sign up' : 'Sign in',
          size: web ? 34 : 36,
        ),
        const SizedBox(height: 24),
        form,
        const SizedBox(height: 18),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              registering ? 'Already have an account?' : 'New here?',
              style: const TextStyle(color: _campusMuted),
            ),
            TextButton(
              onPressed: toggle,
              child: Text(registering ? 'Sign in' : 'Sign up'),
            ),
          ],
        ),
      ],
    );
    if (!web) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _navy,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, bounds) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: bounds.maxHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            registering ? 22 : 60,
                            24,
                            registering ? 30 : 76,
                          ),
                          child: _CampusWordmark(size: registering ? 44 : 56),
                        ),
                        Container(
                          constraints: BoxConstraints(
                            minHeight:
                                (bounds.maxHeight - (registering ? 108 : 206))
                                    .clamp(0.0, double.infinity),
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(34),
                            ),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            24,
                            registering ? 26 : 42,
                            24,
                            28,
                          ),
                          child: SafeArea(top: false, child: fields),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 900;
            final brand = Container(
              padding: EdgeInsets.all(wide ? 48 : 24),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(26),
              ),
              alignment: wide
                  ? const Alignment(-1, -.18)
                  : Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CampusWordmark(size: wide ? 76 : 46),
                  const SizedBox(height: 10),
                  const Text(
                    'CAMPUS PORTAL',
                    style: TextStyle(
                      color: _campusSky,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
            if (!wide) {
              return _page(context, [
                brand,
                const SizedBox(height: 28),
                fields,
              ], width: 440);
            }
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: brand),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          registering
                              ? 32.0
                              : (bounds.maxHeight * .20).clamp(32.0, 220.0),
                          24,
                          24,
                        ),
                        child: SizedBox(width: 416, child: fields),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CampusWordmark extends StatelessWidget {
  const _CampusWordmark({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    'campus.',
    style: TextStyle(
      color: Colors.white,
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 1,
      letterSpacing: -size * .045,
    ),
  );
}

Widget _campusHeading(BuildContext context, String text, {double size = 28}) =>
    Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: size,
          height: 1.12,
          letterSpacing: -.6,
          fontWeight: FontWeight.w700,
          color: _navy,
        ),
      ),
    );

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .take(2)
    .map((word) => String.fromCharCode(word.runes.first).toUpperCase())
    .join();

Widget _campusIcon(String asset) =>
    SvgPicture.asset('assets/campus/$asset.svg', excludeFromSemantics: true);

class _CampusNavItem {
  const _CampusNavItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String activeIcon;
  final String inactiveIcon;
  final bool selected;
  final VoidCallback onTap;
}

class _CampusSidebar extends StatelessWidget {
  const _CampusSidebar({
    required this.subtitle,
    required this.items,
    required this.userName,
    required this.userRole,
    required this.signOut,
  });

  final String subtitle;
  final List<_CampusNavItem> items;
  final String userName;
  final String userRole;
  final VoidCallback? signOut;

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(24),
    color: _navy,
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 12),
            children: [
              const Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.all(Radius.circular(9)),
                    ),
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: Center(
                        child: Text(
                          'C',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 11),
                  _CampusWordmark(size: 23),
                ],
              ),
              const SizedBox(height: 30),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _campusSky,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    leading: _campusIcon(
                      item.selected ? item.activeIcon : item.inactiveIcon,
                    ),
                    title: Text(item.label),
                    textColor: Colors.white,
                    selectedColor: _navy,
                    selectedTileColor: Colors.white,
                    selected: item.selected,
                    onTap: item.onTap,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Material(
            color: _campusIce,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              dense: true,
              title: Text(
                userName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(userRole),
              trailing: IconButton(
                tooltip: 'Sign out',
                onPressed: signOut,
                icon: const Icon(Icons.logout, size: 19),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _AdminPortal extends StatefulWidget {
  const _AdminPortal({
    required this.api,
    required this.session,
    required this.signOut,
  });
  final RollCallApi api;
  final RecordData session;
  final VoidCallback? signOut;

  @override
  State<_AdminPortal> createState() => _AdminPortalState();
}

class _AdminPortalState extends State<_AdminPortal> {
  bool _directory = false;
  late Future<RecordData> _overview = widget.api.request('GET', '/overview');
  late Future<RecordData> _students = widget.api.request('GET', '/students');

  void _refresh() => setState(() {
    if (_directory) {
      _students = widget.api.request('GET', '/students');
    } else {
      _overview = widget.api.request('GET', '/overview');
    }
  });

  Widget _navigation({required bool compact}) => _CampusSidebar(
    subtitle: 'ADMINISTRATOR PORTAL',
    items: [
      for (final (directory, name, active, inactive) in [
        (false, 'Overview', '72ff9', 'f0d92'),
        (true, 'Students', '3b509', '40582'),
      ])
        _CampusNavItem(
          label: name,
          activeIcon: active,
          inactiveIcon: inactive,
          selected: _directory == directory,
          onTap: () {
            if (compact) Navigator.of(context).pop();
            setState(() => _directory = directory);
          },
        ),
    ],
    userName: widget.session['name']?.toString() ?? 'Administrator',
    userRole: 'Administrator',
    signOut: widget.signOut,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final compact = bounds.maxWidth < 900;
      return Scaffold(
        drawer: compact
            ? Drawer(child: SafeArea(child: _navigation(compact: true)))
            : null,
        appBar: compact
            ? AppBar(
                title: const _CampusWordmark(size: 24),
                actions: [
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: widget.signOut,
                    icon: const Icon(Icons.logout),
                  ),
                ],
              )
            : null,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(compact ? 14 : 24),
            child: Row(
              children: [
                if (!compact) ...[
                  SizedBox(width: 240, child: _navigation(compact: false)),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: ListView(
                    children: [
                      _AdminSurface(
                        child: Padding(
                          padding: EdgeInsets.all(compact ? 16 : 24),
                          child: Row(
                            children: [
                              Expanded(
                                child: _campusHeading(
                                  context,
                                  _directory ? 'Students' : 'Academic overview',
                                  size: compact ? 26 : 34,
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
                      ),
                      const SizedBox(height: 20),
                      _DataView(
                        data: _directory ? _students : _overview,
                        retry: _refresh,
                        content: (data) => _directory
                            ? _AdminSurface(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: _CampusDirectory(
                                    students: records(data, 'students'),
                                  ),
                                ),
                              )
                            : _AdminOverview(
                                data: data,
                                openRegister: () =>
                                    setState(() => _directory = true),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _AdminSurface extends StatelessWidget {
  const _AdminSurface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _AdminOverview extends StatelessWidget {
  const _AdminOverview({required this.data, required this.openRegister});
  final RecordData data;
  final VoidCallback openRegister;

  @override
  Widget build(BuildContext context) {
    final recent = records(data, 'recent_students');
    final total = data['student_count'] as int? ?? 0;
    final enrolled = data['enrolled_student_count'] as int? ?? 0;
    final undated = data['undated_student_count'] as int? ?? 0;
    final metrics = [
      ('Total students', total),
      ('Enrolled students', enrolled),
      ('Classes', data['subject_count'] as int? ?? 0),
      ('Teachers', data['teacher_count'] as int? ?? 0),
    ];
    final chart = _AdminSurface(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _campusHeading(context, 'Enrollment overview', size: 22),
            const SizedBox(height: 5),
            const Text(
              'New student registrations by month',
              style: TextStyle(color: _campusMuted),
            ),
            const SizedBox(height: 20),
            _RegistrationChart(months: records(data, 'registration_months')),
          ],
        ),
      ),
    );
    final status = _AdminSurface(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _campusHeading(context, 'Registration status', size: 22),
            const SizedBox(height: 16),
            for (final (label, detail, count) in [
              (
                'Enrolled students',
                'Registered for at least one class',
                enrolled,
              ),
              (
                'Awaiting enrollment',
                'Registered with no classes yet',
                total - enrolled,
              ),
              if (undated > 0)
                ('Earlier records', 'Registration date unavailable', undated),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Container(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      padding: const EdgeInsets.all(8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _campusIce,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            detail,
                            style: const TextStyle(
                              color: _campusMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AdminSurface(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final columns = bounds.maxWidth > 720
                    ? 4
                    : bounds.maxWidth > 320
                    ? 2
                    : 1;
                final width = (bounds.maxWidth - 10 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (label, value) in metrics)
                      SizedBox(
                        width: width,
                        child: _CampusMetric(
                          label: label,
                          value: '$value',
                          highlight: label == 'Total students',
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth < 760
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [chart, const SizedBox(height: 16), status],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 13, child: chart),
                    const SizedBox(width: 16),
                    Expanded(flex: 10, child: status),
                  ],
                ),
        ),
        const SizedBox(height: 20),
        _AdminSurface(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _campusHeading(
                      context,
                      'Recently added students',
                      size: 22,
                    ),
                    TextButton(
                      onPressed: openRegister,
                      child: const Text('View all students'),
                    ),
                  ],
                ),
                if (recent.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('New student registrations will appear here.'),
                  )
                else
                  _AdminStudentList(students: recent.take(4).toList()),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RegistrationChart extends StatelessWidget {
  const _RegistrationChart({required this.months});
  final List<RecordData> months;

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (months.isEmpty) return const Text('No registration data available.');
    final peak = months
        .map((row) => row['count'] as int)
        .fold(1, (a, b) => a > b ? a : b);
    return Stack(
      children: [
        const Positioned(
          top: 12,
          left: 0,
          right: 0,
          height: 144,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Divider(height: 1),
              Divider(height: 1),
              Divider(height: 1),
              Divider(height: 1),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, row) in months.indexed)
              Expanded(
                child: Column(
                  children: [
                    SizedBox(
                      height: 156,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Semantics(
                          label:
                              '${row['month']}: ${row['count']} registrations',
                          child: Tooltip(
                            message: '${row['count']} registrations',
                            child: Container(
                              width: 48,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 144 * (row['count'] as int) / peak,
                              decoration: BoxDecoration(
                                color: i == months.length - 1
                                    ? _teal
                                    : _campusSurf,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(7),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labels[(int.tryParse(
                                    row['month'].toString().split('-').last,
                                  ) ??
                                  1)
                              .clamp(1, 12) -
                          1],
                      style: const TextStyle(color: _campusMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CampusMetric extends StatelessWidget {
  const _CampusMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 130),
    padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
    decoration: BoxDecoration(
      color: highlight ? _campusSky : Colors.white,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _campusMuted)),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 34,
            height: 1.04,
            fontWeight: FontWeight.w800,
            color: _navy,
          ),
        ),
      ],
    ),
  );
}

class _AdminStudentList extends StatelessWidget {
  const _AdminStudentList({required this.students});
  final List<RecordData> students;

  void _show(BuildContext context, RecordData student) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(student['name'].toString()),
      content: Text(
        "School ID: ${student['student_id']}\nProgram: ${student['course']}",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      if (bounds.maxWidth < 520 ||
          MediaQuery.textScalerOf(context).scale(16) > 21) {
        return Column(
          children: [
            for (final student in students)
              ListTile(
                title: Text(student['name'].toString()),
                subtitle: Text(
                  "${student['student_id']} · ${student['course']}",
                ),
                onTap: () => _show(context, student),
              ),
          ],
        );
      }
      return Table(
        columnWidths: const {
          0: FlexColumnWidth(1.5),
          1: FlexColumnWidth(1.4),
          2: IntrinsicColumnWidth(),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: const TableBorder(horizontalInside: BorderSide(color: _rule)),
        children: [
          const TableRow(
            decoration: BoxDecoration(
              color: _paper,
              borderRadius: BorderRadius.all(Radius.circular(9)),
            ),
            children: [
              Padding(padding: EdgeInsets.all(13), child: Text('Student name')),
              Padding(padding: EdgeInsets.all(13), child: Text('Program')),
              SizedBox.shrink(),
            ],
          ),
          for (final student in students)
            TableRow(
              children: [
                ListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _campusIce,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _initials(student['name'].toString()),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  title: Text(
                    student['name'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    student['student_id'].toString(),
                    style: const TextStyle(color: _campusMuted),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(student['course'].toString()),
                ),
                TextButton(
                  onPressed: () => _show(context, student),
                  child: const Text('View'),
                ),
              ],
            ),
        ],
      );
    },
  );
}

class _CampusDirectory extends StatefulWidget {
  const _CampusDirectory({required this.students});
  final List<RecordData> students;

  @override
  State<_CampusDirectory> createState() => _CampusDirectoryState();
}

class _CampusDirectoryState extends State<_CampusDirectory> {
  static const _pageSize = 6;
  String _query = '';
  String? _program;
  int _pageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final programs =
        widget.students.map((row) => row['course'].toString()).toSet().toList()
          ..sort();
    final program = programs.contains(_program) ? _program : null;
    final matching = widget.students
        .where(
          (row) =>
              (program == null || row['course'] == program) &&
              ['name', 'student_id', 'course'].any(
                (key) => row[key].toString().toLowerCase().contains(_query),
              ),
        )
        .toList();
    final lastPage = matching.isEmpty ? 0 : (matching.length - 1) ~/ _pageSize;
    final index = _pageIndex.clamp(0, lastPage);
    final first = index * _pageSize;
    final visible = matching.skip(first).take(_pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _campusHeading(context, 'All students', size: 22),
        const SizedBox(height: 5),
        Text(
          '${widget.students.length} records',
          style: const TextStyle(color: _campusMuted),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, bounds) => Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              SizedBox(
                width: bounds.maxWidth < 550 ? bounds.maxWidth : 330,
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search by name, student ID or course',
                    prefixIcon: Icon(Icons.search),
                    fillColor: _paper,
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() {
                    _query = value.trim().toLowerCase();
                    _pageIndex = 0;
                  }),
                ),
              ),
              SizedBox(
                width: bounds.maxWidth < 550 ? bounds.maxWidth : 196,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(program),
                  initialValue: program,
                  isExpanded: true,
                  decoration: const InputDecoration(isDense: true),
                  hint: const Text('All programs'),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('All programs'),
                    ),
                    for (final item in programs)
                      DropdownMenuItem(
                        value: item,
                        child: Text(item, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _program = value;
                    _pageIndex = 0;
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              widget.students.isEmpty
                  ? 'Student registrations will appear here.'
                  : 'No students match your search.',
            ),
          )
        else ...[
          _AdminStudentList(students: visible),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                'Showing ${first + 1}–${first + visible.length} of ${matching.length} students',
                style: const TextStyle(color: _campusMuted),
              ),
              if (lastPage > 0)
                Wrap(
                  children: [
                    TextButton(
                      onPressed: index > 0
                          ? () => setState(() => _pageIndex = index - 1)
                          : null,
                      child: const Text('Previous'),
                    ),
                    TextButton(
                      onPressed: index < lastPage
                          ? () => setState(() => _pageIndex = index + 1)
                          : null,
                      child: const Text('Next'),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}
