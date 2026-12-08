import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/data/datasources/the_we_api_service.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_step.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/approval/approval_draft_page.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_dialogs.dart';

class _DecisionTestController extends ApprovalDashboardController {
  _DecisionTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

class _DecisionApiService extends TheWeApiService {
  _DecisionApiService() : super(Dio(), AuthTokenStore());

  Object? actionError;
  Object? bootstrapError;
  Completer<RemoteBootstrapData>? bootstrapCompleter;
  Completer<ApprovalDocument>? submitCompleter;
  int leaveActions = 0;
  int documentActions = 0;
  int bootstrapRequests = 0;
  int createdDrafts = 0;
  int submittedDocuments = 0;

  @override
  Future<void> actOnLeave(
    String id, {
    required bool approve,
    String rejectionReason = '',
  }) async {
    leaveActions++;
    if (actionError != null) throw actionError!;
  }

  @override
  Future<ApprovalDocument> actOnDocument(
    String id, {
    required bool approve,
    required String rejectionReason,
  }) async {
    documentActions++;
    if (actionError != null) throw actionError!;
    return _pendingDocument.copyWith(
      id: id,
      status: approve ? '결재완료' : '반려',
    );
  }

  @override
  Future<RemoteBootstrapData> fetchBootstrap() async {
    bootstrapRequests++;
    if (bootstrapError != null) throw bootstrapError!;
    final completer = bootstrapCompleter;
    if (completer != null) return completer.future;
    throw const ApiException('테스트에서 사용하지 않는 응답입니다.');
  }

  @override
  Future<ApprovalDocument> createDraft({
    required ApprovalRequestDraft draft,
    List<Map<String, dynamic>>? steps,
  }) async {
    createdDrafts++;
    return _pendingDocument.copyWith(
      id: 'DRAFT-$createdDrafts',
      status: '작성중',
      form: _template.name,
    );
  }

