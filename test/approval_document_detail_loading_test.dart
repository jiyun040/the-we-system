import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/features/approval/data/datasources/the_we_api_service.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_step.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/approval/approval_detail_page.dart';
import 'package:the_we_system/features/approval/presentation/pages/approval/approval_draft_page.dart';

class _DetailTestController extends ApprovalDashboardController {
  _DetailTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

class _DetailApiService extends TheWeApiService {
  _DetailApiService() : super(Dio(), AuthTokenStore());

  Completer<ApprovalDocument>? detailCompleter;
  Object? detailError;
  int detailRequests = 0;

  @override
  Future<ApprovalDocument> fetchDocument(String id) async {
    detailRequests++;
    if (detailError != null) throw detailError!;
    final completer = detailCompleter;
    if (completer != null) return completer.future;
    return _fullDocument;
  }
}

const _user = EmployeeAccount(
  id: 'drafter',
  password: '',
  name: '기안자',
  department: '기술부',
  position: '대리',
);

const _template = ApprovalFormTemplate(
  id: 'detail-form',
  category: '지원',
  name: '업무기안',
  description: '테스트 양식',
  defaultTitle: '테스트 기안',
  defaultContent: '테스트 내용',
  receivers: [],
  references: [],
  viewers: [],
  publicReceivers: [],
  cooperationDepartment: '',
  agreement: '',
);

const _attachment = ApprovalAttachment(
  name: '견적서.txt',
  mimeType: 'text/plain',
  base64Data: 'aGVsbG8=',
);

const _fullDocument = ApprovalDocument(
  id: 'APR-DETAIL',
  title: '첨부가 있는 문서',
  drafter: '기안자',
  department: '기술부',
  form: '업무기안',
  status: '반려',
  draftedAt: '2026-12-01',
  dueDate: '2026-12-03',
  progress: 50,
  content: '견적 비교 내용',
  updatedAt: '2026-12-01T10:00:00+09:00',
  attachments: [_attachment],
  steps: [
    ApprovalStep(name: '기안자', department: '기술부', role: '대리', status: '완료'),
  ],
);

final _summaryDocument = _fullDocument.copyWith(
  detailOmitted: true,
  attachments: const [
    ApprovalAttachment(
      name: '견적서.txt',
      mimeType: 'text/plain',
      base64Data: '',
      size: 5,
    ),
  ],
);

ApprovalDashboardState _state(List<ApprovalDocument> documents) =>
    signedOutApprovalState.copyWith(
      currentUser: _user,
      accounts: const [_user],
      formTemplates: const [_template],
      documents: documents,
      enabledAppIds: const {'approval'},
    );

Future<void> _pump(
  WidgetTester tester,
  _DetailApiService api,
  Widget home,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 1100);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        theWeApiServiceProvider.overrideWithValue(api),
        approvalDashboardControllerProvider.overrideWith(
          () => _DetailTestController(_state([_summaryDocument])),
        ),
      ],
      child: MaterialApp(home: home),
    ),
  );
}

void main() {
  test('본문 없이 받은 첨부는 서버가 알려준 크기를 쓴다', () {
    expect(_summaryDocument.attachments.single.sizeBytes, 5);
    expect(_attachment.sizeBytes, 5);
  });

  test('목록 재조회 때 수정되지 않은 문서는 받아 둔 상세를 유지한다', () {
    final changed = _summaryDocument.copyWith(
      updatedAt: '2026-12-02T09:00:00+09:00',
    );

    expect(
      keepLoadedDocumentDetails([_summaryDocument], [_fullDocument]).single,
      _fullDocument,
    );
    expect(
      keepLoadedDocumentDetails([changed], [_fullDocument]).single,
      changed,
    );
  });

  testWidgets('상세 화면은 첨부를 받은 뒤 문서를 보여주고 한 번만 조회한다', (tester) async {
    final api = _DetailApiService()
      ..detailCompleter = Completer<ApprovalDocument>();
    await _pump(
      tester,
      api,
      const ApprovalDetailPage(documentId: 'APR-DETAIL'),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('견적서.txt'), findsNothing);
    expect(api.detailRequests, 1);

    api.detailCompleter!.complete(_fullDocument);
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('견적서.txt'), findsWidgets);
    expect(api.detailRequests, 1);
  });

  testWidgets('상세 조회가 실패하면 다시 시도할 수 있다', (tester) async {
    final api = _DetailApiService()
      ..detailError = const ApiException('네트워크 오류');
    await _pump(
      tester,
      api,
      const ApprovalDetailPage(documentId: 'APR-DETAIL'),
    );
    await tester.pumpAndSettle();

    expect(find.text('문서 내용을 불러오지 못했습니다.'), findsOneWidget);

    api.detailError = null;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(api.detailRequests, 2);
    expect(find.textContaining('견적서.txt'), findsWidgets);
  });

  testWidgets('재기안은 원본 제목과 첨부까지 받은 뒤 작성 화면을 채운다', (tester) async {
    final api = _DetailApiService()
      ..detailCompleter = Completer<ApprovalDocument>();
    await _pump(
      tester,
      api,
      const ApprovalDraftPage(reuseDocumentId: 'APR-DETAIL'),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(api.detailRequests, 1);

    api.detailCompleter!.complete(_fullDocument);
    await tester.pumpAndSettle();

    expect(find.textContaining('견적서.txt'), findsWidgets);
    final contents = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text);
    expect(contents, contains('견적 비교 내용'));
    expect(contents, contains('첨부가 있는 문서'));
    expect(contents, isNot(contains('첨부가 있는 문서 재기안')));
  });

  testWidgets('기본 기안서 작성 화면에서도 제목을 수정할 수 있다', (tester) async {
    final api = _DetailApiService();
    await _pump(
      tester,
      api,
      const ApprovalDraftPage(reuseDocumentId: 'APR-DETAIL'),
    );
    await tester.pumpAndSettle();

    final titleField = find.byWidgetPredicate(
      (widget) =>
          widget is EditableText && widget.controller.text == '첨부가 있는 문서',
    );
    expect(find.text('제    목'), findsOneWidget);
    expect(titleField, findsOneWidget);

    await tester.enterText(titleField, '견적 비교 재검토');
    await tester.pump();

    final contents = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text);
    expect(contents, contains('견적 비교 재검토'));
  });
}
