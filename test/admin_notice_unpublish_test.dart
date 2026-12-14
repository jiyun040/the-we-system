import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_page.dart';

class _NoticeTestController extends ApprovalDashboardController {
  _NoticeTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

void main() {
  testWidgets('미개시는 임시저장과 다른 상태로 저장하고 목록에 미개시로 표시한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1100);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const manager = EmployeeAccount(
      id: designatedAdminAccountId,
      password: '',
      name: '테스트 관리자',
      department: '테스트부서',
      position: '관리자',
      isAdmin: true,
      canChangeAdminOtp: true,
    );
    const notice = PortalNotice(
      id: 'notice-1',
      title: '게시 공지',
      content: '내용',
      authorName: '테스트 관리자',
      createdAt: '2026-12-01T10:00:00+09:00',
      updatedAt: '2026-12-01T10:00:00+09:00',
    );
    Map<String, dynamic>? sent;
    // 요청 본문을 그대로 돌려주는 가짜 서버
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent = Map<String, dynamic>.from(options.data as Map);
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  ...sent!,
                  'id': 'notice-1',
                  'authorName': '테스트 관리자',
                  'createdAt': notice.createdAt,
                  'updatedAt': notice.updatedAt,
                  'attachments': <dynamic>[],
                },
              ),
            );
          },
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          approvalDashboardControllerProvider.overrideWith(
            () => _NoticeTestController(
              signedOutApprovalState.copyWith(
                currentUser: manager,
                accounts: [manager],
                notices: const [notice],
                adminMode: true,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: ApprovalAdminPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('공지 관리'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('admin-notice-publish-notice-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('미개시').last);
    await tester.pumpAndSettle();

    expect(sent?['isDraft'], isFalse);
    expect(sent?['isPublished'], isFalse);
    // 라벨과 상태 표시가 있어야 하며 버튼은 '개시'
    expect(find.text('미개시'), findsOneWidget);
    expect(find.text('개시'), findsOneWidget);

    // 미개시 공지를 수정 저장해도 다시 개시하지 않음
    sent = null;
    await tester.tap(find.byKey(const ValueKey('admin-notice-edit-notice-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-notice-save-button')));
    await tester.pumpAndSettle();
    expect(sent?['isDraft'], isFalse);
    expect(sent?['isPublished'], isFalse);

    // 다시 개시
    await tester.tap(
      find.byKey(const ValueKey('admin-notice-publish-notice-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('개시').last);
    await tester.pumpAndSettle();
    expect(sent?['isPublished'], isTrue);
  });
}
