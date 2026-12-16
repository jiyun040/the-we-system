import 'sales_ledger_entry.dart';

const statementBankNote = '*입금 계좌번호 : 기업은행 447-069557-04-028 우리기술주식회사';
const _negotiationNote = '※ 현장 여건으로 네고된 사항입니다.';
const statementShortRentalNote = '※ 1개월 미만 현장 1일 임대로 16만원+출장교육비 1일 25만원 입니다.';
const statementShortMonthNote =
    '※ 당 현장은 1개월 미만 현장으로 1개월 임대료 초과되어 1개월분으로 계산하였습니다.';
const _defaultStatementSupplyAmount = 3000000;
const _dailyRentalAmount = 160000;
const _monthlyDailyAmount = 100000;
const _travelDailyAmount = 250000;
const _travelDays = 2;

/// 1개월 미만 일대 현장이면서 임대료+출장비가 1개월 금액보다 적을 때만 출장비를 별도 행으로 청구
/// 초과하면 1개월분으로 계산
bool _billsTravel(SalesLedgerEntry item, String billingType) {
  final days = statementUsageDays(item);
  return billingType == '일대' &&
      days != null &&
      days < 30 &&
      days * _dailyRentalAmount + _travelDays * _travelDailyAmount <
          _defaultStatementSupplyAmount;
}

/// PDAM 시스템 공급 행의 공급가 (출장비·네고 제외)
int statementSupplyAmount(SalesLedgerEntry item, {String billingType = '일대'}) {
  final days = statementUsageDays(item);
  if (_billsTravel(item, billingType)) return days! * _dailyRentalAmount;
  if (billingType == '일대' && days != null && days < 30) {
    return _defaultStatementSupplyAmount;
  }
  // 월대 2회차 이상이면서 1개월 미만이면 하루 10만원(300만원 ÷ 30일)으로 청구
  if (billingType == '월대' &&
      item.installment >= 2 &&
      days != null &&
      days < 30) {
    return days * _monthlyDailyAmount;
  }
  // 원장 공급가는 네고를 뺀 금액이라, 네고 행에서 다시 빼지 않도록 더해서 표시
  final gross = item.supplyAmount + item.adjustmentAmount;
  return gross > 0 ? gross : _defaultStatementSupplyAmount;
}

enum StatementRowKind { supply, travel, negotiation }

class StatementRow {
  const StatementRow(this.item, this.kind, {required this.billingType});

  final SalesLedgerEntry item;
  final StatementRowKind kind;
  final String billingType;

  String title(int number) => switch (kind) {
    StatementRowKind.supply => '$number. PDAM시스템 공급',
    StatementRowKind.travel => '$number. 출장비',
    StatementRowKind.negotiation => '$number. 네고',
  };

  String get unit => kind == StatementRowKind.negotiation ? '식' : 'SET';

  int get quantity => kind == StatementRowKind.travel ? _travelDays : 1;

  int get amount => switch (kind) {
    StatementRowKind.supply => statementSupplyAmount(
      item,
      billingType: billingType,
    ),
    StatementRowKind.travel => _travelDays * _travelDailyAmount,
    StatementRowKind.negotiation => -item.adjustmentAmount,
  };

  int get vat => (amount * .1).round();
}

/// 현장 항목마다 PDAM 공급, 출장비(1개월 미만 일대), 네고 행 순서로 생성
List<StatementRow> statementRows(
  Iterable<SalesLedgerEntry> items, {
  String billingType = '일대',
}) => [
  for (final item in items) ...[
    StatementRow(item, StatementRowKind.supply, billingType: billingType),
    if (_billsTravel(item, billingType))
      StatementRow(item, StatementRowKind.travel, billingType: billingType),
    if (item.adjustmentAmount > 0)
      StatementRow(
        item,
        StatementRowKind.negotiation,
        billingType: billingType,
      ),
  ],
];

int? statementUsageDays(SalesLedgerEntry item) {
  final start = item.effectiveStartDate;
  final end = item.endDate;
  if (start == null || end == null || end.isBefore(start)) return null;
  return DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;
}

/// 달력 기준 한 달을 모두 사용한 경우 (2월 28일, 31일인 달 포함)
bool _coversFullMonth(SalesLedgerEntry item) {
  final start = item.effectiveStartDate;
  final end = item.endDate;
  if (start == null || end == null) return false;
  return start.day == 1 &&
      start.year == end.year &&
      start.month == end.month &&
      end.day == DateTime(end.year, end.month + 1, 0).day;
}

String statementItemNote(
  SalesLedgerEntry item, {
  Set<String> options = const {},
}) {
  final days = statementUsageDays(item);
  final parts = <String>[];
  if (options.contains('note') && item.note.trim().isNotEmpty) {
    parts.add(item.note.trim());
  }
  if (days != null && days != 30 && !_coversFullMonth(item)) {
    parts.add('$days일');
  }
  return parts.join(' / ');
}

List<String> statementFooterNotes(
  Iterable<SalesLedgerEntry> items, {
  Set<String> options = const {},
}) {
  final entries = items.toList();
  final notes = <String>[];
  if (options.contains('shortRental')) notes.add(statementShortRentalNote);
  if (options.contains('shortMonth')) notes.add(statementShortMonthNote);
  if (options.contains('negotiation') &&
      entries.any(
        (item) =>
            item.adjustmentAmount > 0 || item.adjustmentReason.contains('네고'),
      )) {
    notes.add(_negotiationNote);
  }
  return notes;
}
