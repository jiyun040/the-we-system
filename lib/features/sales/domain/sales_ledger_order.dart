import 'sales_ledger_entry.dart';

String _siteKey(SalesLedgerEntry entry) =>
    entry.projectName.trim().toLowerCase();
String _deviceKey(SalesLedgerEntry entry) =>
    '${_siteKey(entry)}|${entry.elevator.trim().toLowerCase()}';

List<SalesLedgerEntry> classifyAndSortLedger(
  List<SalesLedgerEntry> current,
  List<SalesLedgerEntry> previous, {
  DateTime? month,
}) {
  final previousDevices = previous
      .where(
        (entry) =>
            _siteKey(entry).isNotEmpty && entry.elevator.trim().isNotEmpty,
      )
      .map(_deviceKey)
      .toSet();
  final previousIds = previous
      .map((entry) => entry.id)
      .where((id) => id.isNotEmpty)
      .toSet();
  final entries = current.map((entry) {
    if (entry.status == '종료') return entry;
    final useStart = entry.contractStartDate ?? entry.startDate;
    if (month != null && useStart != null) {
      final startedInMonth =
          useStart.year == month.year && useStart.month == month.month;
      return entry.copyWith(status: startedInMonth ? '신규' : '진행');
    }
    return entry.copyWith(
      status:
          (entry.id.isNotEmpty && previousIds.contains(entry.id)) ||
              (entry.elevator.trim().isNotEmpty &&
                  previousDevices.contains(_deviceKey(entry)))
          ? '진행'
          : '신규',
    );
  }).toList();
  sortLedgerEntries(entries);
  return entries;
}

/// 현장명 가나다순 비교값. 엑셀과 같이 ㈜는 '주'로 보고 공백·하이픈은 무시함
String _nameKey(SalesLedgerEntry entry) =>
    _siteKey(entry).replaceAll('㈜', '주').replaceAll(RegExp(r'[\s-]'), '');

/// 조회 월에 처음 사용을 시작한 호기인지 확인함. 월 정보가 없으면 상태로 판단함
bool _isNewInMonth(SalesLedgerEntry entry) {
  final month = entry.month ?? '';
  final start = entry.contractStartDate ?? entry.startDate;
  if (month.isEmpty || start == null) return entry.status == '신규';
  return month == start.toIso8601String().substring(0, 7);
}

/// 본사 현장을 먼저, 부경(가맹) 현장을 맨 아래에 두고 각 구역 안에서 같은 규칙 적용
/// 지난달부터 있던 현장은 현장명순으로 먼저 배치
/// 현장 안의 기존 호기는 원래 자리 유지, 새 호기는 그 아래에 호기순 추가
/// 이번 달 처음 생긴 현장은 그 아래에 시작일순 배치하며 같은 달에 종료되어도 자리 유지
void sortLedgerEntries(List<SalesLedgerEntry> entries) {
  int group(SalesLedgerEntry entry) => entry.category == '가맹' ? 1 : 0;
  String groupSite(SalesLedgerEntry entry) =>
      '${group(entry)}|${_siteKey(entry)}';
  DateTime start(SalesLedgerEntry entry) =>
      entry.contractStartDate ?? entry.startDate ?? DateTime(9999);
  final existingSites = {
    for (final entry in entries)
      if (!_isNewInMonth(entry)) groupSite(entry),
  };
  final firstStarts = <String, DateTime>{};
  for (final entry in entries) {
    final key = groupSite(entry);
    final first = firstStarts[key];
    if (first == null || start(entry).isBefore(first)) {
      firstStarts[key] = start(entry);
    }
  }
  entries.sort((a, b) {
    final category = group(a).compareTo(group(b));
    if (category != 0) return category;
    final aExisting = existingSites.contains(groupSite(a));
    final bExisting = existingSites.contains(groupSite(b));
    if (aExisting != bExisting) return aExisting ? -1 : 1;
    if (!aExisting) {
      final date = firstStarts[groupSite(a)]!.compareTo(
        firstStarts[groupSite(b)]!,
      );
      if (date != 0) return date;
    }
    final name = _nameKey(a).compareTo(_nameKey(b));
    if (name != 0) return name;
    final site = _siteKey(a).compareTo(_siteKey(b));
    if (site != 0) return site;
    int rank(SalesLedgerEntry entry) => _isNewInMonth(entry) ? 1 : 0;
    final added = rank(a).compareTo(rank(b));
    if (added != 0) return added;
    if (rank(a) == 0) {
      final date = start(a).compareTo(start(b));
      if (date != 0) return date;
    }
    return a.elevator.trim().compareTo(b.elevator.trim());
  });
}

int compareSalesLedgerEntries(SalesLedgerEntry a, SalesLedgerEntry b) {
  final category = (a.category == '가맹' ? 1 : 0).compareTo(
    b.category == '가맹' ? 1 : 0,
  );
  if (category != 0) return category;
  final name = a.projectName.compareTo(b.projectName);
  if (name != 0) return name;
  int rank(String status) => status == '신규' ? 1 : 0;
  final status = rank(a.status).compareTo(rank(b.status));
  if (status != 0) return status;
  final date = (a.contractStartDate ?? a.startDate ?? DateTime(9999)).compareTo(
    b.contractStartDate ?? b.startDate ?? DateTime(9999),
  );
  if (date != 0) return date;
  return a.elevator.compareTo(b.elevator);
}
