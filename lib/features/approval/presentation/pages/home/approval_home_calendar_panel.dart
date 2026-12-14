import 'approval_home_dependencies.dart';
import 'approval_home_calendar_day.dart';
import 'approval_home_calendar_dialog.dart';
import 'approval_home_calendar_holidays.dart';
import 'approval_home_calendar_models.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_direct_leave.dart';

part 'approval_home_selected_day_events.dart';
part 'approval_home_calendar_event_actions.dart';

class ApprovalHomeCalendarPanel extends ConsumerStatefulWidget {
  const ApprovalHomeCalendarPanel({super.key});

  @override
  ConsumerState<ApprovalHomeCalendarPanel> createState() =>
      _ApprovalHomeCalendarPanelState();
}

class _ApprovalHomeCalendarPanelState
    extends ConsumerState<ApprovalHomeCalendarPanel> {
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  final Map<DateTime, List<ApprovalCalendarEvent>> _events = {};
  String? _loadError;

  /// 분리한 확장에서 화면 상태를 바꿀 때 사용함
  void _update(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _focusedDay = today;
    _selectedDay = today;
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/calendar/events');
      final rows = response.data?['events'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _events.clear();
        for (final row in rows) {
          if (row is! Map) continue;
          final data = Map<String, dynamic>.from(row);
          final start = DateTime.tryParse(data['date']?.toString() ?? '');
          if (start == null) continue;
          final event = ApprovalCalendarEvent.fromJson(data);
          var days = event.visibleDates.isNotEmpty
              ? event.visibleDates
              : _calendarDaysBetween(start, event.endDate ?? start);
          if (event.kind == 'leave' && _isFieldTeam(event.authorId)) {
            final range = _calendarDaysBetween(start, event.endDate ?? start);
            days = {
              ...days,
              ...range.where((day) => day.weekday == DateTime.saturday),
            }.toList();
          }
          for (final day in days) {
            _events.putIfAbsent(DateUtils.dateOnly(day), () => []).add(event);
          }
        }
        _appendFieldTeamLeaveRequests();
        _loadError = null;
      });
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) setState(() => _loadError = '공유 일정을 불러오지 못했습니다.');
    }
  }

  bool _isFieldTeam(String userId) {
    final account = _accountFor(userId);
    return account != null && isFieldTeamDepartment(account.department);
  }

  EmployeeAccount? _accountFor(String userId) => ref
      .read(approvalDashboardControllerProvider)
      .asData
      ?.value
      .accounts
      .where((item) => item.id == userId)
      .firstOrNull;

  void _appendFieldTeamLeaveRequests() {
    final state = ref.read(approvalDashboardControllerProvider).asData?.value;
    if (state == null) return;
    final existingIds = _events.values
        .expand((events) => events)
        .map((event) => event.id)
        .toSet();
    for (final request in state.leaveRequests) {
      if (request.status != '승인완료' ||
          !_isFieldTeam(request.userId) ||
          existingIds.contains('leave-${request.id}')) {
        continue;
      }
      final start = DateTime.tryParse(request.startDate);
      if (start == null) continue;
      final end = DateTime.tryParse(request.endDate) ?? start;
      final dates = _calendarDaysBetween(
        start,
        end,
      ).where((day) => day.weekday != DateTime.sunday).toList();
      final account = _accountFor(request.userId);
      final event = ApprovalCalendarEvent(
        id: 'leave-${request.id}',
        authorId: request.userId,
        authorName: account?.name ?? '',
        kind: 'leave',
        endDate: end,
        visibleDates: dates,
        title: '${account?.name ?? '직원'} ${request.type}',
        time: '',
        place: '',
        colorKey: 'pink',
      );
      for (final day in dates) {
        _events.putIfAbsent(DateUtils.dateOnly(day), () => []).add(event);
      }
    }
  }

  List<DateTime> _calendarDaysBetween(DateTime start, DateTime end) {
    final days = <DateTime>[];
    for (
      var day = DateUtils.dateOnly(start);
      !day.isAfter(end);
      day = day.add(const Duration(days: 1))
    ) {
      days.add(day);
    }
    return days;
  }

  void _moveMonth(int delta) {
    setState(() {
      _focusedDay = DateTime(_focusedDay.year, _focusedDay.month + delta, 1);
      _selectedDay = DateUtils.dateOnly(_focusedDay);
    });
  }

  List<ApprovalCalendarEvent> _eventsForDay(DateTime day) {
    return _events[DateUtils.dateOnly(day)] ?? const [];
  }

  Map<DateTime, String> _holidays = const {};

  Map<DateTime, String> _watchHolidays() {
    final holidays = <DateTime, String>{};
    for (final offset in const [-1, 0, 1]) {
      final month = DateTime(_focusedDay.year, _focusedDay.month + offset, 1);
      final monthHolidays = ref
          .watch(
            calendarHolidaysProvider((year: month.year, month: month.month)),
          )
          .asData
          ?.value;
      if (monthHolidays != null) holidays.addAll(monthHolidays);
    }
    return holidays;
  }

  String? _holidayName(DateTime day) => _holidays[DateUtils.dateOnly(day)];

  ApprovalCalendarDayCard _dayCard(
    DateTime day,
    DateTime focusedDay, {
    bool? isCurrentMonth,
    bool? isToday,
    bool? isSelected,
  }) {
    return ApprovalCalendarDayCard(
      date: day,
      isCurrentMonth: isCurrentMonth ?? day.month == focusedDay.month,
      isToday: isToday ?? isSameDay(day, DateTime.now()),
      isSelected: isSelected ?? isSameDay(day, _selectedDay),
      events: _eventsForDay(day),
      onEventTap: (event) => _openEventDetail(day, event),
      holidayName: _holidayName(day),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['일', '월', '화', '수', '목', '금', '토'];
    _holidays = _watchHolidays();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final rowHeight = compact ? 56.0 : 72.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('공유 캘린더', style: TheWeTextStyle.title),
            if (_loadError != null)
              Text(
                _loadError!,
                style: TheWeTextStyle.caption.copyWith(
                  color: TheWeColor.danger,
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_focusedDay.year}년 ${_focusedDay.month}월',
                    style: TheWeTextStyle.title.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ApprovalCalendarNavButton(
                  icon: Icons.chevron_left_rounded,
                  onPressed: () => _moveMonth(-1),
                ),
                const SizedBox(width: 8),
                ApprovalCalendarNavButton(
                  icon: Icons.chevron_right_rounded,
                  onPressed: () => _moveMonth(1),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: labels
                  .map(
                    (label) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TheWeTextStyle.caption.copyWith(
                            color: label == '일'
                                ? TheWeColor.danger
                                : label == '토'
                                ? TheWeColor.blue300
                                : TheWeColor.black500,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            TableCalendar<ApprovalCalendarEvent>(
              key: const Key('approval-month-calendar'),
              firstDay: DateTime(2020),
              lastDay: DateTime(2035, 12, 31),
              focusedDay: _focusedDay,
              rowHeight: rowHeight,
              availableGestures: AvailableGestures.none,
              headerVisible: false,
              daysOfWeekVisible: false,
              selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
              eventLoader: _eventsForDay,
              startingDayOfWeek: StartingDayOfWeek.sunday,
              calendarStyle: const CalendarStyle(
                outsideDaysVisible: true,
                markerSize: 0,
              ),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = DateUtils.dateOnly(selectedDay);
                  _focusedDay = focusedDay;
                });
              },
              onPageChanged: (focusedDay) {
                setState(() => _focusedDay = focusedDay);
              },
              calendarBuilders: CalendarBuilders<ApprovalCalendarEvent>(
                defaultBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay),
                todayBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay, isToday: true),
                selectedBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay, isSelected: true),
                outsideBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay, isCurrentMonth: false),
                disabledBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay),
                holidayBuilder: (context, day, focusedDay) =>
                    _dayCard(day, focusedDay),
              ),
            ),
            const SizedBox(height: 12),
            _SelectedDayEvents(
              date: _selectedDay,
              holidayName: _holidayName(_selectedDay),
              events: _eventsForDay(_selectedDay),
              onAddEvent: () => _openAddEventDialog(_selectedDay),
              onEventTap: (event) => _openEventDetail(_selectedDay, event),
            ),
          ],
        );
      },
    );
  }
}
