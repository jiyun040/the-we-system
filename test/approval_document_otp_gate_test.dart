import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/features/approval/data/datasources/the_we_api_service.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_document_otp_gate.dart';

class _OtpApiService extends TheWeApiService {
  _OtpApiService() : super(Dio(), AuthTokenStore());

  final List<String> otps = [];

  @override
  Future<bool> verifyAdminOtp(String otp) async {
    otps.add(otp);
    return otp == '123456';
  }
}

Future<_OtpApiService> _pump(WidgetTester tester) async {
  final api = _OtpApiService();
  final router = GoRouter(
    initialLocation: '/list',
    routes: [
      GoRoute(
        path: '/list',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/doc'),
            child: const Text('문서 열기'),
          ),
        ),
      ),
      GoRoute(
        path: '/doc',
        builder: (_, _) => const ApprovalDocumentOtpGate(
          child: Scaffold(body: Text('문서 본문')),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [theWeApiServiceProvider.overrideWithValue(api)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('문서 열기'));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('OTP 확인 전에는 문서를 블러 처리하고 확인 모달을 띄운다', (tester) async {
    final api = await _pump(tester);

    expect(
      find.byKey(const ValueKey('approval-document-otp-locked')),
      findsOneWidget,
    );
    expect(find.text('이 문서를 확인하시겠습니까?'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('approval-document-otp-field')),
      '000000',
    );
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('OTP 번호가 올바르지 않습니다.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('approval-document-otp-locked')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('approval-document-otp-field')),
      '123456',
    );
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(api.otps, ['000000', '123456']);
    expect(find.text('이 문서를 확인하시겠습니까?'), findsNothing);
    expect(
      find.byKey(const ValueKey('approval-document-otp-locked')),
      findsNothing,
    );
    expect(find.text('문서 본문'), findsOneWidget);
  });

  testWidgets('취소하면 문서를 닫고 이전 목록으로 돌아간다', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(find.text('문서 본문'), findsNothing);
    expect(find.text('문서 열기'), findsOneWidget);
  });
}
