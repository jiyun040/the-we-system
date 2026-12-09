part of 'approval_monthly_attendance.dart';

@visibleForTesting
String leaveCodeForCalendarTitle(String title, String employeeName) {
  final name = employeeName.trim();
  final type =
      (name.isNotEmpty && title.startsWith(name)
              ? title.substring(name.length)
              : title)
          .trim();
  return type.contains('반차') ? '반' : '연';
}

@visibleForTesting
String attendanceHoursCell(String code, {bool shortDay = false}) {
  final hours = _MonthlyReportTable._hoursForCode(code, shortDay: shortDay);
  if (hours > 0) return _MonthlyReportTable._formatNumber(hours);
  return code == '연' ? '-' : '';
}

const _attendanceWeekdays = ['월', '화', '수', '목', '금', '토', '일'];
const _attendanceCodeColumns = <String, String>{
  '사': '사무실',
  '현': '현장',
  '사/현': '사/현',
  '휴': '휴무',
  '연': '연차',
  '반': '반차',
};

extension _MonthlyReportActions on _MonthlyState {
  bool isFutureDay(int day) => DateUtils.dateOnly(
    DateTime(year, month, day),
  ).isAfter(DateUtils.dateOnly(DateTime.now()));

  bool isLeaveDay(EmployeeAccount employee, int day) =>
      leaveCodes.containsKey(key(employee.id, day));

  String codeFor(EmployeeAccount employee, int day) => _attendanceCode(
    date: DateTime(year, month, day),
    leaveCode: leaveCodes[key(employee.id, day)],
    savedCode: codes[key(employee.id, day)],
  );

  _MonthlyAttendanceReport get _report => _MonthlyAttendanceReport(
    year: year,
    month: month,
    dates: [for (var day = 1; day <= days; day++) DateTime(year, month, day)],
    employeeCodes: {
      for (final employee in employees)
        employee: [
          for (var day = 1; day <= days; day++) codeFor(employee, day),
        ],
    },
  );

  Widget buildReport() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final table in _report.tables) ...[
          if (table.isCodeTable) const SizedBox(height: 20),
          _MonthlyAttendanceGrid(
            table: table,
            canEdit: (employee, day) =>
                !isFutureDay(day) && !isLeaveDay(employee, day),
            onEdit: edit,
          ),
        ],
      ],
    ),
  );

  Future<void> exportPdf() async {
    final report = _report;
    final selectedGroup = group;
    try {
      final bytes = await report.toPdf();
      await FileSaver.instance.saveFile(
        name:
            '${report.year}_${report.month}_'
            '${selectedGroup == '전체' ? '' : '${selectedGroup}_'}근태관리',
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
    } catch (_) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '근태관리 기록부 PDF를 저장하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }
}

class _MonthlyAttendanceReport {
  const _MonthlyAttendanceReport({
    required this.year,
    required this.month,
    required this.dates,
    required this.employeeCodes,
  });

  final int year;
  final int month;
  final List<DateTime> dates;
  final Map<EmployeeAccount, List<String>> employeeCodes;

  List<_MonthlyReportTable> get tables {
    final monthLabel = '$month'.padLeft(2, '0');
    return [
      _MonthlyReportTable(
        year: year,
        title: '$monthLabel월 근태관리 기록부-근무시간',
        dates: dates,
        employeeCodes: employeeCodes,
        isCodeTable: false,
      ),
      _MonthlyReportTable(
        year: year,
        title: '$monthLabel월 근태관리 기록부-근무형태별',
        dates: dates,
        employeeCodes: employeeCodes,
        isCodeTable: true,
      ),
    ];
  }

  Future<Uint8List> toPdf() => _attendanceReportsToPdf([this]);
}

/// 여러 달의 기록부(월마다 위·아래 표)를 하나의 PDF로 만든다.
Future<Uint8List> _attendanceReportsToPdf(
  List<_MonthlyAttendanceReport> reports,
) async {
  final fonts = await Future.wait([
    rootBundle.load('assets/fonts/SUIT-Medium.ttf'),
    rootBundle.load('assets/fonts/SUIT-Bold.ttf'),
  ]);
  final document = pw.Document();
  final pageFormat = PdfPageFormat.a3.landscape;
  const margin = 24.0;
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(fonts[0]),
    bold: pw.Font.ttf(fonts[1]),
  );
  for (final report in reports) {
    final reportTables = report.tables;
    final scale = (pageFormat.width - margin * 2) / reportTables.last.width;
    document.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(margin),
        theme: theme,
        build: (_) => [
          for (final table in reportTables) ...[
            if (table.isCodeTable) pw.SizedBox(height: 18),
            pw.Container(
              width: table.width * scale,
              padding: const pw.EdgeInsets.only(bottom: 5),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      table.title,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.Text(
                    '${report.year}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ),
            table.toPdf(scale),
          ],
        ],
      ),
    );
  }
  return document.save();
}

