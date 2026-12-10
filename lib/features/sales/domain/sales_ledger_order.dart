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

/// 본사 현장을 먼저, 가맹 현장을 맨 아래에 두고 각 구역 안에서 같은 규칙을 쓴다.
/// 기존 현장(진행·종료 호기가 있는 현장)은 현장명순으로 먼저 둔다.
/// 현장 안에서는 기존 호기(진행·종료)가 원래 자리를 지키고, 새 호기(신규)는 그 아래에 호기순으로 붙는다.
/// 처음 생긴 현장(모든 호기가 신규)만 기존 현장들 아래에 시작일순으로 둔다.
void sortLedgerEntries(List<SalesLedgerEntry> entries) {
  int group(SalesLedgerEntry entry) => entry.category == '가맹' ? 1 : 0;
  String groupSite(SalesLedgerEntry entry) =>
      '${group(entry)}|${_siteKey(entry)}';
  final existingSites = {
    for (final entry in entries)
      if (entry.status != '신규') groupSite(entry),
  };
  DateTime start(SalesLedgerEntry entry) =>
      entry.contractStartDate ?? entry.startDate ?? DateTime(9999);
  entries.sort((a, b) {
    final category = group(a).compareTo(group(b));
    if (category != 0) return category;
    final aExisting = existingSites.contains(groupSite(a));
    final bExisting = existingSites.contains(groupSite(b));
    if (aExisting != bExisting) return aExisting ? -1 : 1;
    if (!aExisting) {
      final date = start(a).compareTo(start(b));
      if (date != 0) return date;
    }
    final site = _siteKey(a).compareTo(_siteKey(b));
    if (site != 0) return site;
    int rank(String status) => status == '신규' ? 1 : 0;
    final status = rank(a.status).compareTo(rank(b.status));
    if (status != 0) return status;
    if (a.status != '신규') {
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
