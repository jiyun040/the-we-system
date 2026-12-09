part of 'approval_monthly_attendance.dart';

String _attendanceKey(String employeeId, int day) => '$employeeId-$day';

String _attendanceCode({
  required DateTime date,
  String? leaveCode,
  String? savedCode,
  DateTime? today,
}) {
  if (leaveCode != null) return leaveCode;
  if (savedCode != null) return savedCode;
  final now = DateUtils.dateOnly(today ?? DateTime.now());
  if (DateUtils.dateOnly(date).isAfter(now)) return '';
  return date.weekday >= DateTime.saturday ? '휴' : '사';
}

Future<List<Map<String, dynamic>>> _fetchCalendarLeaves(Dio dio) async {
  final response = await dio.get<Map<String, dynamic>>('/calendar/events');
  final rows = response.data?['events'] as List<dynamic>? ?? const [];
  return [
    for (final row in rows)
      if (row is Map && row['kind'] == 'leave') Map<String, dynamic>.from(row),
  ];
}

bool _isFieldTeamAccount(EmployeeAccount? account) =>
    account?.department.replaceAll(RegExp(r'\s+'), '').contains('현장') ?? false;

Iterable<DateTime> _leaveDates(
  Map<String, dynamic> leave, {
  required bool isFieldTeam,
}) {
  final dates = {
    for (final value in leave['visibleDates'] as List<dynamic>? ?? const [])
      ?DateTime.tryParse('$value'),
  };
  if (!isFieldTeam) return dates;
  final start = DateTime.tryParse(leave['date']?.toString() ?? '');
  if (start == null) return dates;
  final end = DateTime.tryParse(leave['endDate']?.toString() ?? '') ?? start;
  for (
    var day = DateUtils.dateOnly(start);
    !day.isAfter(end);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    if (day.weekday == DateTime.saturday) dates.add(day);
  }
  return dates;
}

Map<String, String> _leaveCodesForMonth(
  List<Map<String, dynamic>> leaves,
  int year,
  int month, {
  bool Function(String employeeId)? isFieldTeam,
}) {
  final codes = <String, String>{};
  for (final leave in leaves) {
    final employeeId = leave['authorId']?.toString() ?? '';
    if (employeeId.isEmpty) continue;
    final code = leaveCodeForCalendarTitle(
      leave['title']?.toString() ?? '',
      leave['authorName']?.toString() ?? '',
    );
    final dates = _leaveDates(
      leave,
      isFieldTeam: isFieldTeam?.call(employeeId) ?? false,
    );
    for (final date in dates) {
      if (date.year == year && date.month == month) {
        codes[_attendanceKey(employeeId, date.day)] = code;
      }
    }
  }
  return codes;
}

Future<Map<String, String>> _fetchMonthlyRecordCodes(
  Dio dio, {
  required int year,
  required int month,
  required String group,
}) async {
  final response = await dio.get<dynamic>(
    '/attendance/monthly',
    queryParameters: {'year': year, 'month': month, 'group': group},
  );
  final body = response.data;
  final records = body is Map ? body['records'] : body;
  final codes = <String, String>{};
  if (records is! List) return codes;
  for (final item in records) {
    if (item is! Map) continue;
    final id = item['employeeId']?.toString();
    final day = int.tryParse('${item['day']}');
    final code = item['code']?.toString();
    if (id != null && day != null && code != null) {
      codes[_attendanceKey(id, day)] = code;
    }
  }
  return codes;
}

class _AttendanceArchiveSummary {
  const _AttendanceArchiveSummary({
    required this.id,
    required this.year,
    required this.group,
    required this.createdBy,
    required this.updatedAt,
  });

  factory _AttendanceArchiveSummary.fromJson(Map<String, dynamic> json) =>
      _AttendanceArchiveSummary(
        id: int.tryParse('${json['id']}') ?? 0,
        year: int.tryParse('${json['year']}') ?? 0,
        group: json['group']?.toString() ?? '전체',
        createdBy: json['createdBy']?.toString() ?? '',
        updatedAt:
            DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  final int id;
  final int year;
  final String group;
  final String createdBy;
  final DateTime updatedAt;

  String get title => '$year년 근태관리 기록부';
  String get fileName => '${year}_${group == '전체' ? '' : '${group}_'}근태관리_연간보관';
}

/// 보관본 스냅샷: 보관 시점의 직원 목록과 월별 근태 코드.
class _AttendanceArchiveSnapshot {
  const _AttendanceArchiveSnapshot({
    required this.year,
    required this.employees,
    required this.monthCodes,
  });