class _MonthlyReportTable {
  _MonthlyReportTable({
    required this.year,
    required this.title,
    required this.dates,
    required this.employeeCodes,
    required this.isCodeTable,
  });

  final int year;
  final String title;
  final List<DateTime> dates;
  final Map<EmployeeAccount, List<String>> employeeCodes;
  final bool isCodeTable;

  late final List<String> summaryLabels = isCodeTable
      ? _attendanceCodeColumns.values.toList()
      : ['출근일수', '근무시간'];

  late final List<double> widths = [
    66,
    84,
    for (final _ in dates) 31,
    for (final _ in summaryLabels) 64,
  ];

  double get width => widths.fold(0, (sum, value) => sum + value);

  late final List<List<String>> rows = _buildRows();

  List<List<String>> _buildRows() {
    final dailyAttendance = List.filled(dates.length, 0);
    final summaryTotals = List<num>.filled(summaryLabels.length, 0);
    final employeeRows = <List<String>>[];
    for (final entry in employeeCodes.entries) {
      final employee = entry.key;
      final codes = entry.value;
      final fieldTeam = _isFieldTeamAccount(employee);
      final shortDays = [
        for (var day = 0; day < codes.length; day++)
          fieldTeam && dates[day].weekday == DateTime.saturday,
      ];
      final hours = [
        for (var day = 0; day < codes.length; day++)
          _hoursForCode(codes[day], shortDay: shortDays[day]),
      ];
      final summary = isCodeTable
          ? [
              for (final code in _attendanceCodeColumns.keys)
                codes.where((value) => value == code).length,
            ]
          : [
              hours.where((value) => value > 0).length,
              hours.fold<num>(0, (sum, value) => sum + value),
            ];
      for (var day = 0; day < hours.length; day++) {
        if (hours[day] > 0) dailyAttendance[day]++;
      }
      for (var i = 0; i < summary.length; i++) {
        summaryTotals[i] += summary[i];
      }
      employeeRows.add([
        employee.position,
        employee.name,
        ...(isCodeTable
            ? codes
            : [
                for (var day = 0; day < hours.length; day++)
                  attendanceHoursCell(codes[day], shortDay: shortDays[day]),
              ]),
        ...summary.map(_formatTotal),
      ]);
    }

    return [
      [
        '',
        '',
        ...dates.map((date) => '${date.day}'),
        for (final _ in summaryLabels) '',
      ],
      [
        '직급',
        '이름',
        ...dates.map((date) => _attendanceWeekdays[date.weekday - 1]),
        ...summaryLabels,
      ],
      ...employeeRows,
      [
        '',
        '합계',
        for (final count in dailyAttendance)
          isCodeTable ? '' : _formatTotal(count),
        ...summaryTotals.map(_formatTotal),
      ],
    ];
  }

  static num _hoursForCode(String code, {bool shortDay = false}) =>
      switch (code) {
        '사' || '현' || '사/현' => shortDay ? 3 : 7,
        '반' => shortDay ? 1.5 : 3.5,
        _ => 0,
      };

  static String _formatNumber(num value) =>
      value == value.round() ? '${value.round()}' : '$value';

  static String _formatTotal(num value) =>
      value == 0 ? '-' : _formatNumber(value);

  Color colorFor(int row, int column, String value) {
    final dayIndex = column - 2;
    final isDay = dayIndex >= 0 && dayIndex < dates.length;
    if (row < 2 && isDay && dates[dayIndex].weekday == DateTime.sunday) {
      return TheWeColor.danger;
    }
    if (isCodeTable) {
      if (row >= 2 && row < rows.length - 1 && isDay) {
        return switch (value) {
          '휴' || '연' => TheWeColor.danger,
          '반' => TheWeColor.blue300,
          _ => TheWeColor.black900,
        };
      }
      if (row == 1) {
        if (value == '휴무' || value == '연차') return TheWeColor.danger;
        if (value == '반차') return TheWeColor.blue300;
      }
    }
    return TheWeColor.black900;
  }

