import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'approval_absence_dependencies.dart';
import '../../../../../core/network/api_exception.dart';
import 'approval_absence_cards.dart';
import '../../../../../core/network/dio_provider.dart';
import 'package:the_we_system/common/components/the_we_sub_page_scaffold.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';

part 'approval_monthly_attendance_archive.dart';
part 'approval_monthly_attendance_report.dart';
part 'approval_monthly_attendance_archive_pages.dart';
part 'approval_monthly_attendance_grid.dart';

class ApprovalMonthlyAttendanceSection extends ConsumerStatefulWidget {
  const ApprovalMonthlyAttendanceSection({super.key, required this.accounts});

  final List<EmployeeAccount> accounts;

  @override
  ConsumerState<ApprovalMonthlyAttendanceSection> createState() =>
      _MonthlyState();
}

class _MonthlyState extends ConsumerState<ApprovalMonthlyAttendanceSection> {
  int year = DateTime.now().year;
  int month = DateTime.now().month;
  String group = '전체';
  final codes = <String, String>{};

  final leaveCodes = <String, String>{};
  bool archiving = false;

  void setArchiving(bool value) {
    if (mounted) setState(() => archiving = value);
  }

  final groups = const ['전체', '우리기술 본사', '현장직', '더우리기술'];

  int get days => DateTime(year, month + 1, 0).day;

  List<EmployeeAccount> get employees =>
      widget.accounts
          .where((e) => !e.isRetired && e.id != 'admin')
          .where((e) => group == '전체' || e.affiliation.trim() == group)
          .toList()
        ..sort(compareEmployeeOrganizationOrder);

  String key(String id, int day) => '$id-$day';

  bool isFieldTeamEmployee(String id) => _isFieldTeamAccount(
    widget.accounts.where((account) => account.id == id).firstOrNull,
  );

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await Future.wait([_loadRecords(), _loadCalendarLeaves()]);
  }

  Future<void> _loadCalendarLeaves() async {
    final requestedYear = year;
    final requestedMonth = month;
    try {
      final leaves = await _fetchCalendarLeaves(ref.read(dioProvider));
      final next = _leaveCodesForMonth(
        leaves,
        requestedYear,
        requestedMonth,
        isFieldTeam: isFieldTeamEmployee,
      );
      if (!mounted || requestedYear != year || requestedMonth != month) return;
      setState(() {
        leaveCodes
          ..clear()
          ..addAll(next);
      });
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '캘린더 휴가 일정을 불러오지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _loadRecords() async {
    try {
      final records = await _fetchMonthlyRecordCodes(
        ref.read(dioProvider),
        year: year,
        month: month,
        group: group,
      );
      codes.addAll(records);
      if (mounted) setState(() {});
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '근태관리 기록부를 불러오지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _changeFilters({
    int? nextYear,
    int? nextMonth,
    String? nextGroup,
  }) async {
    setState(() {
      if (nextYear != null) year = nextYear;
      if (nextMonth != null) month = nextMonth;
      if (nextGroup != null) group = nextGroup;
      codes.clear();
      leaveCodes.clear();
    });
    await load();
  }

  Future<void> edit(EmployeeAccount employee, int day) async {
    final previous = codes[key(employee.id, day)];
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _AttendanceCodeDialog(
        title: '${employee.name} · $month월 $day일',
        initialCode: codeFor(employee, day),
      ),
    );
    if (!mounted || value == null || value.isEmpty) return;
    setState(() => codes[key(employee.id, day)] = value);
    try {
      await ref
          .read(dioProvider)
          .put(
            '/attendance/monthly',
            data: {
              'year': year,
              'month': month,
              'employeeId': employee.id,
              'day': day,
              'code': value,
            },
          );
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (!mounted) return;
      setState(() {
        if (previous == null) {
          codes.remove(key(employee.id, day));
        } else {
          codes[key(employee.id, day)] = previous;
        }
      });
      showTheWeSnackBar(
        context,
        message: '근태 코드를 저장하지 못했습니다.',
        type: TheWeSnackBarType.error,
      );
    }
  }

  void _goBack() {
    final menu = GoRouterState.of(context).uri.queryParameters['menu'];
    if (menu == 'management') {
      context.goNamed(AppRouteName.admin);
      return;
    }
    context.goNamed(
      AppRouteName.absence,
      queryParameters: const {'section': 'my-status'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final isManagement =
        GoRouterState.of(context).uri.queryParameters['menu'] == 'management';
    return ApprovalAttendanceSectionCard(
      title: '월간 근태관리 기록부',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('monthly-attendance-back'),
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back),
              label: Text(isManagement ? '근태관리로 돌아가기' : '근태현황으로 돌아가기'),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final filters = Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TheWeDropdown<int>(
                    key: const ValueKey('monthly-attendance-year'),
                    width: 130,
                    value: year,
                    // 지난 연도는 '보관하기'로 서버에 보관하고 보관 목록에서 확인
                    items: [DateTime.now().year],
                    labelBuilder: (v) => '$v년',
                    onChanged: (v) {
                      if (v != null) _changeFilters(nextYear: v);
                    },
                  ),
                  TheWeDropdown<int>(
                    key: const ValueKey('monthly-attendance-month'),
                    width: 110,
                    value: month,
                    items: [for (var i = 1; i <= 12; i++) i],
                    labelBuilder: (v) => '$v월',
                    onChanged: (v) {
                      if (v != null) _changeFilters(nextMonth: v);
                    },
                  ),
                  TheWeDropdown<String>(
                    key: const ValueKey('monthly-attendance-group'),
                    width: 170,
                    value: group,
                    items: groups,
                    labelBuilder: (v) => v,
                    onChanged: (v) {
                      if (v != null) _changeFilters(nextGroup: v);
                    },
                  ),
                ],
              );
              final actions = Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const ValueKey('monthly-attendance-archive'),
                      onPressed: archiving ? null : archiveYear,
                      icon: archiving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.inventory_2_outlined),
                      label: const Text('보관하기'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const ValueKey('monthly-attendance-archives'),
                      onPressed: openArchives,
                      icon: const Icon(Icons.folder_open_outlined),
                      label: const Text('보관된 근태관리 기록부'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const ValueKey('monthly-attendance-pdf'),
                      onPressed: exportPdf,
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('PDF로 출력'),
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 1000) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    filters,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: actions),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: filters),
                  const SizedBox(width: 10),
                  actions,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          if (employees.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  '표시할 직원이 없습니다.',
                  style: TheWeTextStyle.body.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
              ),
            )
          else
            buildReport(),
        ],
      ),
    );
  }
}
