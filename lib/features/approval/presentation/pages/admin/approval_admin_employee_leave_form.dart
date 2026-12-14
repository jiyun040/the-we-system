part of 'approval_admin_people_organization.dart';

Widget _leaveDaysField(
  TextEditingController controller,
  String label, {
  bool readOnly = false,
  String? helperText,
  ValueChanged<String>? onChanged,
}) => TextField(
  key: ValueKey('employee-leave-field-$label'),
  controller: controller,
  readOnly: readOnly,
  onChanged: onChanged,
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
  decoration: InputDecoration(
    labelText: label,
    suffixText: '일',
    helperText: helperText,
  ),
);

String _leaveNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

class _HireDateInputFormatter extends TextInputFormatter {
  const _HireDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index == 4 || index == 6) buffer.write('-');
      buffer.write(digits[index]);
    }
    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

EmployeeAccount? _automaticLeavePreview(String hireDate) {
  if (!_isCompleteHireDate(hireDate)) return null;
  return EmployeeAccount(
    id: 'leave-preview',
    password: '',
    name: '',
    department: '',
    position: '',
    hireDate: hireDate,
  );
}

bool _isCompleteHireDate(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null || value.length != 10) return false;
  final today = DateUtils.dateOnly(DateTime.now());
  return !parsed.isAfter(today);
}

bool _showsAnnualLeave(ApprovalDashboardState state, String hireDate) {
  final preview = _automaticLeavePreview(hireDate);
  return preview != null && !state.isUnderOneYear(preview);
}

String _automaticLeaveSummary(ApprovalDashboardState state, String hireDate) {
  final preview = _automaticLeavePreview(hireDate);
  if (preview == null) return '숫자 8자리를 입력하면 연차가 자동 계산됩니다.';
  final entitlement = state.totalAnnualLeaveFor(preview);
  return '근속 ${state.servicePeriodLabelFor(preview)} · '
      '${state.leaveEntitlementLabelFor(preview)} ${adminLeaveDays(entitlement)} 자동 집계';
}

void _applyAutomaticLeaveForHireDate({
  required ApprovalDashboardState state,
  required String hireDate,
  required TextEditingController annualLeave,
  required TextEditingController monthlyLeave,
  required TextEditingController remainingLeave,
  EmployeeAccount? account,
}) {
  final preview =
      account?.copyWith(hireDate: hireDate) ?? _automaticLeavePreview(hireDate);
  if (preview == null || !_isCompleteHireDate(hireDate)) return;
  annualLeave.text = _leaveNumber(state.annualLeaveDaysFor(preview));
  final countsMonthly =
      state.isUnderOneYear(preview) ||
      preview.monthlyLeaveYear == DateTime.now().year;
  monthlyLeave.text = _leaveNumber(
    countsMonthly ? state.monthlyLeaveDaysFor(preview) : 0,
  );
  _applyRemainingLeave(
    state: state,
    hireDate: hireDate,
    remainingLeave: remainingLeave,
    account: account,
  );
}

/// 잔여 개수 재계산함
/// null은 직접 입력하지 않은 항목, 빈칸은 자동 계산
void _applyRemainingLeave({
  required ApprovalDashboardState state,
  required String hireDate,
  required TextEditingController remainingLeave,
  String? annualText,
  String? monthlyText,
  EmployeeAccount? account,
}) {
  if (!_isCompleteHireDate(hireDate)) return;
  final base =
      account?.copyWith(hireDate: hireDate) ?? _automaticLeavePreview(hireDate);
  if (base == null) return;
  final year = DateTime.now().year;
  final annual = double.tryParse(annualText?.trim() ?? '');
  final monthly = double.tryParse(monthlyText?.trim() ?? '');
  final preview = base.copyWith(
    annualLeaveDays: annual,
    annualLeaveYear: annual == null ? null : year,
    monthlyLeaveDays: monthly,
    monthlyLeaveYear: monthly == null ? null : year,
    clearAnnualLeave: annualText != null && annual == null,
    clearMonthlyLeave: monthlyText != null && monthly == null,
  );
  final used = account == null ? 0.0 : state.usedAnnualLeaveFor(account.id);
  final pending = account == null
      ? 0.0
      : state.pendingAnnualLeaveFor(account.id);
  final remaining = (state.totalAnnualLeaveFor(preview) - used - pending)
      .clamp(0.0, 365.0)
      .toDouble();
  remainingLeave.text = _leaveNumber(remaining);
}
