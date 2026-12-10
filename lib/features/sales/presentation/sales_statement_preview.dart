import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../domain/sales_ledger_entry.dart';
import '../domain/sales_statement_notes.dart';
import '../export/sales_template_workbook.dart';

List<StatementRow> _rows(SalesStatement statement) =>
    statementRows(statement.items, billingType: statement.billingType);

const _pageWidth = 595.28;
const _pageHeight = 841.89;
const _left = 36.5;
const _contentWidth = 516.5;
const _rowsPerPage = 17;
const _rowTop = 303.234;
const _bottom = _pageHeight - 24;
const _notesHeight = 48.0;
const _accountHeight = 34.0;
const _totalHeight = 21.44;
const _totalTop = _bottom - _notesHeight - _accountHeight - _totalHeight;
const _rowHeight = (_totalTop - _rowTop) / _rowsPerPage;
const _columns = [
  37.64,
  121.402,
  260.503,
  288.903,
  317.303,
  376.469,
  435.634,
  494.799,
  553.964,
];
const _companyCenter = 426.5;
const _statementLogo = 'assets/templates/statement-logo.png';
const _statementSeal = 'assets/templates/statement-seal.png';

class StatementText {
  const StatementText(
    this.text,
    this.x,
    this.y,
    this.width,
    this.height, {
    this.size = 8.5,
    this.right = false,
    this.center = false,
    this.bold = true,
    this.red = false,
  });
  final String text;
  final double x, y, width, height, size;
  final bool right, center, bold, red;
}

class StatementShape {
  const StatementShape(this.x, this.y, this.width, this.height, this.color);
  final double x, y, width, height;
  final int color;
}

class StatementImage {
  const StatementImage(this.asset, this.x, this.y, this.width, this.height);
  final String asset;
  final double x, y, width, height;
}

int _pageCount(SalesStatement statement) {
  final rows = _rows(statement).length;
  return rows == 0 ? 1 : (rows / _rowsPerPage).ceil();
}

List<String> _pageFooterNotes(SalesStatement statement, int page) =>
    statementFooterNotes(
      _rows(
        statement,
      ).skip(page * _rowsPerPage).take(_rowsPerPage).map((row) => row.item),
      options: statement.noteOptions,
    );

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
  const StatementShape(
    _left,
    _totalTop + _totalHeight + _accountHeight,
    _contentWidth,
    .5,
    0xFFFFFFFF,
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

class SalesStatementPreview extends StatelessWidget {
  const SalesStatementPreview({
    super.key,
    required this.statement,
    required this.issued,
  });
  final SalesStatement statement;
  final DateTime issued;
  @override
  Widget build(BuildContext context) {
    final pages = _pageCount(statement);
    if (MediaQuery.sizeOf(context).width < 520) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final pageHeight = (constraints.maxWidth * _pageHeight / _pageWidth)
              .clamp(0.0, constraints.maxHeight);
          return SingleChildScrollView(
            child: Column(
              children: [
                for (var page = 0; page < pages; page++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: pageHeight,
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: _page(page),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          children: [
            for (var page = 0; page < pages; page++)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SizedBox(
                  width: 830,
                  height: 1174,
                  child: FittedBox(child: _page(page)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _page(int page) => SizedBox(
    width: _pageWidth,
    height: _pageHeight,
    child: Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Colors.white)),
        for (final s in statementPageShapes())
          Positioned(
            left: s.x,
            top: s.y,
            width: s.width,
            height: s.height,
            child: ColoredBox(color: Color(s.color)),
          ),
        for (final t in statementPageText(
          statement,
          page,
          issued,
        ).where((t) => t.text.isNotEmpty))
          Positioned(
            left: t.x,
            top: t.y,
            width: t.width,
            height: t.height,
            child: Align(
              alignment: t.right
                  ? Alignment.centerRight
                  : t.center
                  ? Alignment.center
                  : Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  t.text,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: t.size,
                    height: 1.1,
                    color: t.red ? Colors.red : Colors.black,
                    fontWeight: t.bold ? FontWeight.bold : FontWeight.w500,
                    fontFamily: 'SUIT-Variable',
                  ),
                ),
              ),
            ),
          ),
        for (final image in statementPageImages)
          Positioned(
            left: image.x,
            top: image.y,
            width: image.width,
            height: image.height,
            child: Image.asset(image.asset, fit: BoxFit.contain),
          ),
      ],
    ),
  );
}

Future<Uint8List> statementTemplatePdf(SalesStatement statement) async {
  final images = {
    for (final image in statementPageImages)
      image.asset: pw.MemoryImage(
        (await rootBundle.load(image.asset)).buffer.asUint8List(),
      ),
  };
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/SUIT-Medium.ttf'),
  );
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/SUIT-Bold.ttf'));
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: bold),
  );
  final pages = _pageCount(statement);
  final now = DateTime.now();
  for (var page = 0; page < pages; page++) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            for (final s in statementPageShapes())
              pw.Positioned(
                left: s.x,
                top: s.y,
                child: pw.Container(
                  width: s.width,
                  height: s.height,
                  color: PdfColor.fromInt(s.color),
                ),
              ),
            for (final t in statementPageText(
              statement,
              page,
              now,
            ).where((t) => t.text.isNotEmpty))
              pw.Positioned(
                left: t.x,
                top: t.y,
                child: pw.SizedBox(
                  width: t.width,
                  height: t.height,
                  child: pw.Align(
                    alignment: t.right
                        ? pw.Alignment.centerRight
                        : t.center
                        ? pw.Alignment.center
                        : pw.Alignment.centerLeft,
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: pw.Text(
                        t.text,
                        maxLines: 1,
                        softWrap: false,
                        style: pw.TextStyle(
                          fontSize: t.size,
                          color: t.red ? PdfColors.red : PdfColors.black,
                          fontWeight: t.bold
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            for (final image in statementPageImages)
              pw.Positioned(
                left: image.x,
                top: image.y,
                child: pw.Image(
                  images[image.asset]!,
                  width: image.width,
                  height: image.height,
                  fit: pw.BoxFit.contain,
                ),
              ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}