  factory _AttendanceArchiveSnapshot.fromJson(
    int year,
    Map<String, dynamic> json,
  ) {
    final employees = [
      for (final item in json['employees'] as List<dynamic>? ?? const [])
        if (item is Map)
          EmployeeAccount(
            id: item['id']?.toString() ?? '',
            password: '',
            name: item['name']?.toString() ?? '',
            department: item['department']?.toString() ?? '',
            affiliation: item['affiliation']?.toString() ?? '',
            position: item['position']?.toString() ?? '',
            hireDate: '',
          ),
    ];
    final months = json['months'] is Map
        ? Map<String, dynamic>.from(json['months'] as Map)
        : const <String, dynamic>{};
    final monthCodes = <int, Map<String, List<String>>>{};
    for (final entry in months.entries) {
      final month = int.tryParse(entry.key);
      final value = entry.value;
      if (month == null || value is! Map || value['codes'] is! Map) continue;
      monthCodes[month] = {
        for (final codeEntry in (value['codes'] as Map).entries)
          '${codeEntry.key}': [
            for (final code in codeEntry.value as List<dynamic>? ?? const [])
              '$code',
          ],
      };
    }
    return _AttendanceArchiveSnapshot(
      year: year,
      employees: employees,
      monthCodes: monthCodes,
    );
  }

  final int year;
  final List<EmployeeAccount> employees;
  final Map<int, Map<String, List<String>>> monthCodes;

  List<int> get months => monthCodes.keys.toList()..sort();

  Map<String, dynamic> toJson() => {
    'employees': [
      for (final employee in employees)
        {
          'id': employee.id,
          'name': employee.name,
          'position': employee.position,
          'department': employee.department,
          'affiliation': employee.affiliation,
        },
    ],
    'months': {
      for (final entry in monthCodes.entries)
        '${entry.key}': {
          'days': DateTime(year, entry.key + 1, 0).day,
          'codes': entry.value,
        },
    },
  };

  _MonthlyAttendanceReport reportFor(int month) {
    final days = DateTime(year, month + 1, 0).day;
    final codes = monthCodes[month] ?? const {};
    return _MonthlyAttendanceReport(
      year: year,
      month: month,
      dates: [for (var day = 1; day <= days; day++) DateTime(year, month, day)],
      employeeCodes: {
        for (final employee in employees)
          employee: [
            for (var day = 1; day <= days; day++)
              day <= (codes[employee.id]?.length ?? 0)
                  ? codes[employee.id]![day - 1]
                  : '',
          ],
      },
    );
  }

  List<_MonthlyAttendanceReport> get reports => [
    for (final month in months) reportFor(month),
  ];
}

extension _MonthlyArchiveActions on _MonthlyState {
  Future<void> archiveYear() async {
    final archiveYear = year;
    final archiveGroup = group;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => TheWeConfirmDialog(
        title: '$archiveYear년 근태관리 기록부를 보관할까요?',
        message:
            '소속 $archiveGroup의 1~12월 기록부를 서버에 보관합니다.\n'
            '이미 보관된 기록부가 있으면 지금 내용으로 바뀝니다.',
        primaryLabel: '보관하기',
        onPrimaryPressed: () => Navigator.pop(dialogContext, true),
        onSecondaryPressed: () => Navigator.pop(dialogContext, false),
      ),
    );
    if (confirmed != true || !mounted) return;
    final dio = ref.read(dioProvider);
    final archiveEmployees = employees;
    setArchiving(true);
    try {
      final leaves = await _fetchCalendarLeaves(dio);
      final saved = await Future.wait([
        for (var month = 1; month <= 12; month++)
          _fetchMonthlyRecordCodes(
            dio,
            year: archiveYear,
            month: month,
            group: archiveGroup,
          ),
      ]);
      final snapshot = _AttendanceArchiveSnapshot(
        year: archiveYear,
        employees: archiveEmployees,
        monthCodes: {
          for (var month = 1; month <= 12; month++)
            month: () {
              final leaveCodes = _leaveCodesForMonth(
                leaves,
                archiveYear,
                month,
                isFieldTeam: isFieldTeamEmployee,
              );
              final days = DateTime(archiveYear, month + 1, 0).day;
              return {
                for (final employee in archiveEmployees)
                  employee.id: [
                    for (var day = 1; day <= days; day++)
                      _attendanceCode(
                        date: DateTime(archiveYear, month, day),
                        leaveCode: leaveCodes[_attendanceKey(employee.id, day)],
                        savedCode:
                            saved[month - 1][_attendanceKey(employee.id, day)],
                      ),
                  ],
              };
            }(),
        },
      );
      await dio.post<dynamic>(
        '/attendance/archives',
        data: {
          'year': archiveYear,
          'group': archiveGroup,
          'snapshot': snapshot.toJson(),
        },
      );
      if (mounted) {
        showTheWeSnackBar(context, message: '$archiveYear년 근태관리 기록부를 보관했습니다.');
      }
    } on DioException catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: userFacingErrorMessage(
            ApiException.fromDio(error),
            fallback: '근태관리 기록부를 보관하지 못했습니다.',
          ),
          type: TheWeSnackBarType.error,
        );
      }
    } catch (_) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '근태관리 기록부를 보관하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    } finally {
      setArchiving(false);
    }
  }

  void openArchives() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _AttendanceArchiveListPage(),
      ),
    );
  }
}

