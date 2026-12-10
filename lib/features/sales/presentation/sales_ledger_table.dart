part of 'sales_ledger_page.dart';

class _LedgerContent extends StatelessWidget {
  const _LedgerContent({
    required this.month,
    required this.loading,
    required this.error,
    required this.items,
    required this.summary,
    required this.search,
    required this.selectedStatus,
    required this.accountingFilter,
    required this.overdueOnly,
    required this.onSearch,
    required this.onStatus,
    required this.onOverdueChanged,
    required this.onAccountingFilter,
    required this.onPrevious,
    required this.onNext,
    required this.onPickMonth,
    required this.onExport,
    required this.onExportYear,
    required this.archives,
    required this.onDownloadArchive,
    required this.onOpenArchives,
    required this.onEdit,
    required this.onDateEdit,
    required this.onStatement,
    required this.onCreate,
  });

  final DateTime month;
  final bool loading;
  final String? error;
  final List<SalesLedgerEntry> items;
  final SalesLedgerSummary summary;
  final TextEditingController search;
  final String selectedStatus;
  final String accountingFilter;
  final bool overdueOnly;
  final VoidCallback onSearch;
  final ValueChanged<String> onStatus;
  final ValueChanged<bool> onOverdueChanged;
  final ValueChanged<String> onAccountingFilter;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickMonth;
  final VoidCallback onExport;
  final VoidCallback onExportYear;
  final List<SalesLedgerArchive> archives;
  final Future<void> Function(SalesLedgerArchive) onDownloadArchive;
  final VoidCallback onOpenArchives;
  final ValueChanged<SalesLedgerEntry> onEdit;
  final Future<void> Function(SalesLedgerEntry) onDateEdit;
  final ValueChanged<SalesLedgerEntry> onStatement;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 760;
    final content = <Widget>[
      Text(
        '매출관리대장',
        style: (compact ? TheWeTextStyle.title : TheWeTextStyle.pageTitle)
            .copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'PDAM DB에서 현장·호기 정보를 자동 반영합니다. 행을 눌러 청구, 계산서, 입금과 금액을 수정할 수 있으며, 공사명을 눌러 내역서를 확인할 수 있습니다.',
        style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
      ),
      const SizedBox(height: 22),
      ...[
        OutlinedButton.icon(
          onPressed: onOpenArchives,
          icon: const Icon(Icons.folder_open),
          label: const Text('보관된 연간 매출관리대장 열기'),
        ),
        const SizedBox(height: 16),
      ],
      _SummaryCards(summary: summary, items: items, month: month),
      const SizedBox(height: 20),
      if (compact) ...[
        _searchField(fullWidth: true),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _statusChips()),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _accountingChips()),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: _navigationControls(),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('매출관리대장 추가'),
          ),
        ),
      ] else ...[
        Row(
          children: [
            _searchField(fullWidth: false),
            const Spacer(),
            ..._navigationControls(),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [..._statusChips(), ..._accountingChips()],
              ),
            ),
            const SizedBox(width: 16),
            OutlinedButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('매출관리대장 추가'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
    ];
    Widget table() => loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(child: Text(error!))
        : _LedgerTable(
            month: month,
            items: items,
            onEdit: onEdit,
            onDateEdit: onDateEdit,
            onStatement: onStatement,
          );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(compact ? 18 : 28),
        child: compact
            ? LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...content,
                      SizedBox(height: constraints.maxHeight, child: table()),
                    ],
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...content,
                  Expanded(child: table()),
                ],
              ),
      ),
    );
  }

  Widget _searchField({required bool fullWidth}) => SizedBox(
    width: fullWidth ? double.infinity : 300,
    child: TextField(
      controller: search,
      onSubmitted: (_) => onSearch(),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        hintText: '공사명, 시공사, 협력사, 비고 검색',
        prefixIcon: Icon(Icons.search),
      ),
    ),
  );

  List<Widget> _statusChips() => [
    for (final status in const ['', '신규', '진행', '종료'])
      ChoiceChip(
        label: Text(status.isEmpty ? '전체' : status),
        selected:
            !overdueOnly &&
            accountingFilter.isEmpty &&
            selectedStatus == status,
        onSelected: (_) => onStatus(status),
      ),
    ChoiceChip(
      label: const Text('60일 초과 미입금 현장'),
      selected: overdueOnly,
      onSelected: onOverdueChanged,
    ),
  ];

  List<Widget> _accountingChips() => [
    ChoiceChip(
      label: const Text('청구 미완료'),
      selected: accountingFilter == 'unbilled',
      onSelected: (_) =>
          onAccountingFilter(accountingFilter == 'unbilled' ? '' : 'unbilled'),
    ),
    ChoiceChip(
      label: const Text('계산서 미발급'),
      selected: accountingFilter == 'unissued',
      onSelected: (_) =>
          onAccountingFilter(accountingFilter == 'unissued' ? '' : 'unissued'),
    ),
  ];

  List<Widget> _navigationControls() => [
    OutlinedButton.icon(
      onPressed: onExport,
      icon: const Icon(Icons.download_outlined, size: 18),
      label: const Text('엑셀 내보내기'),
    ),
    OutlinedButton.icon(
      onPressed: onExportYear,
      icon: const Icon(Icons.archive_outlined, size: 18),
      label: const Text('올해 연간 보관'),
    ),
    IconButton(
      onPressed: onPrevious,
      icon: const Icon(Icons.chevron_left),
      tooltip: '이전 달',
    ),
    TextButton(
      onPressed: onPickMonth,
      child: Text(
        '${month.year}년 ${month.month}월',
        style: TheWeTextStyle.section,
      ),
    ),
    IconButton(
      onPressed: onNext,
      icon: const Icon(Icons.chevron_right),
      tooltip: '다음 달',
    ),
  ];
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({
    required this.summary,
    required this.items,
    required this.month,
  });

  final SalesLedgerSummary summary;
  final List<SalesLedgerEntry> items;
  final DateTime month;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final metrics = SalesLedgerCardMetrics.fromEntries(items, month);
      final cards = [
        ('공급가 합계', _money(summary.supplyAmount), 'VAT 별도', TheWeColor.black900),
        (
          '청구 건수',
          '${summary.billCount}건',
          '현장 ${metrics.billedSiteCount}곳',
          TheWeColor.black900,
        ),
        (
          '미청구',
          '${summary.unbilledCount}건',
          '예상 ${_money(metrics.estimatedUnbilledAmount)}',
          const Color(0xFFE06A00),
        ),
        (
          '계산서 미발행',
          '${summary.unissuedInvoiceCount}건',
          '청구 완료 건 중',
          const Color(0xFFE06A00),
        ),
        (
          '미입금 (VAT 포함)',
          _money((summary.unpaidAmount * 1.1).round()),
          '현장 ${metrics.unpaidSiteCount}곳',
          TheWeColor.danger,
        ),
      ];
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: TheWeColor.blue100),
          borderRadius: BorderRadius.circular(14),
        ),
        child: constraints.maxWidth < 600
            ? Column(
                children: [
                  for (var index = 0; index < cards.length; index += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _summaryCard(cards[index])),
                        Expanded(
                          child: index + 1 < cards.length
                              ? _summaryCard(cards[index + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                ],
              )
            : Row(
                children: cards
                    .map(
                      (card) => Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 4,
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Text(
                                card.$1,
                                style: TheWeTextStyle.hintText.copyWith(
                                  color: TheWeColor.black500,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                card.$2,
                                style: TheWeTextStyle.subtitle.copyWith(
                                  color: card.$4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                card.$3,
                                style: TheWeTextStyle.hintText.copyWith(
                                  color: TheWeColor.black500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
      );
    },
  );

  Widget _summaryCard((String, String, String, Color) card) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
    child: Column(
      children: [
        Text(
          card.$1,
          textAlign: TextAlign.center,
          style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            card.$2,
            style: TheWeTextStyle.subtitle.copyWith(color: card.$4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          card.$3,
          textAlign: TextAlign.center,
          style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
        ),
      ],
    ),
  );
}

class _LedgerTable extends StatefulWidget {
  const _LedgerTable({
    required this.month,
    required this.items,
    required this.onEdit,
    required this.onDateEdit,
    required this.onStatement,
  });

  final List<SalesLedgerEntry> items;
  final DateTime month;
  final ValueChanged<SalesLedgerEntry> onEdit;
  final Future<void> Function(SalesLedgerEntry) onDateEdit;
  final ValueChanged<SalesLedgerEntry> onStatement;

  @override
  State<_LedgerTable> createState() => _LedgerTableState();
}

class _LedgerTableState extends State<_LedgerTable> {
  String? _editing;

  List<SalesLedgerEntry> get items => widget.items;
  DateTime get month => widget.month;
  ValueChanged<SalesLedgerEntry> get onEdit => widget.onEdit;
  ValueChanged<SalesLedgerEntry> get onStatement => widget.onStatement;

  @override
  Widget build(BuildContext context) => TheWeDataTable(
    headers: const [
      '번호',
      '공사명',
      '시공사',
      '협력사',
      '호기',
      '사용일',
      '일수',
      '청구',
      '계산서',
      '입금',
      '공급가',
      '회차',
      '상태',
      '비고',
      '분류',
    ],
    minWidth: 1580,
    columnFlexes: const [
      .65,
      2.25,
      1.15,
      1.2,
      .85,
      1.25,
      .95,
      1.2,
      1.2,
      1.2,
      1.15,
      .85,
      .8,
      1.7,
      .7,
    ],
    rows: [
      for (var index = 0; index < items.length; index++)
        _row(context, index, items[index]),
    ],
    rowColors: List.filled(items.length, Colors.white),
    cellColors: [
      for (final item in items)
        [
          for (var col = 0; col < 15; col++)
            ((col == 7 && item.billingDate == null) ||
                    (col == 8 && item.invoiceDate == null) ||
                    (col == 9 && item.depositDate == null))
                ? TheWeColor.danger.withValues(alpha: .12)
                : (((col == 2 && _issuerType(item) == '시공사') ||
                          (col == 3 && _issuerType(item) == '협력사'))
                      ? Colors.green.withValues(alpha: .10)
                      : null),
        ],
    ],
    onRowTaps: [for (final item in items) () => onEdit(item)],
  );

  List<Widget> _row(BuildContext context, int index, SalesLedgerEntry item) => [
    _cell('${index + 1}', maxLines: 1, fitToWidth: true),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => onStatement(item),
        child: Text(
          item.projectName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TheWeTextStyle.caption.copyWith(
            color: TheWeColor.blue300,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
    _cell(item.contractor),
    _cell(item.partner),
    _cell(item.elevator, maxLines: 1),
    _cell(
      '${_date(item.effectiveStartDate)}\n~ ${item.endDate == null ? '진행 중' : _date(item.endDate!)}',
    ),
    _cell(
      _duration(item.effectiveStartDate, item.endDate),
      maxLines: 1,
      fitToWidth: true,
    ),
    _dateCell(item, 'billing', item.billingDate),
    _dateCell(item, 'invoice', item.invoiceDate),
    _dateCell(item, 'deposit', item.depositDate),
    _cell(_money(item.supplyAmount), maxLines: 1, fitToWidth: true),
    _cell('${item.installment}회차', maxLines: 1),
    _StatusPill(status: item.status),
    _cell(item.note, left: true),
    _cell(item.category.isEmpty ? '-' : item.category),
  ];

  Widget _dateCell(SalesLedgerEntry item, String kind, DateTime? value) {
    final key = '${item.id}:$kind';
    if (_editing != key) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _editing = key),
        child: _cell(_shortDate(value)),
      );
    }
    final controller = TextEditingController(
      text: value == null ? '' : _shortDate(value),
    );
    SalesLedgerEntry? pending;
    var saved = false;
    Future<void> save() async {
      if (saved) return;
      saved = true;
      if (pending != null) await widget.onDateEdit(pending!);
      if (mounted) setState(() => _editing = null);
    }

    return TextField(
      controller: controller,
      autofocus: true,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        isDense: true,
        hintText: 'MMDD',
        border: InputBorder.none,
      ),
      onChanged: (raw) {
        final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.length != 4) return;
        final parsed = DateTime.tryParse(
          '${month.year}-${digits.substring(0, 2)}-${digits.substring(2)}',
        );
        if (parsed == null ||
            parsed.month != int.parse(digits.substring(0, 2)) ||
            parsed.day != int.parse(digits.substring(2))) {
          pending = null;
          return;
        }
        controller.value = TextEditingValue(
          text: _shortDate(parsed),
          selection: const TextSelection.collapsed(offset: 5),
        );
        final changed = item.copyWith(
          billingDate: kind == 'billing' ? parsed : item.billingDate,
          invoiceDate: kind == 'invoice' ? parsed : item.invoiceDate,
          depositDate: kind == 'deposit' ? parsed : item.depositDate,
        );
        pending = changed == item ? null : changed;
      },
      onSubmitted: (_) => save(),
      onTapOutside: (_) => save(),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      '종료' => TheWeColor.danger,
      '진행' => TheWeColor.green,
      _ => TheWeColor.blue300,
    };
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          status,
          style: TheWeTextStyle.hintText.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
