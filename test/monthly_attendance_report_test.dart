import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/common/components/the_we_dropdown.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/attendance/approval_monthly_attendance.dart';

const _accounts = [
  EmployeeAccount(
    id: 'ceo',
    password: '',
    name: '대표직원',
    department: '대표이사',
    affiliation: '우리기술 본사',
    position: '대표',
    hireDate: '2020-01-01',
  ),
  EmployeeAccount(
    id: 'field',
    password: '',
    name: '현장직원',
    department: '현장운영팀',
    affiliation: '현장직',
    position: '사원',
    hireDate: '2020-01-01',
  ),
  EmployeeAccount(
    id: 'retired',
    password: '',
    name: '퇴사직원',
    department: '연구소',
    affiliation: '우리기술 본사',
    position: '사원',
    hireDate: '2020-01-01',
    retiredAt: '2026-01-31',
  ),
];

const _archiveSummary = {
  'id': 7,
  'year': 2025,
  'group': '전체',
  'createdBy': '관리자',
  'createdAt': '2026-01-02T09:00:00+09:00',
  'updatedAt': '2026-01-02T09:00:00+09:00',
};

const _archiveSnapshot = {
  'employees': [
    {'id': 'old', 'name': '보관직원', 'position': '과장'},
  ],
  'months': {
    '12': {
      'days': 31,
      'codes': {
        'old': ['연', '반', '사'],
      },
    },
  },
};

Dio _attendanceApi(
  List<RequestOptions> requests, {
  List<Map<String, dynamic>> calendarEvents = const [],
  bool failRequests = false,
}) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        if (failRequests) {
          handler.reject(
            DioException.badResponse(
              statusCode: 500,
              requestOptions: options,
              response: Response(requestOptions: options, statusCode: 500),
            ),
          );
          return;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            data: switch ((options.method, options.path)) {
              (_, '/calendar/events') => {'events': calendarEvents},
              ('GET', '/attendance/archives') => {
                'items': [_archiveSummary],
              },
              ('GET', '/attendance/archives/7') => {
                ..._archiveSummary,
                'snapshot': _archiveSnapshot,
              },
              (_, '/attendance/archives') ||
              (_, '/attendance/archives/7') => {'id': 7},
              _ => {'records': []},
            },
          ),
        );
      },
    ),
  );
  return dio;
}

