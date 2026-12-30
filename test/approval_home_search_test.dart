import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/home/approval_home_page.dart';
import 'package:the_we_system/features/approval/presentation/pages/home/approval_home_processing.dart';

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

ApprovalDocument _document(
  String id,
  String title,
  String drafter, {
  String status = '결재대기',
}) => ApprovalDocument(
  id: id,
  title: title,
  drafter: drafter,
  department: '기술부',
  form: '휴가신청서',
  status: status,
  draftedAt: '2026-12-0$id',
  dueDate: '2026-12-31',
  progress: 100,
  steps: const [],
  references: const [],
  viewers: const [],
  receivers: const [],
  histories: const [],
  attachments: const [],
);

Future<void> _pumpHome(
  WidgetTester tester,
  Size size, {
  List<ApprovalDocument> documents = const [],
}) async {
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
    documents: documents,
    restrictedDocumentIds: const {'3'},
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

  testWidgets('검색어를 입력하면 볼 수 있는 문서만 검색 결과에 표시한다', (tester) async {
    await _pumpHome(
      tester,
      const Size(390, 844),
      documents: [
        _document('1', '연말 연차 신청', '김직원'),
        _document('2', '출장 보고', '김직원'),
        _document('3', '비공개 연차 신청', '박직원'),
        _document('4', '지난 연차 신청', '김직원', status: '완료'),
      ],
    );
    expect(find.text('검색 결과'), findsNothing);

    await tester.enterText(find.byType(EditableText).first, '연차');
    await tester.pumpAndSettle();

    expect(find.text('검색 결과'), findsOneWidget);
    final results = find.ancestor(
      of: find.text('검색 결과'),
      matching: find.byType(ApprovalProcessingSection),
    );
    List<String> titles() => tester
        .widget<ApprovalProcessingSection>(results)
        .documents
        .map((document) => document.title)
        .toList();
    expect(titles(), ['연말 연차 신청']);

    await tester.enterText(find.byType(EditableText).first, '');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과'), findsNothing);
  });
}
