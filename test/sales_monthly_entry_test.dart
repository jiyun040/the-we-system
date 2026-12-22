import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/features/sales/data/sales_api_service.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_entry.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_order.dart';
import 'package:the_we_system/features/sales/domain/sales_statement_notes.dart';

void main() {
  test('월별 사용일을 저장해도 조회 월과 계약 원본 기간을 유지한다', () async {
    final entry = SalesLedgerEntry.fromJson({
      'id': '1',
      'month': '2026-10',
      'projectName': '장기 현장',
      'startDate': '2026-10-01',
      'endDate': '2026-10-31',
      'contractStartDate': '2026-08-10',
      'contractEndDate': '2026-12-15',
      'invoiceIssuer': '협력사',
      'adjustmentAmount': 0,
      'adjustmentReason': '',
    });
    final changed = entry.copyWith(supplyAmount: 3000000);
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // month가 없으면 서버가 원본에 저장해 월별 조회에서 수정 내용이 사라짐
          expect(options.data['month'], '2026-10');
          expect(options.data['startDate'], '2026-10-01');
          expect(options.data['endDate'], '2026-10-31');
          expect(changed.contractStartDate, DateTime(2026, 8, 10));
          expect(changed.contractEndDate, DateTime(2026, 12, 15));
          handler.resolve(
            Response(requestOptions: options, data: options.data),
          );
        },
      ),
    );
    expect(
      (await SalesApiService(dio).updateEntry(changed)).supplyAmount,
      3000000,
    );
  });

  test('협력사 상호 저장은 현재 이름과 새 상호를 보낸다', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.method, 'POST');
          expect(options.path, '/sales/partner-names');
          expect(options.data, {'currentName': '삼창건설', 'legalName': '삼창건설(주)'});
          handler.resolve(Response(requestOptions: options));
        },
      ),
    );
    await SalesApiService(dio).savePartnerName('삼창건설', '삼창건설(주)');
  });

  test('직접 고친 사용 시작일은 최초 기록일보다 빨라도 그대로 보여준다', () {
    SalesLedgerEntry entry(String startDate) => SalesLedgerEntry.fromJson({
      'startDate': startDate,
      'recordDate': '2026-12-22',
      'contractStartDate': '2026-12-10',
    });
    expect(entry('2026-12-01').effectiveStartDate, DateTime(2026, 12, 1));
    // 고치지 않은 사용일은 지금처럼 최초 기록일부터 센다.
    expect(entry('2026-12-10').effectiveStartDate, DateTime(2026, 12, 22));
  });

  test('직접 추가한 항목만 수정한 호기를 저장 요청에 담는다', () {
    Map<String, dynamic> payload({required bool isManual}) =>
        SalesLedgerEntry.fromJson({
          'isManual': isManual,
        }).copyWith(elevator: '2호기').toEditableJson();
    expect(payload(isManual: true)['elevator'], '2호기');
    expect(payload(isManual: false).containsKey('elevator'), isFalse);
  });

  test('월별 시작일이 같아져도 기존 호기의 계약 시작 순서를 유지한다', () {
    SalesLedgerEntry entry(String elevator, String contractStart) =>
        SalesLedgerEntry.fromJson({
          'projectName': '동일 현장',
          'elevator': elevator,
          'status': '진행',
          'startDate': '2026-10-01',
          'contractStartDate': contractStart,
        });
    final rows = [entry('1호기', '2026-09-10'), entry('2호기', '2026-08-01')]
      ..sort(compareSalesLedgerEntries);
    expect(rows.first.elevator, '2호기');
  });

  test('2월 전체 월 사용은 월 미만 안내 대상이 아니다', () {
    final fullMonth = SalesLedgerEntry.fromJson({
      'month': '2027-02',
      'startDate': '2027-02-01',
      'endDate': '2027-02-28',
    });
    expect(statementItemNote(fullMonth), '');
    expect(statementFooterNotes([fullMonth]), isEmpty);
    expect(
      statementItemNote(fullMonth.copyWith(startDate: DateTime(2027, 2, 10))),
      '19일',
    );
  });
}
