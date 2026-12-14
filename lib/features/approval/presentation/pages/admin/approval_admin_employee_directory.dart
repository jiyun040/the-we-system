part of 'approval_admin_people_organization.dart';

enum _EmployeeDirectoryMode { all, department, name, retired }

class _EmployeeManagementDirectory extends StatefulWidget {
  const _EmployeeManagementDirectory({
    required this.state,
    required this.onEdit,
    this.scrollController,
  });

  final ApprovalDashboardState state;
  final ValueChanged<EmployeeAccount> onEdit;
  final ScrollController? scrollController;

  @override
  State<_EmployeeManagementDirectory> createState() =>
      _EmployeeManagementDirectoryState();
}

class _EmployeeManagementDirectoryState
    extends State<_EmployeeManagementDirectory> {
  final _nameSearch = TextEditingController();
  _EmployeeDirectoryMode _mode = _EmployeeDirectoryMode.all;
  String? _department;

  @override
  void dispose() {
    _nameSearch.dispose();
    super.dispose();
  }

  List<EmployeeAccount> _visibleAccounts() {
    final accounts = widget.state.accounts
        .where((account) => !account.isSystemAdministrator)
        .toList();
    switch (_mode) {
      case _EmployeeDirectoryMode.all:
        return accounts..sort(compareEmployeeOrganizationOrder);
      case _EmployeeDirectoryMode.retired:
        return accounts.where((account) => account.isRetired).toList()
          ..sort(compareEmployeeOrganizationOrder);
      case _EmployeeDirectoryMode.department:
        final department = _effectiveDepartment;
        return accounts
            .where((account) => account.department.trim() == department)
            .toList()
          ..sort(compareEmployeeOrganizationOrder);
      case _EmployeeDirectoryMode.name:
        final query = _nameSearch.text.trim().toLowerCase();
        final filtered = accounts
            .where(
              (account) =>
                  query.isEmpty || account.name.toLowerCase().contains(query),
            )
            .toList();
        filtered.sort((left, right) {
          final nameComparison = left.name.compareTo(right.name);
          if (nameComparison != 0) return nameComparison;
          return left.id.compareTo(right.id);
        });
        return filtered;
    }
  }

  String get _effectiveDepartment {
    final departments = widget.state.departments;
    if (departments.contains(_department)) return _department!;
    return departments.firstOrNull ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 700;
    final accounts = _visibleAccounts();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _filterChip(
              key: const ValueKey('employee-filter-all'),
              label: '전체',
              mode: _EmployeeDirectoryMode.all,
            ),
            _filterChip(
              key: const ValueKey('employee-filter-department'),
              label: '부서별',
              mode: _EmployeeDirectoryMode.department,
            ),
            _filterChip(
              key: const ValueKey('employee-filter-name'),
              label: '이름',
              mode: _EmployeeDirectoryMode.name,
            ),
            _filterChip(
              key: const ValueKey('employee-filter-retired'),
              label: '퇴사',
              mode: _EmployeeDirectoryMode.retired,
            ),
            if (_mode == _EmployeeDirectoryMode.department)
              TheWeDropdown<String>(
                key: const ValueKey('employee-department-filter'),
                width: mobile ? 210 : 250,
                value: _effectiveDepartment.isEmpty
                    ? null
                    : _effectiveDepartment,
                items: widget.state.departments,
                labelBuilder: (department) => department,
                hintText: '부서 선택',
                onChanged: (value) => setState(() => _department = value),
              ),
            if (_mode == _EmployeeDirectoryMode.name)
              SizedBox(
                width: mobile ? 240 : 300,
                child: TextField(
                  key: const ValueKey('employee-name-filter'),
                  controller: _nameSearch,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: '이름 검색',
                    hintText: '직원 이름을 입력하세요.',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
            Text(
              '${accounts.length}명',
              key: const ValueKey('employee-filter-count'),
              style: TheWeTextStyle.caption.copyWith(
                color: TheWeColor.black500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (accounts.isEmpty)
          Container(
            key: const ValueKey('employee-filter-empty'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
            decoration: adminSurface(),
            alignment: Alignment.center,
            child: Text(
              '조건에 맞는 직원이 없습니다.',
              style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
            ),
          )
        else if (mobile)
          ...accounts.map(
            (account) => _EmployeeCard(
              key: ValueKey('employee-row-${account.id}'),
              account: account,
              state: widget.state,
              onEdit: () => widget.onEdit(account),
            ),
          )
        else
          TheWeDataTable(
            verticalScrollController: widget.scrollController,
            headers: const [
              '이름/아이디',
              '부서',
              '직위',
              '입사일',
              '근속',
              '연차',
              '월차',
              '잔여',
              '권한',
              '관리',
            ],
            columnFlexes: const [
              1.45,
              1.0,
              .75,
              .75,
              .65,
              .6,
              .6,
              .65,
              .75,
              .55,
            ],
            minWidth: 1200,
            rowColors: accounts
                .map(
                  (account) => account.isRetired
                      ? TheWeColor.danger.withValues(alpha: .08)
                      : null,
                )
                .toList(),
            rows: accounts.map((account) => _employeeRow(account)).toList(),
          ),
      ],
    );
  }

  Widget _filterChip({
    required Key key,
    required String label,
    required _EmployeeDirectoryMode mode,
  }) => ChoiceChip(
    key: key,
    label: Text(label),
    selected: _mode == mode,
    onSelected: (_) => setState(() => _mode = mode),
  );

  List<Widget> _employeeRow(EmployeeAccount account) => <Widget>[
    Column(
      key: ValueKey('employee-row-${account.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(account.name),
        const SizedBox(height: 3),
        Text(
          account.id,
          style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
        ),
        if (account.isRetired)
          Text(
            '퇴사 ${account.retiredAt} · ${account.retirementReason}',
            style: TheWeTextStyle.caption.copyWith(color: TheWeColor.danger),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    ),
    Text(account.department),
    Text(account.position),
    Text(account.hireDate.isEmpty ? '-' : account.hireDate),
    Text(
      account.position.trim() == '실습'
          ? '-'
          : widget.state.servicePeriodLabelFor(account),
    ),
    Text(
      account.position.trim() == '실습' || widget.state.isUnderOneYear(account)
          ? '-'
          : adminLeaveDays(widget.state.annualLeaveDaysFor(account)),
    ),
    Text(
      account.position.trim() == '실습'
          ? '-'
          : adminLeaveDays(widget.state.monthlyLeaveDaysFor(account)),
    ),
    Text(
      account.position.trim() == '실습'
          ? '-'
          : adminLeaveDays(widget.state.remainingAnnualLeaveFor(account)),
    ),
    Align(
      alignment: Alignment.center,
      child: Chip(
        backgroundColor: account.isAdmin
            ? TheWeColor.blueSurface
            : TheWeColor.background,
        side: BorderSide(color: TheWeColor.black300.withValues(alpha: .2)),
        label: Text(account.isAdmin ? '관리자' : '일반'),
      ),
    ),
    IconButton(
      onPressed: () => widget.onEdit(account),
      icon: const Icon(Icons.edit_outlined),
      tooltip: '계정 수정',
    ),
  ];
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    super.key,
    required this.account,
    required this.state,
    required this.onEdit,
  });

  final EmployeeAccount account;
  final ApprovalDashboardState state;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('employee-card-${account.id}'),
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: adminSurface(
      color: account.isRetired
          ? TheWeColor.danger.withValues(alpha: .08)
          : null,
    ),
    child: Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: TheWeColor.blueSurface,
              child: Text(
                account.name.substring(0, 1),
                style: TheWeTextStyle.subtitle.copyWith(
                  color: TheWeColor.blue300,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.name,
                    style: TheWeTextStyle.subtitle.copyWith(fontSize: 16),
                  ),
                  Text(
                    account.id,
                    style: TheWeTextStyle.caption.copyWith(
                      color: TheWeColor.black500,
                    ),
                  ),
                  if (account.isRetired)
                    Text(
                      '퇴사 ${account.retiredAt} · ${account.retirementReason}',
                      style: TheWeTextStyle.caption.copyWith(
                        color: TheWeColor.danger,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Chip(
              backgroundColor: account.isAdmin
                  ? TheWeColor.blueSurface
                  : TheWeColor.background,
              side: BorderSide(
                color: TheWeColor.black300.withValues(alpha: .2),
              ),
              label: Text(account.isAdmin ? '관리자' : '일반'),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: '계정 수정',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        adminDivider(height: 15),
        Row(
          children: [
            Expanded(
              child: _EmployeeInfo(label: '부서', value: account.department),
            ),
            Expanded(
              child: _EmployeeInfo(label: '직위', value: account.position),
            ),
            Expanded(
              child: _EmployeeInfo(
                label: '입사일',
                value: account.hireDate.isEmpty ? '-' : account.hireDate,
              ),
            ),
            Expanded(
              child: _EmployeeInfo(
                label: '근속',
                value: account.position.trim() == '실습'
                    ? '-'
                    : state.servicePeriodLabelFor(account),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (account.position.trim() != '실습' &&
                !state.isUnderOneYear(account))
              Expanded(
                child: _EmployeeInfo(
                  label: '연차',
                  value: adminLeaveDays(state.annualLeaveDaysFor(account)),
                ),
              ),
            if (account.position.trim() != '실습')
              Expanded(
                child: _EmployeeInfo(
                  label: '월차',
                  value: adminLeaveDays(state.monthlyLeaveDaysFor(account)),
                ),
              ),
            if (account.position.trim() != '실습')
              Expanded(
                child: _EmployeeInfo(
                  label: '잔여',
                  value: adminLeaveDays(state.remainingAnnualLeaveFor(account)),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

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
      account?.copyWith(hireDate: hireDate) ??
      _automaticLeavePreview(hireDate);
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

/// 잔여 개수를 다시 계산한다. null은 직접 입력하지 않은 항목, 빈칸은 자동 계산이다.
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
      account?.copyWith(hireDate: hireDate) ??
      _automaticLeavePreview(hireDate);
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

class _EmployeeInfo extends StatelessWidget {
  const _EmployeeInfo({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TheWeTextStyle.body.copyWith(fontSize: 13),
      ),
    ],
  );
}
