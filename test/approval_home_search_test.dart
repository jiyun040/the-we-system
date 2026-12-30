import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/home/approval_home_page.dart';

class _HomeTestController extends ApprovalDashboardController {
  _HomeTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

const _account = EmployeeAccount(
  id: 'employee',
  password: '',
  name: '김직원',
  department: '기술부',
  position: '사원',
);

Future<void> _pumpHome(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final router = GoRouter(
    routes: [
      GoRoute(
        name: AppRouteName.home,
        path: AppRoutePath.home,
        builder: (context, state) => const ApprovalHomePage(),
      ),
    ],
  );
  addTearDown(router.dispose);
  final state = signedOutApprovalState.copyWith(
    currentUser: _account,
    accounts: const [_account],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        approvalDashboardControllerProvider.overrideWith(
          () => _HomeTestController(state),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('홈 검색창은 엔터를 눌러도 줄바꿈되지 않는 한 줄 입력이다', (tester) async {
    await _pumpHome(tester, const Size(1280, 900));

    final field = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(field.maxLines, 1);
    expect(field.textInputAction, TextInputAction.search);
  });
}
