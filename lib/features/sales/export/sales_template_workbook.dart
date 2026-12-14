import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';
import '../domain/sales_ledger_entry.dart';
import '../domain/sales_ledger_order.dart';
import '../domain/sales_statement_notes.dart';

part 'sales_ledger_workbook.dart';
part 'sales_statement_workbook.dart';

const salesExcelMime =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
const _office =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

class SalesTemplateWorkbook {
  SalesTemplateWorkbook(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    for (final file in archive.files) {
      files[file.name] = Uint8List.fromList(file.content);
    }
    sheet = read('xl/worksheets/sheet1.xml');
    styles = read('xl/styles.xml');
  }
  final files = <String, Uint8List>{};
  late XmlDocument sheet;
  late XmlDocument styles;
  final _styleCache = <String, int>{};
  final _fontCache = <String, int>{};
  XmlDocument read(String path) => XmlDocument.parse(utf8.decode(files[path]!));
  void write(String path, XmlDocument xml) =>
      files[path] = Uint8List.fromList(utf8.encode(xml.toXmlString()));
  XmlDocument? _indexedSheet;
  XmlElement? _data;
  final _rows = <int, XmlElement>{};
  XmlElement get data {
    if (!identical(_indexedSheet, sheet)) {
      _indexedSheet = sheet;
      _data = sheet.findAllElements('sheetData').single;
      _rows.clear();
      for (final r in _data!.findElements('row')) {
        _rows[int.parse(r.getAttribute('r')!)] = r;
      }
    }
    return _data!;
  }

  void setAutoFilter(String range) {
    final children = sheet.rootElement.children;
    children.removeWhere(
      (node) => node is XmlElement && node.name.local == 'autoFilter',
    );
    children.insert(
      children.indexOf(data) + 1,
      XmlElement(XmlName.parts('autoFilter'), [
        XmlAttribute(XmlName.parts('ref'), range),
      ]),
    );
  }

  XmlElement row(int number) {
    data;
    return _rows[number]!;
  }

  XmlElement cell(String address) {
    final number = int.parse(address.replaceAll(RegExp('[A-Z]'), ''));
    final r = row(number);
    for (final cell in r.findElements('c')) {
      if (cell.getAttribute('r') == address) return cell;
    }
    final c = XmlElement(XmlName.parts('c'), [
      XmlAttribute(XmlName.parts('r'), address),
    ]);
    r.children.add(c);
    final cells = r.findElements('c').toList()
      ..sort(
        (a, b) => columnNumber(
          a.getAttribute('r')!,
        ).compareTo(columnNumber(b.getAttribute('r')!)),
      );
    r.children.clear();
    r.children.addAll(cells);
    return c;
  }

  static int columnNumber(String address) {
    var n = 0;
    for (final c in address.replaceAll(RegExp('[0-9]'), '').codeUnits) {
      n = n * 26 + c - 64;
    }
    return n;
  }

  void set(String address, Object? value, {String? formula}) {
    final c = cell(address);
    c.children.clear();
    c.removeAttribute('t');
    if (formula != null) {
      c.children.add(XmlElement(XmlName.parts('f'), [], [XmlText(formula)]));
    }
    if (value is num) {
      c.children.add(XmlElement(XmlName.parts('v'), [], [XmlText('$value')]));
    } else if (value != null && value.toString().isNotEmpty) {
      c.setAttribute('t', 'inlineStr');
      c.children.add(
        XmlElement(XmlName.parts('is'), [], [
          XmlElement(
            XmlName.parts('t'),
            [XmlAttribute(XmlName.parts('space', prefix: 'xml'), 'preserve')],
            [XmlText(value.toString())],
          ),
        ]),
      );
    }
  }

