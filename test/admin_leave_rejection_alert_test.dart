import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/features/approval/data/datasources/the_we_api_service.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_dashboard_access.dart';

class _AlertTestController extends ApprovalDashboardController {
  _AlertTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

class _AlertApiService extends TheWeApiService {
  _AlertApiService() : super(Dio(), AuthTokenStore());

  final List<String> acknowledged = [];
  Object? error;

  @override
  Future<void> acknowledgeLeaveRejection(String id) async {
    if (error != null) throw error!;
    acknowledged.add(id);
  }
}

const _representative = EmployeeAccount(
  id: 'we8104',
  password: '',
  name: '조상훈',
  department: '대표이사',
  position: '대표이사',
);

const _employee = EmployeeAccount(
  id: 'employee',
  password: '',
  name: '조세훈',
  department: '연구소',
  position: '연구원',
);

const _rejected = LeaveRequest(
  id: 'LEV-REJECTED',
  userId: 'employee',
  type: '연차',
  startDate: '2026-12-15',
  endDate: '2026-12-15',
  days: 1,
  reason: '개인 일정',
  status: '반려',
  rejectionReason: '테스트 결재',
  approvalLine: [
    LeaveApprovalStep(
      userId: 'we8104',
      name: '조상훈',
      department: '대표이사',
      position: '대표이사',
      status: '대기',
    ),
  ],
);

ApprovalDashboardState _state({Set<String> acknowledged = const {}}) =>
    signedOutApprovalState.copyWith(
      currentUser: _representative,
      accounts: const [_representative, _employee],
      leaveRequests: const [_rejected],
      acknowledgedLeaveRejectionIds: acknowledged,
    );

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _AlertApiService api,
  ApprovalDashboardState state,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 1100);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final container = ProviderContainer(
    overrides: [
      theWeApiServiceProvider.overrideWithValue(api),
      approvalDashboardControllerProvider.overrideWith(
        () => _AlertTestController(state),
      ),
    ],
  );
  addTearDown(container.dispose);
  await container.read(approvalDashboardControllerProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Consumer(
              builder: (context, ref, _) => AdminDashboard(
                state: ref
                    .watch(approvalDashboardControllerProvider)
                    .requireValue,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

final _ackButton = find.byKey(
  const ValueKey('acknowledge-rejected-leave-LEV-REJECTED'),
);

void main() {
  testWidgets('최종 결재자는 휴가 반려 알림을 확인해 닫을 수 있다', (tester) async {
    final api = _AlertApiService();
    await _pump(tester, api, _state());

    expect(find.text('휴가 반려 알림'), findsOneWidget);
    expect(find.text('조세훈: 테스트 결재'), findsOneWidget);

    await tester.tap(_ackButton);
    await tester.pumpAndSettle();

    expect(api.acknowledged, ['LEV-REJECTED']);
    expect(find.text('휴가 반려 알림'), findsNothing);
  });

  testWidgets('서버 저장에 실패하면 반려 알림을 그대로 둔다', (tester) async {
    final api = _AlertApiService()..error = const ApiException('네트워크 오류');
    final container = await _pump(tester, api, _state());

    await tester.tap(_ackButton);
    await tester.pumpAndSettle();

    expect(find.text('휴가 반려 알림'), findsOneWidget);
    expect(container.read(approvalOperationErrorProvider), isNotNull);
  });

  testWidgets('이미 확인한 반려 알림은 다시 표시하지 않는다', (tester) async {
    await _pump(
      tester,
      _AlertApiService(),
      _state(acknowledged: {'LEV-REJECTED'}),
    );

    expect(find.text('휴가 반려 알림'), findsNothing);
  });

  test('bootstrap 응답의 확인 목록을 읽는다', () {
    expect(
      _state(
        acknowledged: {'LEV-REJECTED'},
      ).rejectedLeavesForCurrentFinalApprover,
      isEmpty,
    );
    expect(_state().rejectedLeavesForCurrentFinalApprover, [_rejected]);
  });
}
