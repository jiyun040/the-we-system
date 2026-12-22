part of 'sales_ledger_page.dart';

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
    _cell(item.category.isEmpty ? '-' : salesCategoryLabel(item.category)),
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
        if (digits.length < 4) {
          // 모두 지우고 저장하면 날짜를 삭제하고, 덜 입력한 값은 저장하지 않는다.
          pending = digits.isEmpty && value != null
              ? item.copyWith(
                  clearBillingDate: kind == 'billing',
                  clearInvoiceDate: kind == 'invoice',
                  clearDepositDate: kind == 'deposit',
                )
              : null;
          return;
        }
        if (digits.length > 4) return;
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
