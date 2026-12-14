part of 'approval_admin_people_organization.dart';

extension _EditEmployeeDialog on AdminEmployeeManagement {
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
                  _PasswordField(
                    controller: password,
                    labelText: '새 비밀번호',
                    hintText: '변경하지 않으면 비워두세요.',
                    visible: showPassword,
                    onToggle: () =>
                        setDialogState(() => showPassword = !showPassword),
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _DialogError(error),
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
                      monthlyLeaveDays: monthlyEdited
                          ? monthlyLeave.text
                          : null,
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
