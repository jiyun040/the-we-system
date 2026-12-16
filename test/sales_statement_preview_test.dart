import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/features/sales/domain/sales_statement_notes.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_entry.dart';
import 'package:the_we_system/features/sales/presentation/sales_statement_preview.dart';

void main() {
  test(
    'PDF and preview text use calculated notes, not the service memo',
    () async {
      final item = SalesLedgerEntry.fromJson({
        'startDate': '2024-02-01',
        'endDate': '2024-02-28',
        'note': '서비스 전용 비고',
        'adjustmentAmount': 100000,
      });
      final text = statementPageText(
        SalesStatement(
          projectName: '현장',
          items: [item],
          noteOptions: const {'shortRental', 'shortMonth', 'negotiation'},
        ),
        0,
        DateTime(2026, 10, 19),
      ).map((value) => value.text).toList();
      expect(text, contains('28일'));
      expect(text.join(' '), contains('1개월분으로 계산하였습니다'));
      expect(text.join(' '), contains('네고된 사항입니다'));
      expect(text.join(' '), isNot(contains('서비스 전용 비고')));
      final rendered = statementPageText(
        SalesStatement(
          projectName: '현장',
          items: [item],
          noteOptions: const {'shortRental', 'shortMonth', 'negotiation'},
        ),
        0,
        DateTime(2026, 10, 19),
      );
      expect(
        rendered.where((value) => value.text.startsWith('※')),
        everyElement(
          isA<StatementText>().having((value) => value.red, 'red', true),
        ),
      );
      final fullMonth = item.copyWith(
        endDate: DateTime(2024, 3, 1),
        adjustmentAmount: 0,
      );
      final fullMonthText = statementPageText(
        SalesStatement(
          projectName: '현장',
          items: [fullMonth],
          noteOptions: const {'negotiation'},
        ),
        0,
        DateTime(2026, 10, 19),
      ).map((value) => value.text).join(' ');
      expect(fullMonthText, isNot(contains('1개월 미만')));
      expect(fullMonthText, isNot(contains('네고된 사항')));
      File('/tmp/short-statement-preview.pdf').writeAsBytesSync(
        await statementTemplatePdf(
          SalesStatement(projectName: '현장', items: [item]),
        ),
      );
    },
  );

  test('short daily site lists PDAM, travel and negotiation separately', () {
    final item = SalesLedgerEntry.fromJson({
      'startDate': '2026-11-03',
      'endDate': '2026-11-11',
      'elevator': '1호기',
      'installment': 1,
      'adjustmentAmount': 250000,
    });
    final statement = SalesStatement(
      projectName: '현장',
      items: [item],
      noteOptions: const {'days'},
    );
    final text = statementPageText(
      statement,
      0,
      DateTime(2026, 11, 11),
    ).map((value) => value.text).toList();
    expect(
      text,
      containsAllInOrder(['1. PDAM시스템 공급', 'SET', '1', '1,440,000']),
    );
    expect(text, contains('9일'));
    expect(
      text,
      containsAllInOrder(['2. 출장비', '2일', 'SET', '2', '500,000', '50,000']),
    );
    expect(
      text,
      containsAllInOrder(['3. 네고', '식', '1', '-250,000', '-25,000']),
    );
    expect(text, contains('1,859,000'));

    final monthly = statementPageText(
      SalesStatement(projectName: '현장', items: [item], billingType: '월대'),
      0,
      DateTime(2026, 11, 11),
    ).map((value) => value.text).toList();
    expect(monthly.where((value) => value.contains('출장비')), isEmpty);
  });

  test('monthly billing from the 2nd installment charges 100,000 per day', () {
    SalesLedgerEntry entry(int installment) => SalesLedgerEntry.fromJson({
      'startDate': '2026-12-01',
      'endDate': '2026-12-12',
      'elevator': '1호기',
      'installment': installment,
    });
    List<String> texts(SalesLedgerEntry item) => statementPageText(
      SalesStatement(projectName: '현장', items: [item], billingType: '월대'),
      0,
      DateTime(2026, 12, 15),
    ).map((value) => value.text).toList();

    expect(texts(entry(2)), containsAllInOrder(['1,200,000', '120,000']));
    expect(texts(entry(2)), isNot(contains('3,000,000')));
    expect(texts(entry(1)), contains('3,000,000'));
  });

  test('negotiation is deducted once from the ledger supply amount', () {
    // 원장 저장값: 공급가 3,000,000에서 네고 200,000을 뺀 2,800,000
    final item = SalesLedgerEntry.fromJson({
      'startDate': '2026-12-01',
      'endDate': '2026-12-31',
      'supplyAmount': 2800000,
      'adjustmentAmount': 200000,
    });
    final rows = statementRows([item], billingType: '월대');

    expect(rows.map((row) => row.amount), [3000000, -200000]);
  });

  test('statement footer block reaches the bottom margin of the page', () {
    final bottom = statementPageShapes()
        .map((shape) => shape.y + shape.height)
        .reduce((a, b) => a > b ? a : b);
    expect(bottom, closeTo(841.89 - 24, .01));
    expect(statementPageImages.last.asset, contains('seal'));
  });

  test('edited recipient replaces only the 수신 value', () {
    final statement = SalesStatement(
      projectName: '현장',
      items: [
        SalesLedgerEntry.fromJson({'partner': '테스트건설'}),
      ],
    );
    List<String> texts(SalesStatement value) => statementPageText(
      value,
      0,
      DateTime(2026, 12, 15),
    ).map((text) => text.text).toList();
    expect(texts(statement), contains('테스트건설'));
    final edited = texts(statement.copyWith(recipient: '테스트건설 주식회사'));
    expect(edited, contains('테스트건설 주식회사'));
    expect(edited, isNot(contains('테스트건설')));
    expect(edited, contains('우리기술㈜'));
  });

  testWidgets('mobile statement fits one page and supports pinch zoom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 680,
            child: SalesStatementPreview(
              statement: const SalesStatement(projectName: '테스트 현장', items: []),
              issued: DateTime(2026, 10, 15),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('statement preview uses template and shows supplied values', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final statement = SalesStatement(
      projectName: '테스트 현장',
      items: [
        SalesLedgerEntry.fromJson({
          'contractor': '테스트 시공사',
          'partner': '테스트 협력사',
          'startDate': '2026-09-01',
          'endDate': '2026-09-30',
          'elevator': '1호기',
          'supplyAmount': 3000000,
          'installment': 1,
          'invoiceIssuer': '협력사',
        }),
      ],
    );
    await tester.runAsync(() async {
      final loader = FontLoader('SUIT-Variable')
        ..addFont(rootBundle.load('assets/fonts/SUIT-Medium.ttf'));
      await loader.load();
      File(
        '/tmp/statement-app-preview.pdf',
      ).writeAsBytesSync(await statementTemplatePdf(statement));
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey('preview'),
            child: SalesStatementPreview(
              statement: statement,
              issued: DateTime(2026, 10, 13),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    expect(find.text('테스트 협력사'), findsOneWidget);
    expect(find.text('테스트 현장'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview')),
      );
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '/tmp/statement-app-preview.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
