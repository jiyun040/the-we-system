part of 'approval_document_pdf.dart';

pw.Widget _approvalLine(List<ApprovalStep> steps) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
  children: [
    _sectionHeader('결재 라인'),
    pw.Row(
      children: steps.take(4).map((step) {
        final approved = step.status == '완료';
        final rejected = step.status == '반려';
        final result = approved
            ? '승인'
            : rejected
            ? '반려'
            : step.status;
        return pw.Expanded(
          child: pw.Container(
            height: 82,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: .8),
            ),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Text(
                  step.role.isEmpty ? step.type : step.role,
                  style: const pw.TextStyle(
                    color: PdfColors.black,
                    fontSize: 8,
                  ),
                ),
                if (approved || rejected)
                  _approvalStamp(result, rejected: rejected)
                else
                  pw.Text(
                    result,
                    style: const pw.TextStyle(
                      color: PdfColors.black,
                      fontSize: 8,
                    ),
                  ),
                pw.Text(
                  step.name,
                  style: const pw.TextStyle(
                    color: PdfColors.black,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    ),
  ],
);

pw.Widget _approvalStamp(String label, {required bool rejected}) {
  final color = rejected ? PdfColors.red800 : PdfColors.red600;
  return pw.Container(
    width: 30,
    height: 30,
    alignment: pw.Alignment.center,
    decoration: pw.BoxDecoration(
      shape: pw.BoxShape.circle,
      border: pw.Border.all(color: color, width: 1.5),
    ),
    child: pw.Text(
      label,
      style: pw.TextStyle(
        color: color,
        fontSize: 7,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
}

pw.Widget _infoTable(List<(String, String)> rows) =>
    pw.Column(children: rows.map((row) => _wideRow(row.$1, row.$2)).toList());

pw.Widget _wideRow(String label, String value) => pw.Table(
  border: pw.TableBorder.all(color: PdfColors.black, width: .8),
  defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
  columnWidths: const {0: pw.FixedColumnWidth(70), 1: pw.FlexColumnWidth()},
  children: [
    pw.TableRow(
      children: [
        pw.Container(
          color: PdfColors.grey200,
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              color: PdfColors.black,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            value.trim().isEmpty ? '-' : value,
            style: const pw.TextStyle(color: PdfColors.black, fontSize: 10),
          ),
        ),
      ],
    ),
  ],
);

pw.Widget _flexWideRow(
  String label,
  String value, {
  required int labelFlex,
  required int valueFlex,
}) => pw.Table(
  border: pw.TableBorder.all(color: PdfColors.black, width: .8),
  defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
  columnWidths: {
    0: pw.FlexColumnWidth(labelFlex.toDouble()),
    1: pw.FlexColumnWidth(valueFlex.toDouble()),
  },
  children: [
    pw.TableRow(
      children: [
        pw.Container(
          color: PdfColors.grey200,
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          child: pw.Text(
            label,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              color: PdfColors.black,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          child: pw.Text(
            value.trim().isEmpty ? '-' : value,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              color: PdfColors.black,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  ],
);

pw.Widget _sectionHeader(String title) => pw.Container(
  width: double.infinity,
  alignment: pw.Alignment.center,
  padding: const pw.EdgeInsets.all(6),
  decoration: pw.BoxDecoration(
    color: PdfColors.grey200,
    border: pw.Border.all(color: PdfColors.black, width: .8),
  ),
  child: pw.Text(
    title,
    style: pw.TextStyle(
      color: PdfColors.black,
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
    ),
  ),
);

List<(String, String, int)> _columnsFor(String layout) => switch (layout) {
  'hospitality' => const [
    ('date', '결제일', 2),
    ('customer', '이용 가맹점명', 3),
    ('place', '접대처', 3),
    ('attendees', '참석 인원', 4),
    ('amount', '금액', 2),
  ],
  'purchase' => const [
    ('date', '날짜', 2),
    ('item', '내용', 3),
    ('quantity', '수량', 2),
    ('amount', '금액', 2),
    ('total', '합계금액', 2),
    ('remark', '비고', 3),
  ],
  _ => const [
    ('date', '입금일', 2),
    ('item', '항목', 3),
    ('purpose', '적요', 6),
    ('amount', '금액', 2),
  ],
};

String _displayCell(String key, String value) {
  if (key == 'amount' || key == 'total') return formatApprovalAmount(value);
  return value;
}

pw.Alignment _pdfLineItemAlignment(String key) {
  if (key == 'amount' || key == 'total') return pw.Alignment.centerRight;
  if (key == 'item' || key == 'purpose') return pw.Alignment.centerLeft;
  return pw.Alignment.center;
}

String _totalAmount(ApprovalDocument document) {
  final total = calculateApprovalLineItemsTotal(document.lineItems);
  return total.isEmpty ? '-' : '${formatApprovalAmount(total)}원';
}

String _sheetTitle(ApprovalDocument document) =>
    isMaterialPurchaseDocument(document)
    ? '자재구매신청서'
    : switch (document.documentLayout) {
        'expense' => '지출결의서(지급품의)',
        'hospitality' => '지출결의서(기업업무추진비)',
        'purchase' => '비품/소모품 구입신청서',
        'payroll' => '급여대장 기안서',
        _ when document.form.contains('협조') => '업 무 협 조',
        _ when document.form.contains('휴가') => '휴 가 신 청',
        _ => document.form.trim().isEmpty ? '업 무 기 안' : document.form,
      };
