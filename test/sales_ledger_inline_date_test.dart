import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/sales/presentation/sales_ledger_page.dart';

void main() {
  for (final (field, shown) in [
    ('billingDate', '03.11'),
    ('invoiceDate', '03.12'),
    ('depositDate', '03.13'),
  ]) {
    testWidgets('$field 칸을 비우고 엔터를 누르면 날짜 없이 저장한다', (tester) async {
      tester.view.physicalSize = const Size(2400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final entry = <String, dynamic>{
        'id': '1',
        'projectName': '삭제 현장',
        'startDate': '2026-03-01',
        'billingDate': '2026-03-11',
        'invoiceDate': '2026-03-12',
        'depositDate': '2026-03-13',
        'invoiceIssuer': '협력사',
        'adjustmentAmount': 0,
        'adjustmentReason': '',
      };
      final saved = <Map<String, dynamic>>[];
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.method == 'PATCH') {
                final data = Map<String, dynamic>.from(options.data as Map);
                saved.add(data);
                handler.resolve(
                  Response(
                    requestOptions: options,
                    data: <String, dynamic>{...entry, ...data},
                  ),
                );
                return;
              }
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: options.path.contains('archives')
                      ? <String, dynamic>{'items': []}
                      : <String, dynamic>{
                          'items': [entry],
                        },
                ),
              );
            },
          ),
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [dioProvider.overrideWithValue(dio)],
          child: const MaterialApp(home: SalesLedgerPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(shown));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.ancestor(of: find.text(shown), matching: find.byType(TextField)),
        '',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      expect(saved.single.containsKey(field), isTrue);
      expect(saved.single[field], isNull);
      expect(find.text(shown), findsNothing);
    });
  }
}
