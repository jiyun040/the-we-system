part of 'sales_statement_preview.dart';

const _fieldLines = [157.0, 183.0, 209.0, 235.0];

List<StatementShape> statementPageShapes() => [
  for (final y in _fieldLines) StatementShape(120, y, 140, .7, 0xFF222222),
  const StatementShape(_left, 245, _contentWidth, 20, 0xFFD6EDFA),
  const StatementShape(_left, 285, _contentWidth, 1.6, 0xFF111111),
  const StatementShape(
    _left,
    _totalTop + _totalHeight - .8,
    _contentWidth,
    .8,
    0xFF333333,
  ),
  const StatementShape(
    _left,
    _totalTop + _totalHeight,
    _contentWidth,
    _accountHeight + _notesHeight,
    0xFFEBF1DE,
  ),
];

const statementPageImages = [
  StatementImage(_statementLogo, _companyCenter - 74, 137, 30, 18.75),
  StatementImage(_statementSeal, 494, 140, 54, 52),
];

List<StatementText> _label(String chars, double lineY) {
  final y = lineY - 17;
  final letters = chars.split('');
  final step = letters.length == 1 ? 0.0 : 30 / (letters.length - 1);
  return [
    for (var i = 0; i < letters.length; i++)
      StatementText(
        letters[i],
        57 + step * i - 4,
        y,
        10,
        16,
        size: 9.5,
        center: true,
      ),
    StatementText(':', 95, y, 8, 16, size: 9.5, center: true),
  ];
}

List<StatementText> statementPageText(
  SalesStatement statement,
  int page,
  DateTime issued,
) {
  final output = <StatementText>[];
  final first = statement.items.firstOrNull;
  final money = NumberFormat('#,##0');
  final rows = _rows(statement);
  final all = rows.fold<int>(0, (s, row) => s + row.amount + row.vat);
  final pages = _pageCount(statement);
  StatementText field(String text, double lineY, {double size = 10}) =>
      StatementText(text, 121.4, lineY - 17, 138, 16, size: size);
  StatementText company(
    String text,
    double y,
    double size, {
    bool bold = false,
    double height = 11,
  }) => StatementText(
    text,
    _companyCenter - 130,
    y,
    260,
    height,
    size: size,
    bold: bold,
    center: true,
  );
  output.addAll([
    StatementText(
      pages > 1 ? '내 역 서 (${page + 1}/$pages)' : '내 역 서',
      _left,
      76,
      _contentWidth,
      30,
      size: 20,
      center: true,
    ),
    ..._label('수신', _fieldLines[0]),
    ..._label('발신', _fieldLines[1]),
    ..._label('현장명', _fieldLines[2]),
    ..._label('결제일', _fieldLines[3]),
    field(first?.invoiceIssuerName ?? '', _fieldLines[0]),
    field('우리기술㈜', _fieldLines[1]),
    field(statement.projectName, _fieldLines[2], size: 9.2),
    field('계산서 발행 후 익익월 말 일 이내', _fieldLines[3], size: 9.2),
    StatementText(
      '우리기술 주식회사',
      _companyCenter - 40,
      136,
      110,
      20,
      size: 12.5,
      bold: false,
    ),
    company(
      '등록번호 : 787-88-01517   대표이사 : 조 상 훈',
      158,
      8.6,
      bold: true,
      height: 13,
    ),
    company('본사 : 대전광역시 대덕구 신일동로 105, 304호(벤처타운장영실관)', 173, 6.8),
    company('업태 : 제조업, 정보통신업', 185, 6.8),
    company('종목 : PDAM시스템제조및공급, 응용소프트웨어개발및공급', 197, 6.8),
    company(
      'TEL 070-4334-8000   FAX 042-933-8104',
      210,
      7.4,
      bold: true,
      height: 12,
    ),
    company('e-mail : we8104@hanmail.net', 222, 7.4, bold: true, height: 12),
    const StatementText('아래 종목의 내역을 제출하오니 검토 바랍니다.', 99, 245, 210, 20, size: 9),
    StatementText(
      DateFormat('yyyy-MM-dd').format(issued),
      317.3,
      245,
      59.17,
      20,
      size: 9.2,
      center: true,
    ),
    const StatementText('내역 합계 금액(Total)', 121.4, 265, 130, 20, size: 10),
    StatementText(
      money.format(all),
      260.5,
      265,
      116,
      20,
      size: 11.2,
      right: true,
    ),
    const StatementText('원 (VAT 포함)', 380, 265, 100, 20, size: 10),
  ]);
  const headers = [
    '종  목',
    '사 용 기 간',
    '단위',
    '수량',
    '공급가',
    '세  액',
    '합  계',
    '비  고',
  ];
  for (var c = 0; c < 8; c++) {
    output.add(
      StatementText(
        headers[c],
        _columns[c],
        288,
        _columns[c + 1] - _columns[c] - 2,
        15,
        size: 8,
        center: true,
      ),
    );
  }
  var supply = 0, tax = 0, count = 0;
  for (var i = 0; i < _rowsPerPage; i++) {
    final index = page * _rowsPerPage + i;
    if (index >= rows.length) break;
    final row = rows[index];
    final amount = row.amount;
    final vat = row.vat;
    supply += amount;
    tax += vat;
    count += row.quantity;
    final values = [
      row.title(index + 1),
      statementRowPeriod(row),
      row.unit,
      '${row.quantity}',
      money.format(amount),
      money.format(vat),
      money.format(amount + vat),
      statementRowNote(row, statement.noteOptions),
    ];
    for (var c = 0; c < 8; c++) {
      output.add(
        StatementText(
          values[c],
          _columns[c],
          _rowTop + i * _rowHeight,
          _columns[c + 1] - _columns[c] - 2,
          _rowHeight,
          center: c >= 1 && c <= 6,
          red: c == 7,
          bold: c != 7,
        ),
      );
    }
  }
  output.add(
    const StatementText(
      '합        계',
      _left,
      _totalTop,
      223,
      _totalHeight - 1,
      size: 10,
      center: true,
    ),
  );
  final totals = [
    '$count',
    money.format(supply),
    money.format(tax),
    money.format(supply + tax),
  ];
  for (var c = 3; c <= 6; c++) {
    output.add(
      StatementText(
        totals[c - 3],
        _columns[c],
        _totalTop,
        _columns[c + 1] - _columns[c] - 2,
        _totalHeight - 1,
        right: true,
        size: 10,
      ),
    );
  }
  const accountTop = _totalTop + _totalHeight;
  output.addAll(const [
    StatementText('비  고', 60, accountTop, 60, _accountHeight, size: 9.5),
    StatementText(
      statementBankNote,
      200,
      accountTop,
      293,
      _accountHeight,
      size: 9,
      right: true,
    ),
  ]);
  final footerNotes = _pageFooterNotes(statement, page);
  for (var i = 0; i < footerNotes.length; i++) {
    output.add(
      StatementText(
        footerNotes[i],
        65,
        accountTop + _accountHeight + 6 + i * 12.5,
        485,
        12.5,
        size: 8.8,
        bold: false,
        red: true,
      ),
    );
  }
  return output;
}
