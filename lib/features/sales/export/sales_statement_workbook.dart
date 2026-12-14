part of 'sales_template_workbook.dart';

String statementRowPeriod(StatementRow row) => switch (row.kind) {
  StatementRowKind.supply =>
    '${row.item.elevator} ${row.item.installment}회 : ${salesPeriod(row.item)}',
  StatementRowKind.travel => '${row.quantity}일',
  StatementRowKind.negotiation => '',
};

String statementRowNote(StatementRow row, Set<String> options) =>
    row.kind == StatementRowKind.supply
    ? statementItemNote(row.item, options: options)
    : '';

Future<Uint8List> statementTemplateXlsx(SalesStatement statement) async {
  final bytes = await rootBundle.load('assets/templates/statement.xlsx');
  return buildStatementTemplate(
    bytes.buffer.asUint8List(),
    statement,
    DateTime.now(),
  );
}

Uint8List buildStatementTemplate(
  Uint8List template,
  SalesStatement statement,
  DateTime issued,
) {
  final book = SalesTemplateWorkbook(template);
  book.enlargeStatementFonts();
  final original = book.sheet.copy();
  final pages = <XmlDocument>[];
  final rows = statementRows(
    statement.items,
    billingType: statement.billingType,
  );
  final pageCount = rows.isEmpty ? 1 : (rows.length / 17).ceil();
  final overall = rows.fold<int>(0, (s, row) => s + row.amount + row.vat);
  for (var page = 0; page < pageCount; page++) {
    book.sheet = original.copy();
    final first = statement.items.firstOrNull;
    book.set('B4', first?.invoiceIssuerName ?? '');
    book.set('B6', statement.projectName);
    book.set('E9', _excelDate(issued));
    book.set(
      'C10',
      overall,
      formula: pageCount == 1
          ? 'G29'
          : 'SUM(${List.generate(pageCount, (i) => "'내역서 ${i + 1}'!G29").join(',')})',
    );
    if (pageCount > 1) book.set('A2', '내 역 서 (${page + 1}/$pageCount)');
    var supply = 0, tax = 0, quantity = 0;
    for (var i = 0; i < 17; i++) {
      final index = page * 17 + i;
      final r = 12 + i;
      for (var c = 0; c < 8; c++) {
        final col = String.fromCharCode(65 + c);
        book
            .cell('$col$r')
            .setAttribute('s', book.cell('${col}12').getAttribute('s')!);
      }
      if (index >= rows.length) {
        continue;
      }
      final row = rows[index];
      final amount = row.amount;
      final vat = row.vat;
      supply += amount;
      tax += vat;
      quantity += row.quantity;
      final values = <Object?>[
        row.title(index + 1),
        statementRowPeriod(row),
        row.unit,
        row.quantity,
        amount,
        vat,
        amount + vat,
        statementRowNote(row, statement.noteOptions),
      ];
      for (var c = 0; c < 8; c++) {
        book.set(
          '${String.fromCharCode(65 + c)}$r',
          values[c],
          formula: c == 5
              ? 'ROUND(E$r*0.1,0)'
              : c == 6
              ? 'E$r+F$r'
              : null,
        );
      }
    }
    for (final e in {
      'D': quantity,
      'E': supply,
      'F': tax,
      'G': supply + tax,
    }.entries) {
      book.set('${e.key}29', e.value, formula: 'SUM(${e.key}12:${e.key}28)');
    }
    final pageItems = rows.skip(page * 17).take(17).map((row) => row.item);
    final footerNotes = statementFooterNotes(
      pageItems,
      options: statement.noteOptions,
    );
    if (footerNotes.isNotEmpty) {
      book.set('A31', footerNotes.join('\n'));
      for (final column in const ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']) {
        book.color('${column}31', 'FFEAF0DF');
      }
      book.wrapText('A31', fontSize: 10, textColor: 'FFCC0000');
      book.row(31).setAttribute('ht', '48');
      book.row(31).setAttribute('customHeight', '1');
    }
    pages.add(book.sheet);
  }
  return book.export(
    sheets: pages,
    names: [
      for (var i = 0; i < pageCount; i++)
        pageCount == 1 ? '내역서' : '내역서 ${i + 1}',
    ],
    areas: List.filled(pageCount, '\$A\$1:\$H\$31'),
  );
}
