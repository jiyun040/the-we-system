part of 'approval_monthly_attendance.dart';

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
