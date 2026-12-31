import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_people_organization.dart';

const _account = EmployeeAccount(
  id: 'employee-test',
  password: '',
  name: '테스트 직원',
  department: '테스트부서',
  position: '사원',
  hireDate: '2020-01-01',
  annualLeaveDays: 20,
  monthlyLeaveDays: 6,
  leaveBalanceAdjustment: 2,
);

EmployeeAccount _directoryAccount({
  required String id,
  required String name,
  required String department,
  required String position,
}) => EmployeeAccount(
  id: id,
  password: '',
  name: name,
  department: department,
  position: position,
);

void main() {
  test('올해 신청한 내년 휴가는 올해 잔여에서 차감한다', () {
    final year = DateTime.now().year;
    LeaveRequest leave(String id, {int? leaveYear}) => LeaveRequest(
      id: id,
      userId: 'employee-test',
      type: '연차',
      startDate: '${year + 1}-01-04',
      endDate: '${year + 1}-01-04',
      days: 1,
      reason: '테스트',
      leaveYear: leaveYear,
    );

    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      leaveRequests: [leave('this-year', leaveYear: year)],
    );
    expect(state.pendingAnnualLeaveFor('employee-test'), 1);

    final nextYear = state.copyWith(leaveRequests: [leave('no-year')]);
    expect(nextYear.pendingAnnualLeaveFor('employee-test'), 0);
  });

  test('시스템 관리자는 휴가 관리 대상에서 제외하되 처리 권한은 유지한다', () {
    const admin = EmployeeAccount(
      id: 'admin',
      password: '',
      name: '시스템 관리자',
      department: '시스템관리',
      position: '관리자',
      hireDate: '2020-01-01',
      isAdmin: true,
    );
    const request = LeaveRequest(
      id: 'leave-for-admin',
      userId: 'admin',
      type: '연차',
      startDate: '2026-10-01',
      endDate: '2026-10-01',
      days: 1,
      reason: '개인 일정',
      status: '승인대기',
    );
    final state = signedOutApprovalState.copyWith(
      currentUser: admin,
      leaveRequests: const [request],
    );

    expect(state.leaveManagementAccounts, isNot(contains(admin)));
    expect(state.canActOnLeave(request), isTrue);
  });

  test('휴가 결재 문서는 실제 휴가 신청 ID로 처리한다', () {
    const request = LeaveRequest(
      id: 'LEAVE-261025-ABC123',
      userId: 'employee-test',
      type: '휴가',
      startDate: '2026-10-25',
      endDate: '2026-10-30',
      days: 5,
      reason: '개인 일정',
      status: '승인대기',
    );
    const document = ApprovalDocument(
      id: 'LEAVE-DOC-LEAVE-261025-ABC123',
      documentNo: 'LEAVE-261025-ABC123',
      title: '휴가 신청',
      drafter: '테스트 직원',
      department: '테스트부서',
      form: '휴가 신청서',
      status: '결재대기',
      draftedAt: '2026-10-25',
      dueDate: '2026-10-25',
      progress: 50,
    );
    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      currentUser: const EmployeeAccount(
        id: 'admin',
        password: '',
        name: '시스템 관리자',
        department: '시스템관리',
        position: '관리자',
        isAdmin: true,
      ),
      leaveRequests: const [request],
      documents: const [document],
      adminMode: true,
    );

    expect(state.pendingLeaveRequests.single.id, request.id);
  });

  test('1년 미만 직원은 연차 없이 월차만 집계한다', () {
    final now = DateTime.now();
    final account = EmployeeAccount(
      id: 'new-employee',
      password: '',
      name: '신입 직원',
      department: '관리부',
      position: '사원',
      hireDate: '${now.year}-01-01',
    );
    final state = signedOutApprovalState.copyWith(
      accounts: [account],
      annualLeaveByYear: const {1: 15},
      monthlyLeavePerMonth: 1,
    );

    expect(state.isUnderOneYear(account), isTrue);
    expect(state.annualLeaveDaysFor(account), 0);
    expect(state.totalAnnualLeaveFor(account), now.month - 1);
    expect(state.servicePeriodLabelFor(account), '0년 ${now.month - 1}개월차');
  });

  test('중간 입사자는 한 달 만근 후 그 다음 달에 월차를 받는다', () {
    final now = DateTime.now();
    final hireDate = DateTime(now.year, now.month - 1, 25);
    final account = EmployeeAccount(
      id: 'mid-month-employee',
      password: '',
      name: '중간 입사 직원',
      department: '관리부',
      position: '사원',
      hireDate:
          '${hireDate.year}-${hireDate.month.toString().padLeft(2, '0')}-${hireDate.day.toString().padLeft(2, '0')}',
    );
    final state = signedOutApprovalState.copyWith(
      accounts: [account],
      monthlyLeavePerMonth: 1,
    );

    expect(state.totalCompletedServiceMonthsFor(account), 1);
    expect(state.monthlyLeaveDaysFor(account), 0);
  });

  test('월차는 새해에 0으로 초기화되고 해당 연도에 다시 누적된다', () {
    final now = DateTime.now();
    final account = EmployeeAccount(
      id: 'year-reset-employee',
      password: '',
      name: '월차 초기화 직원',
      department: '관리부',
      position: '사원',
      hireDate: '${now.year - 1}-10-12',
    );
    final state = signedOutApprovalState.copyWith(
      accounts: [account],
      monthlyLeavePerMonth: 1,
    );

    final expected = now.month - 1;
    expect(state.accruedMonthlyLeaveFor(account), expected);
    expect(state.monthlyLeaveDaysFor(account), expected);
  });

  test('근속 3개월 직원은 낮게 저장된 월차보다 발생 월차를 우선한다', () {
    final now = DateTime.now();
    // 실행일에 흔들리지 않도록 1일 입사로 고정
    final hireDate = DateTime(now.year, now.month - 3);
    final account = EmployeeAccount(
      id: 'three-month-employee',
      password: '',
      name: '3개월 직원',
      department: '관리부',
      position: '사원',
      hireDate:
          '${hireDate.year}-${hireDate.month.toString().padLeft(2, '0')}-${hireDate.day.toString().padLeft(2, '0')}',
      monthlyLeaveDays: 2,
    );
    final state = signedOutApprovalState.copyWith(
      accounts: [account],
      monthlyLeavePerMonth: 1,
    );

    expect(state.totalCompletedServiceMonthsFor(account), 3);
    // 월차는 매년 1월에 초기화
    final accrued = hireDate.year < now.year ? now.month - 1 : 3;
    expect(state.monthlyLeaveDaysFor(account), accrued);
  });

  test('근속기간은 년과 개월을 함께 표시한다', () {
    final now = DateTime.now();
    final hireDate = DateTime(now.year - 2, now.month - 3, now.day);
    final account = EmployeeAccount(
      id: 'experienced-employee',
      password: '',
      name: '경력 직원',
      department: '관리부',
      position: '대리',
      hireDate:
          '${hireDate.year}-'
          '${hireDate.month.toString().padLeft(2, '0')}-'
          '${hireDate.day.toString().padLeft(2, '0')}',
    );
    final state = signedOutApprovalState.copyWith(accounts: [account]);

    expect(state.servicePeriodLabelFor(account), '2년 3개월차');
  });

  test('새해에는 전년도 사용 연차를 차감하지 않는다', () {
    final year = DateTime.now().year;
    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      annualLeaveByYear: const {1: 15, 5: 18},
      leaveRequests: [
        LeaveRequest(
          id: 'last-year-approved',
          userId: _account.id,
          type: '연차',
          startDate: '${year - 1}-12-31',
          endDate: '${year - 1}-12-31',
          days: 5,
          reason: '전년도 사용',
          status: '승인완료',
        ),
        LeaveRequest(
          id: 'this-year-approved',
          userId: _account.id,
          type: '연차',
          startDate: '$year-01-01',
          endDate: '$year-01-01',
          days: 1,
          reason: '금년도 사용',
          status: '승인완료',
        ),
      ],
    );

    expect(state.usedAnnualLeaveFor(_account.id), 1);
    expect(state.remainingAnnualLeaveFor(_account), 17);
  });

  test('잔여 연차는 근속연수 설정값에서 승인·대기 휴가만 차감한다', () {
    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      annualLeaveByYear: const {1: 15, 5: 18},
      leaveRequests: const [
        LeaveRequest(
          id: 'approved-leave',
          userId: 'employee-test',
          type: '연차',
          startDate: '2026-01-02',
          endDate: '2026-01-02',
          days: 3.5,
          reason: '테스트',
          status: '승인완료',
        ),
        LeaveRequest(
          id: 'pending-leave',
          userId: 'employee-test',
          type: '연차',
          startDate: '2026-02-02',
          endDate: '2026-02-02',
          days: 1.5,
          reason: '테스트',
        ),
      ],
    );

    expect(state.annualLeaveDaysFor(_account), 18);
    // 적용 연도가 없는 저장값은 직접 입력으로 보지 않는다.
    expect(state.monthlyLeaveDaysFor(_account), DateTime.now().month - 1);
    expect(state.remainingAnnualLeaveFor(_account), 13);

    final manual = _account.copyWith(
      annualLeaveYear: DateTime.now().year,
      monthlyLeaveYear: DateTime.now().year,
    );
    expect(state.annualLeaveDaysFor(manual), 20);
    expect(state.monthlyLeaveDaysFor(manual), 6);
    expect(state.totalAnnualLeaveFor(manual), 26);

    final lastYear = _account.copyWith(
      annualLeaveYear: DateTime.now().year - 1,
      monthlyLeaveYear: DateTime.now().year - 1,
    );
    expect(state.totalAnnualLeaveFor(lastYear), 18);
  });

  testWidgets('직원 수정 화면에서 연차·월차를 직접 입력하면 잔여가 다시 계산된다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      annualLeaveByYear: const {1: 15, 5: 18},
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: AdminEmployeeManagement(state: state)),
        ),
      ),
    );
    await tester.tap(find.byTooltip('계정 수정'));
    await tester.pumpAndSettle();

    final annual = find.byKey(const ValueKey('employee-leave-field-연차 개수'));
    final monthly = find.byKey(const ValueKey('employee-leave-field-월차 개수'));
    final remaining = find.byKey(const ValueKey('employee-leave-field-잔여 개수'));
    await tester.enterText(annual, '21');
    await tester.enterText(monthly, '2.5');
    await tester.pump();
    expect(tester.widget<TextField>(remaining).controller?.text, '23.5');

    await tester.enterText(annual, '');
    await tester.pump();
    expect(tester.widget<TextField>(remaining).controller?.text, '20.5');
  });

  testWidgets('직원 수정 화면에서 아이디와 입사일·휴가 개수를 편집한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = signedOutApprovalState.copyWith(
      accounts: const [_account],
      annualLeaveByYear: const {1: 15, 5: 18},
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 1320,
                child: SingleChildScrollView(
                  child: AdminEmployeeManagement(state: state),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final editButton = find.byTooltip('계정 수정');
    expect(tester.getRect(editButton).right, lessThanOrEqualTo(1440));
    await tester.tap(editButton);
    await tester.pumpAndSettle();

    final idField = tester.widget<TextField>(
      find.byKey(const ValueKey('employee-id-edit-field')),
    );
    expect(idField.controller?.text, 'employee-test');
    expect(find.text('이메일'), findsNothing);
    expect(find.widgetWithText(TextField, '입사일'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('employee-leave-field-연차 개수')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('employee-leave-field-월차 개수')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('employee-leave-field-잔여 개수')),
      findsOneWidget,
    );

    final annualField = tester.widget<TextField>(
      find.byKey(const ValueKey('employee-leave-field-연차 개수')),
    );
    final monthlyField = tester.widget<TextField>(
      find.byKey(const ValueKey('employee-leave-field-월차 개수')),
    );
    final remainingField = tester.widget<TextField>(
      find.byKey(const ValueKey('employee-leave-field-잔여 개수')),
    );
    expect(annualField.controller?.text, '18');
    expect(annualField.readOnly, isFalse);
    expect(monthlyField.controller?.text, '${DateTime.now().month - 1}');
    expect(remainingField.controller?.text, '18');
    expect(remainingField.readOnly, isTrue);

    final now = DateTime.now();
    final fiveYearsAgo = DateTime(now.year - 5, now.month, now.day);
    final numericHireDate =
        '${fiveYearsAgo.year}'
        '${fiveYearsAgo.month.toString().padLeft(2, '0')}'
        '${fiveYearsAgo.day.toString().padLeft(2, '0')}';
    final formattedHireDate =
        '${fiveYearsAgo.year}-'
        '${fiveYearsAgo.month.toString().padLeft(2, '0')}-'
        '${fiveYearsAgo.day.toString().padLeft(2, '0')}';
    final hireDateField = tester.widget<TextField>(
      find.byKey(const ValueKey('employee-hire-date-field')),
    );
    expect(hireDateField.readOnly, isFalse);
    expect(hireDateField.keyboardType, TextInputType.number);
    await tester.enterText(
      find.byKey(const ValueKey('employee-hire-date-field')),
      numericHireDate,
    );
    await tester.pump();

    expect(hireDateField.controller?.text, formattedHireDate);
    expect(annualField.controller?.text, '18');
    expect(monthlyField.controller?.text, '0');
    expect(remainingField.controller?.text, '18');
    expect(find.textContaining('근속 5년'), findsOneWidget);
  });

  testWidgets('사원관리 필터는 전체 직급순·부서별·이름순으로 표시한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = signedOutApprovalState.copyWith(
      organizationDepartments: const ['대표이사', '관리부', '경리부'],
      accounts: [
        _directoryAccount(
          id: 'staff',
          name: '가사원',
          department: '대표이사',
          position: '사원',
        ),
        _directoryAccount(
          id: 'director',
          name: '나이사',
          department: '경리부',
          position: '이사',
        ),
        _directoryAccount(
          id: 'manager',
          name: '다부장',
          department: '관리부',
          position: '부장',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminEmployeeManagement(state: state),
            ),
          ),
        ),
      ),
    );

    double rowTop(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('employee-row-$id'))).dy;
    expect(rowTop('director'), lessThan(rowTop('manager')));
    expect(rowTop('manager'), lessThan(rowTop('staff')));

    await tester.tap(find.byKey(const ValueKey('employee-filter-department')));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownMenu<String>), findsOneWidget);
    expect(find.byKey(const ValueKey('employee-row-staff')), findsOneWidget);
    expect(find.byKey(const ValueKey('employee-row-director')), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('employee-filter-count')))
          .data,
      '1명',
    );

    await tester.tap(find.byKey(const ValueKey('employee-department-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('경리부').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('employee-row-director')), findsOneWidget);
    expect(find.byKey(const ValueKey('employee-row-staff')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('employee-filter-name')));
    await tester.pumpAndSettle();
    expect(rowTop('staff'), lessThan(rowTop('director')));
    expect(rowTop('director'), lessThan(rowTop('manager')));

    await tester.enterText(
      find.byKey(const ValueKey('employee-name-filter')),
      '다',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('employee-row-manager')), findsOneWidget);
    expect(find.byKey(const ValueKey('employee-row-staff')), findsNothing);
    expect(find.byKey(const ValueKey('employee-row-director')), findsNothing);
  });

  testWidgets('1년 미만 직원 수정 화면에는 연차 입력란을 표시하지 않는다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final account = _account.copyWith(hireDate: '${DateTime.now().year}-01-01');
    final state = signedOutApprovalState.copyWith(accounts: [account]);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: AdminEmployeeManagement(state: state)),
        ),
      ),
    );

    await tester.tap(find.byTooltip('계정 수정'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('employee-leave-field-연차 개수')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('employee-leave-field-월차 개수')),
      findsOneWidget,
    );
  });

  testWidgets('전체 직원 표 위에서 마우스 휠로 세로 스크롤한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final accounts = [
      for (var index = 0; index < 20; index++)
        _directoryAccount(
          id: 'scroll-staff-$index',
          name: '직원 $index',
          department: '관리부',
          position: '사원',
        ),
    ];
    final state = signedOutApprovalState.copyWith(
      organizationDepartments: const ['관리부'],
      accounts: accounts,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: AdminEmployeeManagement(
                state: state,
                scrollController: controller,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.position.maxScrollExtent, greaterThan(0));

    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(
          find.byKey(const ValueKey('employee-row-scroll-staff-0')),
        ),
        scrollDelta: const Offset(0, 280),
      ),
    );
    await tester.pump();

    expect(controller.offset, greaterThan(0));
  });
}
