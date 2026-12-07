import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

Dio _attendanceApi(List<RequestOptions> requests) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        handler.resolve(
          Response(requestOptions: options, data: {'records': []}),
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
      overrides: [dioProvider.overrideWithValue(_attendanceApi(requests))],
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
}
