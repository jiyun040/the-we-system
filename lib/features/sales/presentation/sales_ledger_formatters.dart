part of 'sales_ledger_page.dart';

bool _isOverdueUnpaid(SalesLedgerEntry item) {
  final billing = item.billingDate;
  return billing != null &&
      item.depositDate == null &&
      DateTime.now().difference(billing).inDays > 60;
}

String _issuerType(SalesLedgerEntry item) => item.invoiceIssuerType;

Widget _editAmountRow(String label, String value, {bool bold = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold ? TheWeTextStyle.subtitle : TheWeTextStyle.body,
            ),
          ),
          Text(
            value,
            style: bold ? TheWeTextStyle.subtitle : TheWeTextStyle.body,
          ),
        ],
      ),
    );

String _mergeNote(String note, String adjustmentReason) {
  final base = note.trim();
  final reason = adjustmentReason.trim();
  if (reason.isEmpty) return base;
  if (base.isEmpty) return reason;
  if (base.contains(reason)) return base;
  return '$base ($reason)';
}

String _date(DateTime? value) =>
    value == null ? '-' : DateFormat('yyyy.MM.dd').format(value);

String _shortDate(DateTime? value) =>
    value == null ? '-' : DateFormat('MM.dd').format(value);

String _money(num value) => NumberFormat('#,###').format(value);

final _currencyInputFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return const TextEditingValue();
  final formatted = _money(int.tryParse(digits) ?? 0);
  return TextEditingValue(
    text: formatted,
    selection: TextSelection.collapsed(offset: formatted.length),
  );
});

String _duration(DateTime? start, DateTime? end) {
  if (start == null) return "-";
  final days = (end ?? DateTime.now()).difference(start).inDays + 1;
  if (days <= 31) return '$days일';
  return '${days ~/ 31}개월 ${days % 31}일';
}
