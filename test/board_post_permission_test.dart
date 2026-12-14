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

Dio _boardApi({List<Map<String, dynamic>>? created}) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.method == 'POST' && options.path == '/board/posts') {
          created?.add(Map<String, dynamic>.from(options.data as Map));
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              data: {'id': '2'},
            ),
          );
          return;
        }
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
  List<Map<String, dynamic>>? created,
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
    organizationDepartments: const ['교육팀', '공무부서'],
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
        dioProvider.overrideWithValue(_boardApi(created: created)),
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

  Future<Map<String, dynamic>> writePost(
    WidgetTester tester, {
    String? pick,
  }) async {
    final created = <Map<String, dynamic>>[];
    await _pumpBoard(tester, userId: 'writer', created: created);
    await tester.tap(find.text('글쓰기'));
    await tester.pumpAndSettle();
    if (pick != null) {
      await tester.tap(find.byType(DropdownMenu<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, pick).last);
      await tester.pumpAndSettle();
    } else {
      final dropdown = tester.widget<DropdownMenu<String>>(
        find.byType(DropdownMenu<String>),
      );
      expect(dropdown.initialSelection, isNull);
    }
    await tester.enterText(find.widgetWithText(TextField, '제목'), '새 자료');
    await tester.enterText(find.widgetWithText(TextField, '내용'), '내용');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    return created.single;
  }

  testWidgets('게시판을 고르지 않으면 글쓴이 부서 게시판에 올린다', (tester) async {
    final data = await writePost(tester);

    expect(data['department'], '교육팀');
    expect(data.containsKey('roomId'), isFalse);
  });

  testWidgets('전체게시판을 직접 고르면 전체에 올린다', (tester) async {
    final data = await writePost(tester, pick: '전체게시판');

    expect(data['department'], '');
  });
}
