import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/data/datasources/the_we_api_service.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_auth_gate.dart';

class _OtpApiService extends TheWeApiService {
  _OtpApiService() : super(Dio(), AuthTokenStore());

  @override
  Future<bool> verifyAdminOtp(String otp) async => otp == '123456';
}

class _RestoreTestController extends ApprovalDashboardController {
  _RestoreTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;

  @override
  Future<void> reloadRemoteState({bool? adminMode}) async {}
}

const _admin = EmployeeAccount(
  id: 'admin',
  password: '',
  name: '슈퍼어드민',
  department: '관리부',
  position: '관리자',
  isAdmin: true,
);

Future<void> _pump(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 1000);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final state = signedOutApprovalState.copyWith(
    currentUser: _admin,
    accounts: const [_admin],
  );
  final router = GoRouter(
    // 근태현황(관리) 화면에서 새로고침한 상황.
    initialLocation: AppRoutePath.absence,
    routes: [
      GoRoute(
        name: AppRouteName.home,
        path: AppRoutePath.home,
        builder: (_, _) =>
            const ApprovalAuthGate(child: Scaffold(body: Text('홈 화면'))),
      ),
      GoRoute(
        name: AppRouteName.absence,
        path: AppRoutePath.absence,
        builder: (_, _) => ApprovalAuthGate(
          child: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                final adminMode =
                    ref
                        .watch(approvalDashboardControllerProvider)
                        .asData
                        ?.value
                        .isAdminMode ==
                    true;
                return Text(adminMode ? '관리자 근태현황' : '일반 근태현황');
              },
            ),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        theWeApiServiceProvider.overrideWithValue(_OtpApiService()),
        approvalDashboardControllerProvider.overrideWith(
          () => _RestoreTestController(state),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(resetAdminRestoreCheckForTesting);

  testWidgets('관리자 모드에서 새로고침하면 현재 페이지에서 바로 OTP를 요청하고, 인증하면 그 페이지에 머문다', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'admin_mode_restore_user_id': 'admin',
    });
    await _pump(tester);

    expect(find.text('관리자 인증이 필요합니다'), findsOneWidget);
    expect(find.text('일반 근태현황'), findsNothing);

    await tester.tap(find.text('OTP 인증'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.widgetWithText(FilledButton, '인증').last);
    await tester.pumpAndSettle();

    expect(find.text('관리자 인증이 필요합니다'), findsNothing);
    expect(find.text('관리자 근태현황'), findsOneWidget);
  });

  testWidgets('일반 화면으로 돌아가기를 누르면 복원 의도를 지우고 홈에서 다시 묻지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({
      'admin_mode_restore_user_id': 'admin',
    });
    await _pump(tester);

    await tester.tap(find.text('일반 화면으로 돌아가기'));
    await tester.pumpAndSettle();

    expect(find.text('관리자 인증이 필요합니다'), findsNothing);
    expect(find.text('홈 화면'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('admin_mode_restore_user_id'), isNull);
  });

  testWidgets('관리자 모드로 쓰던 기록이 없으면 OTP 없이 일반 화면을 보여준다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester);

    expect(find.text('관리자 인증이 필요합니다'), findsNothing);
    expect(find.text('일반 근태현황'), findsOneWidget);
  });
}
