import 'approval_home_dependencies.dart';
import 'approval_home_calendar_day.dart';
import 'approval_home_calendar_dialog.dart';
import 'approval_home_calendar_holidays.dart';
import 'approval_home_calendar_models.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_direct_leave.dart';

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
    } catch (_) {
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

  Future<void> _openAddEventDialog(DateTime day) async {
    final event = await showDialog<ApprovalCalendarEvent>(
      context: context,
      builder: (context) => ApprovalCalendarEventDialog(date: day),
    );

    if (event == null || !mounted) return;

    try {
      await ref
          .read(dioProvider)
          .post<Map<String, dynamic>>(
            '/calendar/events',
            data: {
              'date': day.toIso8601String().substring(0, 10),
              'title': event.title,
              'time': event.time,
              'place': event.place,
              'colorKey': event.colorKey,
            },
          );
      await _loadEvents();
      if (mounted) {
        setState(() {
          _selectedDay = DateUtils.dateOnly(day);
          _focusedDay = DateUtils.dateOnly(day);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadError = '일정을 저장하지 못했습니다.');
    }
  }

  Future<void> _openEventDetail(
    DateTime day,
    ApprovalCalendarEvent event,
  ) async {
    final action = await showDialog<ApprovalCalendarEventAction>(
      context: context,
      builder: (context) => TheWeModalSurface(
        maxWidth: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TheWeModalAlertIcon(
              icon: Icons.event_note_rounded,
              foregroundColor: TheWeColor.blue300,
              backgroundColor: TheWeColor.blueSurface,
            ),
            const SizedBox(height: 18),
            Text(
              event.title,
              textAlign: TextAlign.center,
              style: TheWeTextStyle.title.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ApprovalCalendarDetailLine(
                  label: '날짜',
                  value: formatApprovalKoreanDate(day),
                ),
                ApprovalCalendarDetailLine(
                  label: '작성자',
                  value: event.authorName,
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_canManage(event))
                  OutlinedButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(ApprovalCalendarEventAction.delete),
                    child: Text(
                      event.kind == 'leave' ? '휴가 삭제' : '삭제',
                      style: TheWeTextStyle.body.copyWith(
                        color: TheWeColor.pink,
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                if (_canManage(event))
                  OutlinedButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(ApprovalCalendarEventAction.edit),
                    child: Text(event.kind == 'leave' ? '휴가 수정' : '수정'),
                  ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: TheWeColor.blue300,
                  ),
                  child: const Text('닫기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;

    if (action == ApprovalCalendarEventAction.delete) {
      try {
        if (event.kind == 'leave') {
          final message = await ref
              .read(approvalDashboardControllerProvider.notifier)
              .deleteLeaveForEmployee(_leaveRequestId(event));
          if (message != null) {
            if (mounted) setState(() => _loadError = message);
            return;
          }
        } else {
          await ref
              .read(dioProvider)
              .delete<void>('/calendar/events/${event.id}');
        }
        await _loadEvents();
      } catch (_) {
        if (mounted) setState(() => _loadError = '일정을 삭제하지 못했습니다.');
      }
      return;
    }

    if (action != ApprovalCalendarEventAction.edit) return;

    if (event.kind == 'leave') {
      final state = ref.read(approvalDashboardControllerProvider).asData?.value;
      final requestId = _leaveRequestId(event);
      final request = state?.leaveRequests
          .where((item) => item.id == requestId)
          .firstOrNull;
      final account = state?.accounts
          .where((item) => item.id == event.authorId)
          .firstOrNull;
      if (request == null || account == null) {
        setState(() => _loadError = '수정할 휴가 내역을 찾을 수 없습니다.');
        return;
      }
      await showAdminEditLeaveDialog(context, ref, account, request);
      if (mounted) await _loadEvents();
      return;
    }

    final edited = await showDialog<ApprovalCalendarEvent>(
      context: context,
      builder: (context) =>
          ApprovalCalendarEventDialog(date: day, initialEvent: event),
    );

    if (edited == null || !mounted) return;

    try {
      await ref
          .read(dioProvider)
          .patch<Map<String, dynamic>>(
            '/calendar/events/${event.id}',
            data: {
              'title': edited.title,
              'time': edited.time,
              'place': edited.place,
              'colorKey': edited.colorKey,
            },
          );
      await _loadEvents();
    } catch (_) {
      if (mounted) setState(() => _loadError = '일정을 수정하지 못했습니다.');
    }
  }

  bool _canEdit(ApprovalCalendarEvent event) {
    final user = ref
        .read(approvalDashboardControllerProvider)
        .asData
        ?.value
        .currentUser;
    return event.authorId == user?.id ||
        user?.isAdmin == true ||
        user?.normalizedId == 'admin';
  }

  bool _canManage(ApprovalCalendarEvent event) {
    if (event.kind == 'leave') {
      final user = ref
          .read(approvalDashboardControllerProvider)
          .asData
          ?.value
          .currentUser;
      return user?.isAdmin == true || user?.normalizedId == 'admin';
    }
    return _canEdit(event);
  }

  String _leaveRequestId(ApprovalCalendarEvent event) =>
      event.id.replaceFirst('leave-', '');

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

class _SelectedDayEvents extends StatelessWidget {
  const _SelectedDayEvents({
    required this.date,
    required this.events,
    required this.onAddEvent,
    required this.onEventTap,
    this.holidayName,
  });

  final DateTime date;
  final String? holidayName;
  final List<ApprovalCalendarEvent> events;
  final VoidCallback onAddEvent;
  final ValueChanged<ApprovalCalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    final header = Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '${date.month}월 ${date.day}일 일정',
              children: [
                if (holidayName?.trim().isNotEmpty ?? false)
                  TextSpan(
                    text: '  ${holidayName!.trim()}',
                    style: const TextStyle(color: TheWeColor.danger),
                  ),
              ],
            ),
            style: TheWeTextStyle.caption.copyWith(
              color: TheWeColor.black500,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: onAddEvent,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('일정 추가'),
        ),
      ],
    );

    if (events.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Text(
            '등록된 일정이 없습니다.',
            style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 8),
        ...events.map(
          (event) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => onEventTap(event),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: event.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 28,
                      decoration: BoxDecoration(
                        color: event.color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TheWeTextStyle.body,
                      ),
                    ),
                    Text(event.authorName, style: TheWeTextStyle.caption),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
