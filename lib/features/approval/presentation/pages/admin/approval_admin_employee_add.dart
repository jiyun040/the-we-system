part of 'approval_admin_people_organization.dart';

extension _AddEmployeeDialog on AdminEmployeeManagement {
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
                  _PasswordField(
                    controller: password,
                    labelText: '초기 비밀번호',
                    visible: showPassword,
                    onToggle: () =>
                        setDialogState(() => showPassword = !showPassword),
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
                            monthlyText: monthlyEdited
                                ? monthlyLeave.text
                                : null,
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
                  if (error.isNotEmpty) _DialogError(error),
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
                      monthlyLeaveDays: monthlyEdited
                          ? monthlyLeave.text
                          : null,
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
}