Future<void> _saveAttendanceArchivePdf(
  BuildContext context,
  _AttendanceArchiveSummary summary,
  _AttendanceArchiveSnapshot snapshot,
) async {
  try {
    final bytes = await _attendanceReportsToPdf(snapshot.reports);
    await FileSaver.instance.saveFile(
      name: summary.fileName,
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
  } catch (_) {
    if (context.mounted) {
      showTheWeSnackBar(
        context,
        message: '보관된 근태관리 기록부 PDF를 저장하지 못했습니다.',
        type: TheWeSnackBarType.error,
      );
    }
  }
}

String _formatAttendanceArchiveDate(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${local.year}.${twoDigits(local.month)}.${twoDigits(local.day)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}

class _AttendanceArchivePageScaffold extends StatelessWidget {
  const _AttendanceArchivePageScaffold({
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 520;
    return Scaffold(
      backgroundColor: TheWeColor.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isPhone ? 18 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: '뒤로가기',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 18,
                      color: TheWeColor.black900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style:
                          (isPhone
                                  ? TheWeTextStyle.title
                                  : TheWeTextStyle.pageTitle)
                              .copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 56),
                  child: Text(
                    subtitle!,
                    style: TheWeTextStyle.caption.copyWith(
                      color: TheWeColor.black500,
                    ),
                  ),
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
              ],
              const SizedBox(height: 22),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceArchiveListPage extends ConsumerStatefulWidget {
  const _AttendanceArchiveListPage();

  @override
  ConsumerState<_AttendanceArchiveListPage> createState() =>
      _AttendanceArchiveListPageState();
}

class _AttendanceArchiveListPageState
    extends ConsumerState<_AttendanceArchiveListPage> {
  List<_AttendanceArchiveSummary> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/attendance/archives');
      final rows = response.data?['items'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _items = [
          for (final row in rows)
            if (row is Map)
              _AttendanceArchiveSummary.fromJson(
                Map<String, dynamic>.from(row),
              ),
        ];
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userFacingErrorMessage(
          ApiException.fromDio(error),
          fallback: '보관된 근태관리 기록부를 불러오지 못했습니다.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '보관된 근태관리 기록부를 불러오지 못했습니다.';
      });
    }
  }

  Future<_AttendanceArchiveSnapshot?> _fetchSnapshot(
    _AttendanceArchiveSummary item,
  ) async {
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/attendance/archives/${item.id}');
      final snapshot = response.data?['snapshot'];
      return _AttendanceArchiveSnapshot.fromJson(
        item.year,
        snapshot is Map
            ? Map<String, dynamic>.from(snapshot)
            : const <String, dynamic>{},
      );
    } catch (_) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '보관된 근태관리 기록부를 불러오지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
      return null;
    }
  }

  Future<void> _open(_AttendanceArchiveSummary item) async {
    final snapshot = await _fetchSnapshot(item);
    if (snapshot == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _AttendanceArchiveViewerPage(summary: item, snapshot: snapshot),
      ),
    );
  }

  Future<void> _download(_AttendanceArchiveSummary item) async {
    final snapshot = await _fetchSnapshot(item);
    if (snapshot == null || !mounted) return;
    await _saveAttendanceArchivePdf(context, item, snapshot);
  }

  Future<void> _delete(_AttendanceArchiveSummary item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => TheWeConfirmDialog(
        title: '보관된 기록부를 삭제할까요?',
        message: '${item.title}(${item.group})이 삭제되며 되돌릴 수 없습니다.',
        primaryLabel: '삭제',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.pop(dialogContext, true),
        onSecondaryPressed: () => Navigator.pop(dialogContext, false),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(dioProvider)
          .delete<void>('/attendance/archives/${item.id}');
      if (!mounted) return;
      showTheWeSnackBar(context, message: '보관된 기록부를 삭제했습니다.');
      await _load();
    } catch (_) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '보관된 기록부를 삭제하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TheWeTextStyle.body),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      );
    } else if (_items.isEmpty) {
      content = Center(
        child: Text(
          '보관된 근태관리 기록부가 없습니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
      );
    } else {
      content = ListView.builder(
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              key: ValueKey('attendance-archive-${item.id}'),
              color: TheWeColor.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: TheWeColor.black300.withValues(alpha: 0.35),
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                leading: const Icon(
                  Icons.event_note_outlined,
                  color: TheWeColor.blue300,
                ),
                title: Text(
                  item.title,
                  style: TheWeTextStyle.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '소속 ${item.group} · 보관일 '
                  '${_formatAttendanceArchiveDate(item.updatedAt)}'
                  '${item.createdBy.isEmpty ? '' : ' · ${item.createdBy}'}',
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
                onTap: () => _open(item),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: '확인',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => _open(item),
                    ),
                    IconButton(
                      tooltip: '다운로드',
                      icon: const Icon(Icons.download_outlined),
                      onPressed: () => _download(item),
                    ),
                    IconButton(
                      tooltip: '삭제',
                      color: TheWeColor.danger,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(item),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    return _AttendanceArchivePageScaffold(
      title: '보관된 근태관리 기록부',
      subtitle: '목록을 눌러 확인하고, PDF로 다운로드하거나 삭제할 수 있습니다.',
      child: content,
    );
  }
}

class _AttendanceArchiveViewerPage extends StatefulWidget {
  const _AttendanceArchiveViewerPage({
    required this.summary,
    required this.snapshot,
  });

  final _AttendanceArchiveSummary summary;
  final _AttendanceArchiveSnapshot snapshot;

  @override
  State<_AttendanceArchiveViewerPage> createState() =>
      _AttendanceArchiveViewerPageState();
}

class _AttendanceArchiveViewerPageState
    extends State<_AttendanceArchiveViewerPage> {
  late int _month = widget.snapshot.months.isEmpty
      ? 1
      : widget.snapshot.months.first;

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final report = snapshot.reportFor(_month);
    return _AttendanceArchivePageScaffold(
      title: '${widget.summary.title} (${widget.summary.group})',
      subtitle: '보관일 ${_formatAttendanceArchiveDate(widget.summary.updatedAt)}',
      actions: [
        TheWeDropdown<int>(
          key: const ValueKey('attendance-archive-month'),
          width: 110,
          value: _month,
          items: snapshot.months.isEmpty ? [_month] : snapshot.months,
          labelBuilder: (value) => '$value월',
          onChanged: (value) {
            if (value != null) setState(() => _month = value);
          },
        ),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            key: const ValueKey('attendance-archive-download'),
            onPressed: () =>
                _saveAttendanceArchivePdf(context, widget.summary, snapshot),
            icon: const Icon(Icons.download_outlined),
            label: const Text('PDF 다운로드'),
          ),
        ),
      ],
      child: snapshot.employees.isEmpty
          ? Center(
              child: Text(
                '보관된 직원 기록이 없습니다.',
                style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
              ),
            )
          : SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final table in report.tables) ...[
                      if (table.isCodeTable) const SizedBox(height: 20),
                      _MonthlyAttendanceGrid(
                        table: table,
                        canEdit: (_, _) => false,
                        onEdit: (_, _) {},
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
