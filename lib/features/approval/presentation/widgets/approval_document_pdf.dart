import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_step.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_input_formatters.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_material_photos.dart';

part 'approval_document_pdf_table.dart';

Future<void> exportApprovalDocumentPdf(
  BuildContext context,
  ApprovalDocument document,
) async {
  try {
    final bytes = await buildApprovalDocumentPdf(document);
    final rawName = document.title.trim().isEmpty
        ? document.form
        : document.title;
    final fileName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    await FileSaver.instance.saveFile(
      name: '${document.documentNo}_$fileName',
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
    if (context.mounted) {
      showTheWeSnackBar(context, message: '결재 문서를 PDF로 저장했습니다.');
    }
  } catch (error, stackTrace) {
    debugPrint('approval-pdf: $error\n$stackTrace');
    if (context.mounted) {
      showTheWeSnackBar(
        context,
        message: 'PDF를 만들지 못했습니다. 다시 시도해 주세요.',
        type: TheWeSnackBarType.error,
      );
    }
  }
}

Future<Uint8List> buildApprovalDocumentPdf(
  ApprovalDocument document, {
  @visibleForTesting ValueChanged<int>? onPageCount,
}) async {
  final fontData = await _loadPdfFont('assets/fonts/SUIT-Medium.ttf');
  final boldFontData = await _loadPdfFont('assets/fonts/SUIT-Bold.ttf');
  final font = pw.Font.ttf(fontData);
  final boldFont = pw.Font.ttf(boldFontData);
  final pdf = pw.Document();
  final baseTheme = pw.ThemeData.withFont(base: font, bold: boldFont);
  const baseText = pw.TextStyle(color: PdfColors.black);

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      theme: baseTheme.copyWith(
        defaultTextStyle: baseText,
        paragraphStyle: baseText,
        tableHeader: baseText,
        tableCell: baseText,
      ),
      build: (_) => _buildDocument(document),
    ),
  );
  onPageCount?.call(pdf.document.pdfPageList.pages.length);
  return pdf.save();
}

Future<ByteData> _loadPdfFont(String assetPath) async {
  try {
    return await rootBundle.load(assetPath);
  } catch (error, stackTrace) {
    debugPrint('approval-pdf-font-fallback: $error\n$stackTrace');
    return rootBundle.load('assets/fonts/SUIT-Variable.ttf');
  }
}

List<pw.Widget> _buildDocument(ApprovalDocument document) {
  final widgets = <pw.Widget>[
    pw.Text(
      _sheetTitle(document),
      style: pw.TextStyle(
        color: PdfColors.black,
        fontSize: 22,
        fontWeight: pw.FontWeight.bold,
      ),
      textAlign: pw.TextAlign.center,
    ),
    pw.SizedBox(height: 18),
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          flex: 5,
          child: _infoTable([
            ('문서번호', document.documentNo),
            ('작성일', document.draftedAt),
            ('작성부서', document.department),
            ('작성자', document.drafter),
          ]),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(flex: 6, child: _approvalLine(document.steps)),
      ],
    ),
    pw.SizedBox(height: 14),
    if (document.documentLayout == 'payroll') _wideRow('제목', document.title),
  ];

  if (document.documentLayout == 'payroll') {
    widgets.add(_wideRow('참조', document.formFields['reference'] ?? '-'));
  }

  if (document.documentLayout == 'basic' ||
      document.documentLayout == 'payroll') {
    widgets.addAll([
      _sectionHeader('상 세 내 용'),
      pw.Container(
        width: double.infinity,
        constraints: pw.BoxConstraints(
          minHeight: document.documentLayout == 'basic' ? 320 : 250,
        ),
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.black, width: .8),
        ),
        child: pw.Text(
          document.content.isEmpty ? '-' : document.content,
          style: const pw.TextStyle(
            color: PdfColors.black,
            fontSize: 11,
            lineSpacing: 3,
          ),
        ),
      ),
    ]);
    return widgets;
  }

  final columns = _columnsFor(document.documentLayout);
  final columnFlex = columns.fold<int>(0, (sum, column) => sum + column.$3);
  widgets.add(
    _flexWideRow(
      '비고',
      document.formFields['note'] ?? '-',
      labelFlex: columns.first.$3,
      valueFlex: columnFlex - columns.first.$3,
    ),
  );
  final rows = document.lineItems
      .map(
        (item) => columns
            .map((column) => _displayCell(column.$1, item[column.$1] ?? ''))
            .toList(),
      )
      .toList();
  widgets.add(
    pw.TableHelper.fromTextArray(
      headers: columns.map((column) => column.$2).toList(),
      data: rows,
      headerStyle: pw.TextStyle(
        color: PdfColors.black,
        fontWeight: pw.FontWeight.bold,
        fontSize: 9,
      ),
      cellStyle: const pw.TextStyle(color: PdfColors.black, fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
      cellAlignment: pw.Alignment.center,
      cellAlignments: {
        for (var index = 0; index < columns.length; index++)
          index: _pdfLineItemAlignment(columns[index].$1),
      },
      headerAlignments: {
        for (var index = 0; index < columns.length; index++)
          index: pw.Alignment.center,
      },
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      border: pw.TableBorder.all(color: PdfColors.black, width: .8),
      columnWidths: {
        for (var index = 0; index < columns.length; index++)
          index: pw.FlexColumnWidth(columns[index].$3.toDouble()),
      },
    ),
  );
  widgets.add(
    _flexWideRow(
      '합계',
      _totalAmount(document),
      labelFlex: columnFlex - columns.last.$3,
      valueFlex: columns.last.$3,
    ),
  );
  widgets.add(
    pw.Inseparable(
      child: pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              '위 금액을 청구하오니 결재하여 주시기 바랍니다.',
              style: const pw.TextStyle(color: PdfColors.black, fontSize: 10),
              textAlign: pw.TextAlign.center,
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              '우리기술 주식회사',
              style: pw.TextStyle(
                color: PdfColors.black,
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
  if (isMaterialPurchaseDocument(document)) {
    widgets.add(_materialPhotoPdfSection(document));
  }
  return widgets;
}

pw.Widget _materialPhotoPdfSection(ApprovalDocument document) {
  pw.Widget photo(String key, String label) {
    final bytes = materialPhotoBytes(document.formFields[key]);
    return pw.Expanded(
      child: pw.Column(
        children: [
          pw.Container(
            height: 160,
            width: double.infinity,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(border: pw.Border.all()),
            child: bytes == null
                ? pw.Text('사진 없음')
                : pw.Image(
                    pw.MemoryImage(Uint8List.fromList(bytes)),
                    fit: pw.BoxFit.contain,
                  ),
          ),
          pw.Container(
            width: double.infinity,
            alignment: pw.Alignment.center,
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(border: pw.Border.all()),
            child: pw.Text(label),
          ),
        ],
      ),
    );
  }

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.SizedBox(height: 14),
      _sectionHeader('2. 반입 및 비치 대지 (사진 대지)'),
      pw.Row(
        children: [
          photo(materialPhotoBeforeKey, '자재 반입 전'),
          pw.SizedBox(width: 8),
          photo(materialPhotoAfterKey, '자재 반입 후'),
        ],
      ),
    ],
  );
}
