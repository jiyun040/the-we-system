import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/pages/board/approval_board_page.dart';

class _BoardTestController extends ApprovalDashboardController {
  _BoardTestController(this.initialState);

  final ApprovalDashboardState initialState;

  @override
  Future<ApprovalDashboardState> build() async => initialState;
}

Dio _boardApi() {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: options,
            data: options.path == '/board/rooms'
                ? {'rooms': <dynamic>[]}
                : {
                    'posts': [
                      {
                        'id': '1',
                        'title': '공유 자료',
                        'content': '내용',
                        'department': '',
                        'authorId': 'author',
                        'authorName': '작성자',
                        'attachments': <dynamic>[],
                        'createdAt': '2026-12-01T09:00:00',
                      },
                    ],
                  },
          ),
        );
      },
    ),
  );
  return dio;
}

Future<void> _pumpBoard(
  WidgetTester tester, {
  required String userId,
  bool isAdmin = false,
}) async {
  // 사이드바(라우터 필요) 없이 그리도록 모바일 폭을 사용한다.
  tester.view.physicalSize = const Size(600, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});

  final state = ApprovalDashboardState(
    accounts: const [],
    frequentForms: const [],
    formTemplates: const [],
    documents: const [],
    annualLeaveByYear: const {},
    currentUser: EmployeeAccount(
      id: userId,
      password: '',
      name: '사용자',
      department: '교육팀',
      position: '사원',
      isAdmin: isAdmin,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(_boardApi()),
        approvalDashboardControllerProvider.overrideWith(
          () => _BoardTestController(state),
        ),
      ],
      child: const MaterialApp(home: ApprovalBoardPage()),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('공유 자료'), findsOneWidget);
}

void main() {
  testWidgets('작성자에게는 자료 공유 수정·삭제 버튼을 보여준다', (tester) async {
    await _pumpBoard(tester, userId: 'author');

    expect(find.widgetWithText(TextButton, '수정'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '삭제'), findsOneWidget);
  });

  testWidgets('작성자가 아닌 일반 사용자에게는 수정·삭제 버튼을 숨긴다', (tester) async {
    await _pumpBoard(tester, userId: 'other');

    expect(find.widgetWithText(TextButton, '수정'), findsNothing);
    expect(find.widgetWithText(TextButton, '삭제'), findsNothing);
  });

  testWidgets('관리자에게는 다른 사람 게시물의 수정·삭제 버튼을 보여준다', (tester) async {
    await _pumpBoard(tester, userId: 'other', isAdmin: true);

    expect(find.widgetWithText(TextButton, '수정'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '삭제'), findsOneWidget);
  });
}