  int fillStyle(
    int base,
    String color, {
    String? textColor,
  }) => _styleCache.putIfAbsent('$base:$color:$textColor', () {
    final fills = styles.findAllElements('fills').single;
    final fillId = fills.childElements.length;
    fills.children.add(
      XmlDocument.parse(
        '<fill><patternFill patternType="solid"><fgColor rgb="$color"/><bgColor indexed="64"/></patternFill></fill>',
      ).rootElement.copy(),
    );
    fills.setAttribute('count', '${fillId + 1}');
    final xfs = styles.findAllElements('cellXfs').single;
    final style = xfs.childElements.elementAt(base).copy();
    style.setAttribute('fillId', '$fillId');
    style.setAttribute('applyFill', '1');
    if (textColor != null) {
      final fonts = styles.findAllElements('fonts').single;
      final baseFont = int.parse(style.getAttribute('fontId') ?? '0');
      final fontId = _fontCache.putIfAbsent('$baseFont:$textColor', () {
        final font = fonts.childElements.elementAt(baseFont).copy();
        font.children.removeWhere(
          (child) => child is XmlElement && child.name.local == 'color',
        );
        font.children.add(
          XmlElement(XmlName.parts('color'), [
            XmlAttribute(XmlName.parts('rgb'), textColor),
          ]),
        );
        final id = fonts.childElements.length;
        fonts.children.add(font);
        fonts.setAttribute('count', '${id + 1}');
        return id;
      });
      style.setAttribute('fontId', '$fontId');
      style.setAttribute('applyFont', '1');
    }
    final id = xfs.childElements.length;
    xfs.children.add(style);
    xfs.setAttribute('count', '${id + 1}');
    return id;
  });
  void color(String address, String value, {String? textColor}) {
    final c = cell(address);
    c.setAttribute(
      's',
      '${fillStyle(int.parse(c.getAttribute('s') ?? '0'), value, textColor: textColor)}',
    );
  }

  void wrapText(String address, {double fontSize = 9, String? textColor}) {
    final c = cell(address);
    final xfs = styles.findAllElements('cellXfs').single;
    final style = xfs.childElements
        .elementAt(int.parse(c.getAttribute('s') ?? '0'))
        .copy();
    final fonts = styles.findAllElements('fonts').single;
    final font = fonts.childElements
        .elementAt(int.parse(style.getAttribute('fontId') ?? '0'))
        .copy();
    font.findElements('sz').first.setAttribute('val', '$fontSize');
    if (textColor != null) {
      font.children.removeWhere(
        (child) => child is XmlElement && child.name.local == 'color',
      );
      font.children.add(
        XmlElement(XmlName.parts('color'), [
          XmlAttribute(XmlName.parts('rgb'), textColor),
        ]),
      );
    }
    final fontId = fonts.childElements.length;
    fonts.children.add(font);
    fonts.setAttribute('count', '${fontId + 1}');
    style.setAttribute('fontId', '$fontId');
    style.setAttribute('applyFont', '1');
    style.setAttribute('applyAlignment', '1');
    final alignment = style.findElements('alignment').firstOrNull;
    if (alignment == null) {
      style.children.add(
        XmlElement(XmlName.parts('alignment'), [
          XmlAttribute(XmlName.parts('wrapText'), '1'),
          XmlAttribute(XmlName.parts('vertical'), 'center'),
        ]),
      );
    } else {
      alignment.setAttribute('wrapText', '1');
    }
    final styleId = xfs.childElements.length;
    xfs.children.add(style);
    xfs.setAttribute('count', '${styleId + 1}');
    c.setAttribute('s', '$styleId');
  }

  void enlargeStatementFonts() {
    final fonts = styles.findAllElements('fonts').single;
    for (final font in fonts.childElements) {
      final size = font.findElements('sz').firstOrNull;
      final value = double.tryParse(size?.getAttribute('val') ?? '');
      if (size != null && value != null && value <= 8) {
        size.setAttribute('val', '${value + 1}');
      }
    }
  }

  void useLedgerTypography() {
    final fonts = styles.findAllElements('fonts').single;
    for (final font in fonts.childElements) {
      final name = font.findElements('name').firstOrNull;
      if (name != null) {
        name.setAttribute('val', 'Arial');
      } else {
        font.children.add(
          XmlElement(XmlName.parts('name'), [
            XmlAttribute(XmlName.parts('val'), 'Arial'),
          ]),
        );
      }
    }
  }

  void widenLedgerDates() {
    final columns = sheet.findAllElements('cols').single;
    for (final column in columns.findElements('col')) {
      final min = column.getAttribute('min');
      if (min == '6') {
        column.setAttribute('width', '20');
        column.setAttribute('customWidth', '1');
      } else if (min == '7' && column.getAttribute('max') == '8') {
        column.setAttribute('width', '10');
        column.setAttribute('customWidth', '1');
      }
    }
  }

