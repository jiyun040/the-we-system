import 'approval_home_dependencies.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/dio_provider.dart';

typedef CalendarHolidayMonth = ({int year, int month});

final calendarHolidaysProvider = FutureProvider.autoDispose
    .family<Map<DateTime, String>, CalendarHolidayMonth>((ref, month) async {
      try {
        final response = await ref
            .read(dioProvider)
            .get<Map<String, dynamic>>(
              '/calendar/holidays',
              queryParameters: {'year': month.year, 'month': month.month},
            );
        final rows =
            response.data?['holidays'] as List<dynamic>? ?? const <dynamic>[];
        final holidays = <DateTime, String>{};
        for (final row in rows) {
          if (row is! Map) continue;
          final date = DateTime.tryParse(row['date']?.toString() ?? '');
          if (date == null) continue;
          final day = DateUtils.dateOnly(date);
          final name = row['name']?.toString().trim() ?? '';
          final existing = holidays[day];
          holidays[day] = existing == null || existing.isEmpty
              ? name
              : name.isEmpty || existing.contains(name)
              ? existing
              : '$existing, $name';
        }
        ref.keepAlive();
        return holidays;
      } catch (cause, stackTrace) {
        logSwallowedError(cause, stackTrace);
        return const <DateTime, String>{};
      }
    });

/// 공휴일·일요일은 빨간 계열, 토요일은 파란 계열, 평일은 null
Color? calendarDayAccentColor(DateTime day, {required bool isHoliday}) {
  if (isHoliday || day.weekday == DateTime.sunday) return TheWeColor.danger;
  if (day.weekday == DateTime.saturday) return TheWeColor.blue300;
  return null;
}
