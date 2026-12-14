import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../domain/sales_ledger_entry.dart';
import '../domain/sales_statement_notes.dart';
import '../export/sales_template_workbook.dart';

part 'sales_statement_layout.dart';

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
