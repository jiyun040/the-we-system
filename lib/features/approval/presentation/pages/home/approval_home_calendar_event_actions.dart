part of 'approval_home_calendar_panel.dart';

extension _CalendarEventActions on _ApprovalHomeCalendarPanelState {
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
        _update(() {
          _selectedDay = DateUtils.dateOnly(day);
          _focusedDay = DateUtils.dateOnly(day);
        });
      }
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) _update(() => _loadError = '일정을 저장하지 못했습니다.');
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
            if (mounted) _update(() => _loadError = message);
            return;
          }
        } else {
          await ref
              .read(dioProvider)
              .delete<void>('/calendar/events/${event.id}');
        }
        await _loadEvents();
      } catch (cause, stackTrace) {
        logSwallowedError(cause, stackTrace);
        if (mounted) _update(() => _loadError = '일정을 삭제하지 못했습니다.');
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
        _update(() => _loadError = '수정할 휴가 내역을 찾을 수 없습니다.');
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
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) _update(() => _loadError = '일정을 수정하지 못했습니다.');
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
}