Future<void> _pump(
  WidgetTester tester,
  List<RequestOptions> requests, {
  Size size = const Size(1800, 1400),
  List<Map<String, dynamic>> calendarEvents = const [],
  bool failRequests = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final router = GoRouter(
    initialLocation: '/absence?section=company-status&menu=management',
    routes: [
      GoRoute(
        name: AppRouteName.absence,
        path: '/absence',
        builder: (_, _) => const Scaffold(
          body: SingleChildScrollView(
            child: ApprovalMonthlyAttendanceSection(accounts: _accounts),
          ),
        ),
      ),
      GoRoute(
        name: AppRouteName.admin,
        path: '/admin',
        builder: (_, _) => const Scaffold(body: Text('관리자 근태 관리')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(
          _attendanceApi(
            requests,
            calendarEvents: calendarEvents,
            failRequests: failRequests,
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('필터·PDF 버튼을 표시하고 퇴사자는 기록부에서 제외한다', (tester) async {
    await _pump(tester, []);

    expect(
      find.byKey(const ValueKey('monthly-attendance-year')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('monthly-attendance-month')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('monthly-attendance-group')),
      findsOneWidget,
    );
    expect(find.text('PDF로 출력'), findsOneWidget);
    final pdfRight = tester
        .getRect(find.byKey(const ValueKey('monthly-attendance-pdf')))
        .right;
    final groupRight = tester
        .getRect(find.byKey(const ValueKey('monthly-attendance-group')))
        .right;
    final sectionRight = tester
        .getRect(find.byType(ApprovalMonthlyAttendanceSection))
        .right;
    expect(pdfRight, greaterThan(groupRight + 100));
    expect(sectionRight - pdfRight, lessThan(80));
    expect(find.textContaining('근태관리 기록부-근무시간'), findsOneWidget);
    expect(find.textContaining('근태관리 기록부-근무형태별'), findsOneWidget);
    expect(find.text('대표직원'), findsNWidgets(2));
    expect(find.text('현장직원'), findsNWidgets(2));
    expect(find.text('퇴사직원'), findsNothing);
  });

  testWidgets('모바일 너비에서도 필터 줄이 넘치지 않고 PDF 버튼은 오른쪽에 있다', (tester) async {
    await _pump(tester, [], size: const Size(375, 900));

    expect(tester.takeException(), isNull);
    final pdfRect = tester.getRect(
      find.byKey(const ValueKey('monthly-attendance-pdf')),
    );
    expect(pdfRect.right, lessThanOrEqualTo(375));
    expect(
      pdfRect.left,
      greaterThan(
        tester
            .getRect(find.byKey(const ValueKey('monthly-attendance-year')))
            .right,
      ),
    );
  });

  test('캘린더 휴가 제목에서 기록부 근태 코드를 만든다', () {
    expect(leaveCodeForCalendarTitle('대표직원 반차', '대표직원'), '반');
    expect(leaveCodeForCalendarTitle('대표직원 연차', '대표직원'), '연');
    expect(leaveCodeForCalendarTitle('대표직원 월차', '대표직원'), '연');
    expect(leaveCodeForCalendarTitle('대표직원 경조 휴가', '대표직원'), '연');
  });

  test('근무시간 표에서 연차는 빈칸 대신 - 로 표시한다', () {
    expect(attendanceHoursCell('연'), '-');
    expect(attendanceHoursCell('반'), '3.5');
    expect(attendanceHoursCell('사'), '7');
    expect(attendanceHoursCell('휴'), '');
    expect(attendanceHoursCell(''), '');
  });

  test('현장직 토요일은 3시간 근무로 계산한다', () {
    expect(attendanceHoursCell('사', shortDay: true), '3');
    expect(attendanceHoursCell('현', shortDay: true), '3');
    expect(attendanceHoursCell('반', shortDay: true), '1.5');
    expect(attendanceHoursCell('연', shortDay: true), '-');
  });

  testWidgets('캘린더에 표시된 연차·반차를 기록부에 반영한다', (tester) async {
    final now = DateTime.now();
    String date(int day) =>
        DateTime(now.year, now.month, day).toIso8601String().substring(0, 10);
    await _pump(
      tester,
      [],
      calendarEvents: [
        {
          'id': 'leave-1',
          'kind': 'leave',
          'authorId': 'ceo',
          'authorName': '대표직원',
          'title': '대표직원 연차',
          'date': date(1),
          'visibleDates': [date(1)],
        },
        {
          'id': 'leave-2',
          'kind': 'leave',
          'authorId': 'field',
          'authorName': '현장직원',
          'title': '현장직원 반차',
          'date': date(1),
          'visibleDates': [date(1)],
        },
        {
          'id': 'event-1',
          'kind': 'schedule',
          'authorId': 'ceo',
          'title': '회의',
          'date': date(1),
        },
      ],
    );

    expect(find.text('연'), findsOneWidget);
    expect(find.text('반'), findsOneWidget);
    expect(find.text('3.5'), findsOneWidget);
    // 캘린더 휴가에서 온 칸은 기록부에서 직접 바꾸지 않는다.
    expect(
      find.byKey(const ValueKey('monthly-attendance-ceo-1')),
      findsNothing,
    );
  });

  testWidgets('현장직은 휴가 기간의 토요일도 기록부에 연차로 반영한다', (tester) async {
    final now = DateTime.now();
    // 금요일과 토요일이 모두 이번 달에 있는 첫 토요일을 고른다.
    var saturday = DateTime(now.year, now.month, 2);
    while (saturday.weekday != DateTime.saturday) {
      saturday = DateTime(saturday.year, saturday.month, saturday.day + 1);
    }
    final friday = DateTime(saturday.year, saturday.month, saturday.day - 1);
    String iso(DateTime date) => date.toIso8601String().substring(0, 10);
    Map<String, dynamic> leave(String id, String name) => {
      'id': 'leave-$id',
      'kind': 'leave',
      'authorId': id,
      'authorName': name,
      'title': '$name 연차',
      'date': iso(friday),
      'endDate': iso(saturday),
      // 서버 visibleDates에는 토요일이 빠져서 내려온다.
      'visibleDates': [iso(friday)],
    };
    await _pump(
      tester,
      [],
      calendarEvents: [leave('field', '현장직원'), leave('ceo', '대표직원')],
    );

    // 현장직원: 금·토 2칸, 대표직원: 금 1칸(토요일은 휴무 유지).
    expect(find.text('연'), findsNWidgets(3));
  });

  testWidgets('기록부·캘린더를 불러오지 못하면 실패(빨간) 스낵바로 알린다', (tester) async {
    await _pump(tester, [], failRequests: true);

    expect(
      find.text('근태관리 기록부를 불러오지 못했습니다.').evaluate().isNotEmpty ||
          find.text('캘린더 휴가 일정을 불러오지 못했습니다.').evaluate().isNotEmpty,
      isTrue,
    );
    // 실패(error) 스낵바만 빨간 느낌표 아이콘을 쓴다. 성공(초록) 체크 아이콘은 없어야 한다.
    expect(find.byIcon(Icons.priority_high_rounded), findsWidgets);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('현장직 토요일 반차는 근무시간 표에 1.5시간으로 표시한다', (tester) async {
    final now = DateTime.now();
    var saturday = DateTime(now.year, now.month, 1);
    while (saturday.weekday != DateTime.saturday) {
      saturday = DateTime(saturday.year, saturday.month, saturday.day + 1);
    }
    final iso = saturday.toIso8601String().substring(0, 10);
    await _pump(
      tester,
      [],
      calendarEvents: [
        {
          'id': 'leave-field-saturday',
          'kind': 'leave',
          'authorId': 'field',
          'authorName': '현장직원',
          'title': '현장직원 반차',
          'date': iso,
          'endDate': iso,
          'visibleDates': [iso],
        },
      ],
    );

    expect(find.text('반'), findsOneWidget);
    expect(find.text('1.5'), findsWidgets);
    expect(find.text('3.5'), findsNothing);
  });

  testWidgets('근태 코드는 드롭다운으로 선택해 서버에 저장한다', (tester) async {
    final requests = <RequestOptions>[];
    await _pump(tester, requests);

    await tester.tap(find.byKey(const ValueKey('monthly-attendance-ceo-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('monthly-attendance-code-dropdown')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('monthly-attendance-code-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('연 (연차)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final put = requests.where((request) => request.method == 'PUT').single;
    expect(put.data, containsPair('employeeId', 'ceo'));
    expect(put.data, containsPair('day', 1));
    expect(put.data, containsPair('code', '연'));
  });

  testWidgets('근태관리로 돌아가기는 관리자 근태 관리 화면으로 이동한다', (tester) async {
    await _pump(tester, []);

    await tester.tap(find.text('근태관리로 돌아가기'));
    await tester.pumpAndSettle();

    expect(find.text('관리자 근태 관리'), findsOneWidget);
  });

  testWidgets('연도는 올해만 선택할 수 있다', (tester) async {
    await _pump(tester, []);

    final yearDropdown = tester.widget<TheWeDropdown<int>>(
      find.byKey(const ValueKey('monthly-attendance-year')),
    );
    expect(yearDropdown.items, [DateTime.now().year]);
  });

  testWidgets('보관하기는 올해 1~12월 기록부를 서버에 보관한다', (tester) async {
    final requests = <RequestOptions>[];
    final now = DateTime.now();
    await _pump(
      tester,
      requests,
      calendarEvents: [
        {
          'id': 'leave-1',
          'kind': 'leave',
          'authorId': 'ceo',
          'authorName': '대표직원',
          'title': '대표직원 반차',
          'visibleDates': ['${now.year}-03-02'],
        },
      ],
    );

    await tester.tap(find.byKey(const ValueKey('monthly-attendance-archive')));
    await tester.pumpAndSettle();
    expect(find.text('${now.year}년 근태관리 기록부를 보관할까요?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '보관하기'));
    await tester.pumpAndSettle();

    final post = requests.singleWhere(
      (request) =>
          request.method == 'POST' && request.path == '/attendance/archives',
    );
    final data = post.data as Map<String, dynamic>;
    expect(data['year'], now.year);
    expect(data['group'], '전체');
    final snapshot = data['snapshot'] as Map<String, dynamic>;
    expect((snapshot['employees'] as List).map((item) => (item as Map)['id']), [
      'ceo',
      'field',
    ]);
    final months = snapshot['months'] as Map<String, dynamic>;
    expect(months.keys, [for (var month = 1; month <= 12; month++) '$month']);
    final march = (months['3'] as Map)['codes'] as Map;
    expect((march['ceo'] as List)[1], '반');
    expect(find.text('${now.year}년 근태관리 기록부를 보관했습니다.'), findsOneWidget);
  });

  testWidgets('보관 목록에서 기록부를 확인하고 삭제한다', (tester) async {
    final requests = <RequestOptions>[];
    await _pump(tester, requests);

    await tester.tap(find.byKey(const ValueKey('monthly-attendance-archives')));
    await tester.pumpAndSettle();
    expect(find.text('2025년 근태관리 기록부'), findsOneWidget);
    expect(find.byTooltip('다운로드'), findsOneWidget);

    await tester.tap(find.byTooltip('확인'));
    await tester.pumpAndSettle();
    expect(find.text('2025년 근태관리 기록부 (전체)'), findsOneWidget);
    expect(find.text('보관직원'), findsNWidgets(2));
    expect(find.text('12월 근태관리 기록부-근무형태별'), findsOneWidget);
    expect(find.text('반'), findsOneWidget);

    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('보관된 기록부를 삭제할까요?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();

    expect(
      requests.where(
        (request) =>
            request.method == 'DELETE' &&
            request.path == '/attendance/archives/7',
      ),
      hasLength(1),
    );
  });
}
