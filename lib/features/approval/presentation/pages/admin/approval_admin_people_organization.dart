import 'package:flutter/services.dart';

import 'approval_admin_dependencies.dart';
import 'approval_admin_direct_leave.dart';

part 'approval_admin_employee_directory.dart';
part 'approval_admin_organization.dart';

class AdminEmployeeManagement extends ConsumerWidget {
  const AdminEmployeeManagement({
    super.key,
    required this.state,
    this.scrollController,
  });
  final ApprovalDashboardState state;
  final ScrollController? scrollController;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = MediaQuery.sizeOf(context).width < 700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '전체 직원 사원관리',
                style: mobile
                    ? TheWeTextStyle.title.copyWith(fontSize: 19)
                    : TheWeTextStyle.title,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _addEmployee(context, ref),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('직원 추가'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _EmployeeManagementDirectory(
          state: state,
          scrollController: scrollController,
          onEdit: (account) => _editEmployee(context, ref, account),
        ),
      ],
    );
  }

  Future<void> _addEmployee(
    BuildContext context,
    WidgetRef ref, {
    String initialDepartment = '',
  }) async {
    final id = TextEditingController();
    final password = TextEditingController();
    final name = TextEditingController();
    final department = TextEditingController(text: initialDepartment);
    var affiliation = '';
    final position = TextEditingController();
    final hireDate = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final annualLeave = TextEditingController(text: '0');
    final monthlyLeave = TextEditingController(text: '0');
    final remainingLeave = TextEditingController(text: '0');
    var error = '';
    var showPassword = false;
    var annualEdited = false;
    var monthlyEdited = false;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: TheWeColor.surfaceAlt,
          title: const Text('직원 추가'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: '이름'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: id,
                    decoration: const InputDecoration(labelText: '아이디'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: password,
                    obscureText: !showPassword,
                    decoration: InputDecoration(
                      labelText: '초기 비밀번호',
                      suffixIcon: IconButton(
                        tooltip: showPassword ? '비밀번호 숨기기' : '비밀번호 표시',
                        onPressed: () =>
                            setDialogState(() => showPassword = !showPassword),
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DepartmentAutocompleteField(
                    controller: department,
                    departments: state.departments,
                    readOnly: initialDepartment.isNotEmpty,
                  ),
                  const SizedBox(height: 10),
                  _AffiliationField(
                    value: affiliation,
                    onChanged: (value) =>
                        setDialogState(() => affiliation = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: position,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(labelText: '직위'),
                  ),
                  if (position.text.trim() != '실습') ...[
                    const SizedBox(height: 10),
                    TextField(
                      key: const ValueKey('employee-hire-date-field'),
                      controller: hireDate,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [_HireDateInputFormatter()],
                      onChanged: (_) {
                        annualEdited = false;
                        monthlyEdited = false;
                        _applyAutomaticLeaveForHireDate(
                          state: state,
                          hireDate: hireDate.text,
                          annualLeave: annualLeave,
                          monthlyLeave: monthlyLeave,
                          remainingLeave: remainingLeave,
                        );
                        setDialogState(() {});
                      },
                      decoration: InputDecoration(
                        labelText: '입사일',
                        hintText: 'YYYY-MM-DD',
                        helperText: _automaticLeaveSummary(
                          state,
                          hireDate.text,
                        ),
                      ),
                    ),
                    if (_showsAnnualLeave(state, hireDate.text)) ...[
                      const SizedBox(height: 10),
                      _leaveDaysField(
                        annualLeave,
                        '연차 개수',
                        helperText: '직접 입력하면 올해만 적용됩니다. 비우면 자동 계산합니다.',
                        onChanged: (_) {
                          annualEdited = true;
                          _applyRemainingLeave(
                            state: state,
                            hireDate: hireDate.text,
                            annualText: annualEdited ? annualLeave.text : null,
                            monthlyText: monthlyEdited ? monthlyLeave.text : null,
                            remainingLeave: remainingLeave,
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 10),
                    _leaveDaysField(
                      monthlyLeave,
                      '월차 개수',
                      helperText: '직접 입력하면 올해만 적용됩니다. 비우면 자동 계산합니다.',
                      onChanged: (_) {
                        monthlyEdited = true;
                        _applyRemainingLeave(
                          state: state,
                          hireDate: hireDate.text,
                          annualText: annualEdited ? annualLeave.text : null,
                          monthlyText: monthlyEdited ? monthlyLeave.text : null,
                          remainingLeave: remainingLeave,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _leaveDaysField(
                      remainingLeave,
                      '잔여 개수',
                      readOnly: true,
                      helperText: '연차·월차에서 사용·승인대기 수량을 차감해 계산됩니다.',
                    ),
                  ],
                  if (error.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        error,
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.danger,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () {
                final message = ref
                    .read(approvalDashboardControllerProvider.notifier)
                    .addEmployee(
                      id: id.text,
                      password: password.text,
                      name: name.text,
                      department: department.text,
                      affiliation: affiliation,
                      position: position.text,
                      hireDate: position.text.trim() == '실습'
                          ? ''
                          : hireDate.text,
                      isAdmin: false,
                      annualLeaveDays: annualEdited ? annualLeave.text : null,
                      monthlyLeaveDays: monthlyEdited ? monthlyLeave.text : null,
                      remainingLeaveDays: position.text.trim() == '실습'
                          ? '0'
                          : remainingLeave.text,
                    );
                if (message != null) {
                  setDialogState(() => error = message);
                  return;
                }
                Navigator.pop(context);
              },
              child: const Text('추가'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _retireEmployee(
    BuildContext context,
    WidgetRef ref,
    EmployeeAccount account,
  ) async {
    final date = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final reason = TextEditingController();
    var errorMessage = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => TheWeModalSurface(
          maxWidth: 540,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TheWeModalHeader(title: '${account.name} 퇴사 처리'),
              const SizedBox(height: 18),
              TextField(
                controller: date,
                decoration: const InputDecoration(
                  labelText: '퇴사일',
                  hintText: 'YYYY-MM-DD',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '퇴사 사유'),
              ),
              if (errorMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.danger,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              TheWeModalActions(
                primaryLabel: '퇴사 처리',
                secondaryLabel: '취소',
                primaryColor: TheWeColor.danger,
                onSecondaryPressed: () => Navigator.pop(dialogContext),
                onPrimaryPressed: () async {
                  final retiredAt = date.text.trim();
                  final retirementReason = reason.text.trim();
                  if (DateTime.tryParse(retiredAt) == null ||
                      retirementReason.isEmpty) {
                    setDialogState(
                      () => errorMessage = DateTime.tryParse(retiredAt) == null
                          ? '퇴사일을 YYYY-MM-DD 형식으로 입력해 주세요.'
                          : '퇴사 사유를 입력해 주세요.',
                    );
                    return;
                  }
                  setDialogState(() => errorMessage = '');
                  final confirmed = await showDialog<bool>(
                    context: dialogContext,
                    builder: (confirmContext) => TheWeConfirmDialog(
                      title: '퇴사 처리할까요?',
                      message:
                          '${account.name}님을 $retiredAt 퇴사 처리합니다.\n사유: $retirementReason',
                      primaryLabel: '확인',
                      secondaryLabel: '취소',
                      primaryColor: TheWeColor.danger,
                      onPrimaryPressed: () =>
                          Navigator.of(confirmContext).pop(true),
                      onSecondaryPressed: () =>
                          Navigator.of(confirmContext).pop(false),
                    ),
                  );
                  if (confirmed != true || !dialogContext.mounted) return;
                  final message = ref
                      .read(approvalDashboardControllerProvider.notifier)
                      .retireEmployee(
                        userId: account.id,
                        retiredAt: retiredAt,
                        reason: retirementReason,
                      );
                  if (message != null) {
                    showTheWeSnackBar(
                      context,
                      message: message,
                      type: TheWeSnackBarType.error,
                    );
                    return;
                  }
                  Navigator.pop(dialogContext);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _rehireEmployee(
    BuildContext context,
    WidgetRef ref,
    EmployeeAccount account,
  ) async {
    final reason = TextEditingController();
    var rehireDate = DateTime.now();
    var errorMessage = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => TheWeModalSurface(
          maxWidth: 540,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TheWeModalHeader(title: '${account.name} 재입사 처리'),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '재입사일  ${DateFormat('yyyy-MM-dd').format(rehireDate)}',
                ),
                onPressed: () async {
                  final picked = await showTheWeDatePicker(
                    dialogContext,
                    initialDate: rehireDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(DateTime.now().year + 2, 12, 31),
                    title: '재입사일 선택',
                    dialogKey: const ValueKey('employee-rehire-date-picker'),
                  );
                  if (picked != null) setDialogState(() => rehireDate = picked);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '재입사 사유'),
              ),
              if (errorMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.danger,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              TheWeModalActions(
                primaryLabel: '재입사 처리',
                secondaryLabel: '취소',
                onSecondaryPressed: () => Navigator.pop(dialogContext),
                onPrimaryPressed: () async {
                  final text = reason.text.trim();
                  if (text.isEmpty) {
                    setDialogState(() => errorMessage = '재입사 사유를 입력해 주세요.');
                    return;
                  }
                  final confirmed = await showDialog<bool>(
                    context: dialogContext,
                    builder: (confirmContext) => TheWeConfirmDialog(
                      title: '재입사 처리할까요?',
                      message:
                          '${account.name}님의 계정을 다시 사용할 수 있도록 처리합니다.\n사유: $text',
                      primaryLabel: '확인',
                      secondaryLabel: '취소',
                      onPrimaryPressed: () =>
                          Navigator.of(confirmContext).pop(true),
                      onSecondaryPressed: () =>
                          Navigator.of(confirmContext).pop(false),
                    ),
                  );
                  if (confirmed != true || !dialogContext.mounted) return;
                  final message = await ref
                      .read(approvalDashboardControllerProvider.notifier)
                      .rehireEmployee(
                        userId: account.id,
                        hireDate: DateFormat('yyyy-MM-dd').format(rehireDate),
                        reason: text,
                      );
                  if (!dialogContext.mounted) return;
                  if (message != null) {
                    setDialogState(() => errorMessage = message);
                    return;
                  }
                  Navigator.pop(dialogContext);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editEmployee(
    BuildContext context,
    WidgetRef ref,
    EmployeeAccount account,
  ) async {
    final id = TextEditingController(text: account.id);
    final name = TextEditingController(text: account.name);
    final department = TextEditingController(text: account.department);
    var affiliation = account.affiliation.trim();
    final position = TextEditingController(text: account.position);
    final hireDate = TextEditingController(text: account.hireDate);
    final annualLeave = TextEditingController(
      text: _leaveNumber(state.annualLeaveDaysFor(account)),
    );
    final monthlyLeave = TextEditingController(
      text: _leaveNumber(state.monthlyLeaveDaysFor(account)),
    );
    final remainingLeave = TextEditingController(
      text: _leaveNumber(state.remainingAnnualLeaveFor(account)),
    );
    final password = TextEditingController();
    var error = '';
    var showPassword = false;
    var annualEdited = false;
    var monthlyEdited = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: TheWeColor.surfaceAlt,
          title: Text('${account.name} 계정 수정'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(
                    key: const ValueKey('employee-id-edit-field'),
                    controller: id,
                    decoration: const InputDecoration(
                      labelText: '아이디',
                      helperText: '변경 후에는 새 아이디로 로그인합니다.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: '이름'),
                  ),
                  const SizedBox(height: 10),
                  _DepartmentAutocompleteField(
                    controller: department,
                    departments: state.departments,
                  ),
                  const SizedBox(height: 10),
                  _AffiliationField(
                    value: affiliation,
                    onChanged: (value) =>
                        setDialogState(() => affiliation = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: position,
                    decoration: const InputDecoration(labelText: '직위'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('employee-hire-date-field'),
                    controller: hireDate,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [_HireDateInputFormatter()],
                    onChanged: (_) {
                      annualEdited = false;
                      monthlyEdited = false;
                      _applyAutomaticLeaveForHireDate(
                        state: state,
                        hireDate: hireDate.text,
                        annualLeave: annualLeave,
                        monthlyLeave: monthlyLeave,
                        remainingLeave: remainingLeave,
                        account: account,
                      );
                      setDialogState(() {});
                    },
                    decoration: InputDecoration(
                      labelText: '입사일',
                      hintText: 'YYYY-MM-DD',
                      helperText: _automaticLeaveSummary(state, hireDate.text),
                    ),
                  ),
                  if (_showsAnnualLeave(state, hireDate.text)) ...[
                    const SizedBox(height: 10),
                    _leaveDaysField(
                      annualLeave,
                      '연차 개수',
                      helperText: '직접 입력하면 올해만 적용됩니다. 비우면 자동 계산합니다.',
                      onChanged: (_) {
                        annualEdited = true;
                        _applyRemainingLeave(
                          state: state,
                          hireDate: hireDate.text,
                          annualText: annualEdited ? annualLeave.text : null,
                          monthlyText: monthlyEdited ? monthlyLeave.text : null,
                          remainingLeave: remainingLeave,
                          account: account,
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  _leaveDaysField(
                    monthlyLeave,
                    '월차 개수',
                    helperText: '직접 입력하면 올해만 적용됩니다. 비우면 자동 계산합니다.',
                    onChanged: (_) {
                        monthlyEdited = true;
                        _applyRemainingLeave(
                          state: state,
                          hireDate: hireDate.text,
                          annualText: annualEdited ? annualLeave.text : null,
                          monthlyText: monthlyEdited ? monthlyLeave.text : null,
                          remainingLeave: remainingLeave,
                          account: account,
                        );
                      },
                  ),
                  const SizedBox(height: 10),
                  _leaveDaysField(
                    remainingLeave,
                    '잔여 개수',
                    readOnly: true,
                    helperText: '연차·월차에서 사용·승인대기 수량을 차감해 계산됩니다.',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: password,
                    obscureText: !showPassword,
                    decoration: InputDecoration(
                      labelText: '새 비밀번호',
                      hintText: '변경하지 않으면 비워두세요.',
                      suffixIcon: IconButton(
                        tooltip: showPassword ? '비밀번호 숨기기' : '비밀번호 표시',
                        onPressed: () =>
                            setDialogState(() => showPassword = !showPassword),
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        error,
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (account.isRetired)
              TextButton(
                key: const ValueKey('employee-rehire-button'),
                style: TextButton.styleFrom(
                  foregroundColor: TheWeColor.blue300,
                  backgroundColor: TheWeColor.blue300.withValues(alpha: .10),
                ),
                onPressed: () => _rehireEmployee(context, ref, account),
                child: const Text('재입사'),
              )
            else
              TextButton(
                key: const ValueKey('employee-retire-button'),
                style: TextButton.styleFrom(foregroundColor: TheWeColor.danger),
                onPressed: () => _retireEmployee(context, ref, account),
                child: const Text('퇴사'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () {
                final message = ref
                    .read(approvalDashboardControllerProvider.notifier)
                    .updateEmployee(
                      userId: account.id,
                      id: id.text,
                      name: name.text,
                      department: department.text,
                      affiliation: affiliation,
                      position: position.text,
                      hireDate: hireDate.text,
                      password: password.text,
                      isAdmin: account.isAdmin,
                      annualLeaveDays: annualEdited ? annualLeave.text : null,
                      monthlyLeaveDays: monthlyEdited ? monthlyLeave.text : null,
                      remainingLeaveDays: remainingLeave.text,
                    );
                if (message != null) {
                  setDialogState(() => error = message);
                  return;
                }
                Navigator.pop(context);
              },
              child: const Text('저장'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DepartmentAutocompleteField extends StatelessWidget {
  const _DepartmentAutocompleteField({
    required this.controller,
    required this.departments,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final List<String> departments;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      key: const ValueKey('employee-department-autocomplete'),
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        final options = departments
            .where((department) => department.trim().isNotEmpty)
            .where(
              (department) =>
                  query.isEmpty || department.toLowerCase().contains(query),
            )
            .toSet()
            .toList();
        options.sort((left, right) => left.compareTo(right));
        return options;
      },
      onSelected: (value) => controller.text = value,
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: TheWeColor.white,
          elevation: 12,
          shadowColor: TheWeColor.black900.withValues(alpha: .18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: TheWeColor.blue200.withValues(alpha: .7)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 6),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, index) {
                final option = options.elementAt(index);
                return InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onSelected(option),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Text(
                      option,
                      style: TheWeTextStyle.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: TheWeColor.black900,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
      fieldViewBuilder: (context, fieldController, focusNode, onSubmitted) {
        if (fieldController.text != controller.text) {
          fieldController.value = controller.value;
        }
        return TextField(
          controller: fieldController,
          focusNode: focusNode,
          readOnly: readOnly,
          onChanged: (value) {
            if (controller.text != value) controller.text = value;
          },
          onSubmitted: (_) => onSubmitted(),
          decoration: const InputDecoration(
            labelText: '부서',
            hintText: '부서명을 입력하세요.',
            prefixIcon: Icon(Icons.apartment_outlined),
            filled: true,
            fillColor: TheWeColor.white,
            contentPadding: EdgeInsets.symmetric(horizontal: 14),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: TheWeColor.blue200),
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: TheWeColor.blue300, width: 1.4),
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
        );
      },
    );
  }
}

class _AffiliationField extends StatelessWidget {
  const _AffiliationField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TheWeDropdown<String>(
    key: const ValueKey('employee-affiliation-dropdown'),
    value: value.isEmpty ? null : value,
    labelText: '소속',
    items: [
      ...employeeAffiliations,
      if (value.isNotEmpty && !employeeAffiliations.contains(value)) value,
    ],
    labelBuilder: (item) => item,
    onChanged: (item) {
      if (item != null) onChanged(item);
    },
  );
}
