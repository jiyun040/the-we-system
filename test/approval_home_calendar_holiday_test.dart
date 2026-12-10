import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/pages/home/approval_home_calendar_day.dart';
import 'package:the_we_system/features/approval/presentation/pages/home/approval_home_calendar_panel.dart';

void main() {
  final today = DateUtils.dateOnly(DateTime.now());
  final monthStart = DateTime(today.year, today.month, 1);

  DateTime firstOfWeekday(int weekday) =>
      monthStart.add(Duration(days: (weekday - monthStart.weekday + 7) % 7));

  // 이번 달 첫 수요일을 공휴일로 응답한다.
  final holiday = firstOfWeekday(DateTime.wednesday);
  final saturday = firstOfWeekday(DateTime.saturday);
  final sunday = firstOfWeekday(DateTime.sunday);
  final weekday = firstOfWeekday(DateTime.tuesday);

  String yyyymmdd(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  Dio calendarApi({required bool holidaysFail, List<String>? requested}) {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/calendar/events') {
            handler.resolve(
              Response(requestOptions: options, data: {'events': []}),
            );
          } else if (options.path == '/calendar/holidays') {
            requested?.add(
              '${options.queryParameters['year']}-'
              '${options.queryParameters['month']}',
            );
            if (holidaysFail) {
              handler.reject(DioException(requestOptions: options));
              return;
            }
            final isThisMonth =
                options.queryParameters['year'] == holiday.year &&
                options.queryParameters['month'] == holiday.month;
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'holidays': [
                    if (isThisMonth)
                      {'date': yyyymmdd(holiday), 'name': '테스트공휴일'},
                  ],
                },
              ),
            );
          } else {
            handler.reject(DioException(requestOptions: options));
          }
        },
      ),
    );
    return dio;
  }

  Future<void> pumpPanel(WidgetTester tester, Dio dio, double width) async {
    await tester.binding.setSurfaceSize(Size(width, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: width,
                child: const ApprovalHomeCalendarPanel(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Color? dayColor(WidgetTester tester, DateTime day) {
    final card = find.byWidgetPredicate(
      (w) =>
          w is ApprovalCalendarDayCard &&
          DateUtils.isSameDay(w.date, day) &&
          w.isCurrentMonth,
    );
    final text = tester.widget<Text>(
      find.descendant(of: card, matching: find.text('${day.day}')),
    );
    return text.style?.color;
  }

  bool isSelectedDay(DateTime day) => DateUtils.isSameDay(day, today);

  for (final width in [900.0, 360.0]) {
    testWidgets('일요일·공휴일은 빨간색, 토요일은 파란색으로 표시한다 (폭 $width)', (tester) async {
      final requested = <String>[];
      await pumpPanel(
        tester,
        calendarApi(holidaysFail: false, requested: requested),
        width,
      );

      expect(requested, contains('${today.year}-${today.month}'));
      if (!isSelectedDay(sunday)) {
        expect(dayColor(tester, sunday), TheWeColor.danger);
      }
      if (!isSelectedDay(holiday)) {
        expect(dayColor(tester, holiday), TheWeColor.danger);
      }
      if (!isSelectedDay(saturday)) {
        expect(dayColor(tester, saturday), TheWeColor.blue300);
      }
      if (!isSelectedDay(weekday)) {
        expect(dayColor(tester, weekday), TheWeColor.black900);
      }
      expect(find.byTooltip('테스트공휴일'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('선택한 날짜가 공휴일이면 일정 제목 옆에 공휴일 이름을 표시한다', (tester) async {
    await pumpPanel(tester, calendarApi(holidaysFail: false), 900);

    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w is ApprovalCalendarDayCard &&
              DateUtils.isSameDay(w.date, holiday) &&
              w.isCurrentMonth,
        ),
        matching: find.text('${holiday.day}'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('${holiday.month}월 ${holiday.day}일 일정  테스트공휴일'),
      findsOneWidget,
    );
  });

  testWidgets('공휴일 조회가 실패해도 주말 색은 정상 표시한다', (tester) async {
    await pumpPanel(tester, calendarApi(holidaysFail: true), 900);

    if (!isSelectedDay(sunday)) {
      expect(dayColor(tester, sunday), TheWeColor.danger);
    }
    if (!isSelectedDay(saturday)) {
      expect(dayColor(tester, saturday), TheWeColor.blue300);
    }
    if (!isSelectedDay(holiday)) {
      expect(dayColor(tester, holiday), TheWeColor.black900);
    }
    expect(find.byKey(const Key('approval-month-calendar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
