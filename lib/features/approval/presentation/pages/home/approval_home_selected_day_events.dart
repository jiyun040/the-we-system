part of 'approval_home_calendar_panel.dart';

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