  pw.Table toPdf(double scale) => pw.Table(
    tableWidth: pw.TableWidth.min,
    border: pw.TableBorder.symmetric(
      inside: const pw.BorderSide(color: PdfColors.grey600, width: 0.35),
      outside: const pw.BorderSide(color: PdfColors.grey900, width: 0.8),
    ),
    columnWidths: {
      for (final (index, width) in widths.indexed)
        index: pw.FixedColumnWidth(width * scale),
    },
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      for (final (rowIndex, row) in rows.indexed)
        pw.TableRow(
          repeat: rowIndex < 2,
          decoration: rowIndex < 2 || rowIndex == rows.length - 1
              ? const pw.BoxDecoration(color: PdfColors.grey100)
              : null,
          children: [
            for (final (column, value) in row.indexed)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 3,
                ),
                child: pw.Text(
                  value,
                  textAlign: pw.TextAlign.center,
                  maxLines: 1,
                  style: pw.TextStyle(
                    color: PdfColor.fromInt(
                      colorFor(rowIndex, column, value).toARGB32(),
                    ),
                    fontSize: 8,
                    fontWeight: rowIndex < 2 || rowIndex == rows.length - 1
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}

class _MonthlyAttendanceGrid extends StatelessWidget {
  const _MonthlyAttendanceGrid({
    required this.table,
    required this.canEdit,
    required this.onEdit,
  });

  final _MonthlyReportTable table;
  final bool Function(EmployeeAccount employee, int day) canEdit;
  final void Function(EmployeeAccount employee, int day) onEdit;

  @override
  Widget build(BuildContext context) {
    final employees = table.employeeCodes.keys.toList();
    return SizedBox(
      width: table.width,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  table.title,
                  textAlign: TextAlign.center,
                  style: TheWeTextStyle.section,
                ),
              ),
              Text('${table.year}', style: TheWeTextStyle.caption),
            ],
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.symmetric(
              inside: const BorderSide(color: TheWeColor.black300, width: 0.5),
              outside: const BorderSide(color: TheWeColor.black500),
            ),
            columnWidths: {
              for (final (index, width) in table.widths.indexed)
                index: FixedColumnWidth(width),
            },
            children: [
              for (final (rowIndex, row) in table.rows.indexed)
                TableRow(
                  decoration: BoxDecoration(
                    color: rowIndex < 2 || rowIndex == table.rows.length - 1
                        ? TheWeColor.surface
                        : Colors.white,
                  ),
                  children: [
                    for (final (column, value) in row.indexed)
                      _cell(rowIndex, column, value, employees),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(
    int row,
    int column,
    String value,
    List<EmployeeAccount> employees,
  ) {
    final day = column - 1;
    final editable =
        table.isCodeTable &&
        row >= 2 &&
        row < table.rows.length - 1 &&
        day >= 1 &&
        day <= table.dates.length &&
        canEdit(employees[row - 2], day);
    final cell = Container(
      alignment: Alignment.center,
      height: 27,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TheWeTextStyle.caption.copyWith(
          fontSize: 12,
          color: table.colorFor(row, column, value),
          fontWeight: row < 2 || row == table.rows.length - 1
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    );
    if (!editable) return cell;
    final employee = employees[row - 2];
    return InkWell(
      key: ValueKey('monthly-attendance-${employee.id}-$day'),
      onTap: () => onEdit(employee, day),
      child: cell,
    );
  }
}

class _AttendanceCodeDialog extends StatefulWidget {
  const _AttendanceCodeDialog({required this.title, required this.initialCode});

  final String title;
  final String initialCode;

  @override
  State<_AttendanceCodeDialog> createState() => _AttendanceCodeDialogState();
}

class _AttendanceCodeDialogState extends State<_AttendanceCodeDialog> {
  late String? _code = _attendanceCodeColumns.containsKey(widget.initialCode)
      ? widget.initialCode
      : null;

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    maxWidth: 420,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TheWeModalHeader(
          title: widget.title,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 18),
        TheWeDropdown<String>(
          key: const ValueKey('monthly-attendance-code-dropdown'),
          value: _code,
          labelText: '근태 코드',
          hintText: '근태 코드를 선택하세요',
          items: _attendanceCodeColumns.keys.toList(),
          labelBuilder: (code) => code == _attendanceCodeColumns[code]
              ? code
              : '$code (${_attendanceCodeColumns[code]})',
          onChanged: (value) => setState(() => _code = value),
        ),
        const SizedBox(height: 24),
        TheWeModalActions(
          secondaryLabel: '취소',
          primaryLabel: '저장',
          onSecondaryPressed: () => Navigator.pop(context),
          onPrimaryPressed: _code == null
              ? null
              : () => Navigator.pop(context, _code),
        ),
      ],
    ),
  );
}