  @override
  Future<ApprovalDocument> submitDocument(String id) async {
    submittedDocuments++;
    final completer = submitCompleter;
    if (completer != null) return completer.future;
    return _pendingDocument.copyWith(id: 'APR-SUBMITTED', form: _template.name);
  }
}

const _drafter = EmployeeAccount(
  id: 'drafter',
  password: '',
  name: '기안자',
  department: '기술부',
  position: '대리',
);

const _approver = EmployeeAccount(
  id: 'approver',
  password: '',
  name: '결재자',
  department: '기술부',
  position: '부장',
);

const _template = ApprovalFormTemplate(
  id: 'decision-form',
  category: '지원',
  name: '결재 처리 테스트 양식',
  description: '테스트 양식',
  defaultTitle: '테스트 기안',
  defaultContent: '테스트 내용',
  receivers: [],
  references: [],
  viewers: [],
  publicReceivers: [],
  cooperationDepartment: '',
  agreement: '',
  approvalLines: [
    ApprovalLinePreset(
      id: 'approver-line',
      name: '부장 결재라인',
      userIds: ['approver'],
    ),
  ],
);

const _pendingDocument = ApprovalDocument(
  id: 'APR-1',
  title: '결재할 문서',
  drafter: '기안자',
  department: '기술부',
  form: '업무기안',
  status: '결재대기',
  draftedAt: '2026-12-01',
  dueDate: '2026-12-03',
  progress: 50,
  steps: [
    ApprovalStep(name: '기안자', department: '기술부', role: '대리', status: '완료'),
    ApprovalStep(name: '결재자', department: '기술부', role: '부장', status: '진행중'),
  ],
);

ApprovalDashboardState _state({EmployeeAccount user = _approver}) =>
    signedOutApprovalState.copyWith(
      currentUser: user,
      accounts: const [_drafter, _approver],
      formTemplates: const [_template],
      documents: const [_pendingDocument],
      enabledAppIds: const {'approval'},
    );

ProviderContainer _container(_DecisionApiService api) {
  final container = ProviderContainer(
    overrides: [
      theWeApiServiceProvider.overrideWithValue(api),
      approvalDashboardControllerProvider.overrideWith(
        () => _DecisionTestController(_state()),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _pumpDialog(
  WidgetTester tester, {
  required String action,
  required Future<void> Function(String reason) onConfirm,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showApprovalDecisionDialog(
              context,
              document: _pendingDocument,
              action: action,
              onConfirm: onConfirm,
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

void main() {
  group('승인·반려 확인 모달', () {
    testWidgets('반려 사유가 없으면 모달 안에 안내하고 요청하지 않는다', (tester) async {
      var confirmed = 0;
      await _pumpDialog(
        tester,
        action: '반려',
        onConfirm: (_) async => confirmed++,
      );

      await tester.tap(find.widgetWithText(FilledButton, '반려'));
      await tester.pumpAndSettle();

      expect(confirmed, 0);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ApprovalDecisionDialog),
          matching: find.text('반려 사유를 입력해 주세요.'),
        ),
        // 입력창 힌트와 모달 안 오류 문구.
        findsNWidgets(2),
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await tester.enterText(find.byType(TextField), '금액 확인 필요');
      await tester.pump();
      expect(find.byIcon(Icons.error_outline), findsNothing);
    });

    testWidgets('처리 중에는 버튼을 잠가 결재를 한 번만 요청하고 완료 후 닫는다', (tester) async {
      final completer = Completer<void>();
      var confirmed = 0;
      await _pumpDialog(
        tester,
        action: '승인',
        onConfirm: (_) {
          confirmed++;
          return completer.future;
        },
      );

      await tester.tap(find.widgetWithText(FilledButton, '승인'));
      await tester.pump();

      expect(confirmed, 1);
      expect(find.widgetWithText(FilledButton, '처리 중...'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '처리 중...'),
      );
      expect(button.onPressed, isNull);

      await tester.tap(find.widgetWithText(FilledButton, '처리 중...'));
      await tester.pump();
      expect(confirmed, 1);
      expect(find.byType(ApprovalDecisionDialog), findsOneWidget);

      completer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ApprovalDecisionDialog), findsNothing);
    });
  });

  group('결재 처리 후 상태 갱신', () {
    testWidgets('휴가 결재 성공 후 재조회가 실패해도 오류를 띄우지 않는다', (tester) async {
      final api = _DecisionApiService()
        ..bootstrapError = const ApiException('재조회 실패');
      final container = _container(api);
      await container.read(approvalDashboardControllerProvider.future);

      final ok = await container
          .read(approvalDashboardControllerProvider.notifier)
          .approveDocument('LEAVE-1', action: '승인', rejectionReason: '');

      expect(ok, isTrue);
      expect(api.leaveActions, 1);
      expect(api.bootstrapRequests, 1);
      expect(container.read(approvalOperationErrorProvider), isNull);
    });

    testWidgets('휴가 결재 후 재조회가 늦어도 제한 시간 안에 처리 완료를 돌려준다', (tester) async {
      final api = _DecisionApiService()
        ..bootstrapCompleter = Completer<RemoteBootstrapData>();
      final container = _container(api);
      await container.read(approvalDashboardControllerProvider.future);

      bool? result;
      unawaited(
        container
            .read(approvalDashboardControllerProvider.notifier)
            .approveDocument('LEAVE-1', action: '반려', rejectionReason: '일정 조정')
            .then((value) => result = value),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(result, isNull);

      await tester.pump(approvalPostActionRefreshTimeout);
      expect(result, isTrue);
      expect(container.read(approvalOperationErrorProvider), isNull);
    });

    testWidgets('주기 갱신과 결재 후 갱신이 겹치면 한 번만 조회한다', (tester) async {
      final api = _DecisionApiService()
        ..bootstrapCompleter = Completer<RemoteBootstrapData>();
      final container = _container(api);
      await container.read(approvalDashboardControllerProvider.future);
      final controller = container.read(
        approvalDashboardControllerProvider.notifier,
      );

      unawaited(controller.refreshInBackground());
      unawaited(controller.refreshInBackground());
      await tester.pump();

      expect(api.bootstrapRequests, 1);
    });

    testWidgets('결재 처리 API가 실패하면 실패를 알린다', (tester) async {
      final api = _DecisionApiService()
        ..actionError = const ApiException('이미 처리된 결재입니다.');
      final container = _container(api);
      await container.read(approvalDashboardControllerProvider.future);

      final ok = await container
          .read(approvalDashboardControllerProvider.notifier)
          .approveDocument('APR-1', action: '승인', rejectionReason: '');

      expect(ok, isFalse);
      expect(api.documentActions, 1);
      expect(container.read(approvalOperationErrorProvider), '이미 처리된 결재입니다.');
    });

    testWidgets('일반 문서 결재 성공은 전체 재조회 없이 응답 문서로 갱신한다', (tester) async {
      final api = _DecisionApiService();
      final container = _container(api);
      await container.read(approvalDashboardControllerProvider.future);

      final ok = await container
          .read(approvalDashboardControllerProvider.notifier)
          .approveDocument('APR-1', action: '승인', rejectionReason: '');

      expect(ok, isTrue);
      expect(api.bootstrapRequests, 0);
      final document = container
          .read(approvalDashboardControllerProvider)
          .requireValue
          .documents
          .single;
      expect(document.status, '결재완료');
    });
  });

  group('결재요청', () {
    testWidgets('결재요청 처리 중에는 버튼을 잠가 한 번만 상신하고 완료 후 문서로 이동한다', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1100);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final api = _DecisionApiService()
        ..submitCompleter = Completer<ApprovalDocument>();
      final router = GoRouter(
        initialLocation: '/draft',
        routes: [
          GoRoute(
            path: '/draft',
            builder: (context, state) =>
                const ApprovalDraftPage(selectedFormId: 'decision-form'),
          ),
          GoRoute(
            path: '/documents/:id',
            name: AppRouteName.detail,
            builder: (context, state) =>
                Text('상세 ${state.pathParameters['id']}'),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            theWeApiServiceProvider.overrideWithValue(api),
            approvalDashboardControllerProvider.overrideWith(
              () => _DecisionTestController(_state(user: _drafter)),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, '결재요청'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '결재요청'));
      await tester.pump();
      await tester.pump();

      expect(api.createdDrafts, 1);
      expect(api.submittedDocuments, 1);
      final requesting = find.widgetWithText(TextButton, '결재요청 중...');
      expect(requesting, findsOneWidget);
      expect(tester.widget<TextButton>(requesting).onPressed, isNull);

      await tester.tap(requesting);
      await tester.pump();
      expect(api.createdDrafts, 1);

      api.submitCompleter!.complete(
        _pendingDocument.copyWith(id: 'APR-SUBMITTED', form: _template.name),
      );
      await tester.pumpAndSettle();

      expect(find.text('상세 APR-SUBMITTED'), findsOneWidget);
      expect(api.submittedDocuments, 1);
    });
  });
}