  void cloneRow(XmlElement prototype, int number) {
    final copy = prototype.copy();
    copy.setAttribute('r', '$number');
    for (final c in copy.findElements('c')) {
      c.setAttribute(
        'r',
        c.getAttribute('r')!.replaceAll(RegExp('[0-9]'), '$number'),
      );
      c.children.clear();
      c.removeAttribute('t');
    }
    data.children.add(copy);
    _rows[number] = copy;
  }

  void resetOpenPosition(XmlDocument worksheet) {
    for (final view in worksheet.findAllElements('sheetView')) {
      view.setAttribute('topLeftCell', 'A1');
      final pane = view.findElements('pane').firstOrNull;
      final frozenRows = int.tryParse(pane?.getAttribute('ySplit') ?? '') ?? 0;
      final firstVisible = 'A${frozenRows + 1}';
      pane?.setAttribute('topLeftCell', firstVisible);
      for (final selection in view.findElements('selection')) {
        final active = selection.getAttribute('pane') == 'bottomLeft'
            ? firstVisible
            : 'A1';
        selection.setAttribute('activeCell', active);
        selection.setAttribute('sqref', active);
      }
    }
  }

  Uint8List export({
    required List<XmlDocument> sheets,
    required List<String> names,
    required List<String> areas,
  }) {
    write('xl/styles.xml', styles);
    final workbook = read('xl/workbook.xml');
    final list = workbook.findAllElements('sheets').single;
    list.children.clear();
    final defined = workbook.findAllElements('definedNames').single;
    defined.children.clear();
    final relations = read('xl/_rels/workbook.xml.rels');
    final types = read('[Content_Types].xml');
    relations.rootElement.children.removeWhere(
      (e) => e is XmlElement && e.getAttribute('Type') == '$_office/worksheet',
    );
    for (var i = 0; i < sheets.length; i++) {
      final n = i + 1;
      final path = 'xl/worksheets/sheet$n.xml';
      resetOpenPosition(sheets[i]);
      write(path, sheets[i]);
      final sheetRelationships = files['xl/worksheets/_rels/sheet1.xml.rels'];
      if (sheetRelationships != null) {
        files['xl/worksheets/_rels/sheet$n.xml.rels'] = sheetRelationships;
      }
      list.children.add(
        XmlElement(XmlName.parts('sheet'), [
          XmlAttribute(XmlName.parts('name'), names[i]),
          XmlAttribute(XmlName.parts('sheetId'), '$n'),
          XmlAttribute(XmlName.parts('id', prefix: 'r'), 'sheet$n'),
        ]),
      );
      relations.rootElement.children.add(
        XmlElement(XmlName.parts('Relationship'), [
          XmlAttribute(XmlName.parts('Id'), 'sheet$n'),
          XmlAttribute(XmlName.parts('Type'), '$_office/worksheet'),
          XmlAttribute(XmlName.parts('Target'), 'worksheets/sheet$n.xml'),
        ]),
      );
      defined.children.add(
        XmlElement(
          XmlName.parts('definedName'),
          [
            XmlAttribute(XmlName.parts('name'), '_xlnm.Print_Area'),
            XmlAttribute(XmlName.parts('localSheetId'), '$i'),
          ],
          [XmlText("'${names[i]}'!${areas[i]}")],
        ),
      );
      if (i > 0) {
        types.rootElement.children.add(
          XmlElement(XmlName.parts('Override'), [
            XmlAttribute(XmlName.parts('PartName'), '/$path'),
            XmlAttribute(
              XmlName.parts('ContentType'),
              'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml',
            ),
          ]),
        );
      }
    }
    write('xl/workbook.xml', workbook);
    write('xl/_rels/workbook.xml.rels', relations);
    write('[Content_Types].xml', types);
    final archive = Archive();
    for (final entry in files.entries) {
      archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}

String salesNote(SalesLedgerEntry item) =>
    item.adjustmentReason.trim().isEmpty ||
        item.note.contains(item.adjustmentReason.trim())
    ? item.note
    : [item.note, item.adjustmentReason].where((s) => s.isNotEmpty).join(' / ');
String salesPeriod(SalesLedgerEntry item) =>
    '${item.startDate == null ? "-" : DateFormat('yy-MM-dd').format(item.startDate!)} ~ ${item.endDate == null ? "사용중" : DateFormat('MM-dd').format(item.endDate!)}';
num? _excelDate(DateTime? d) => d == null
    ? null
    : DateTime.utc(
        d.year,
        d.month,
        d.day,
      ).difference(DateTime.utc(1899, 12, 30)).inDays;
