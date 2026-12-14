part of 'approval_admin_leave_management.dart';

class _DepartmentDirectoryDialog extends StatefulWidget {
  const _DepartmentDirectoryDialog({required this.state});

  final ApprovalDashboardState state;

  @override
  State<_DepartmentDirectoryDialog> createState() =>
      _DepartmentDirectoryDialogState();
}

class _DepartmentDirectoryDialogState
    extends State<_DepartmentDirectoryDialog> {
  final Map<String, ExpansibleController> controllers = {};

  ExpansibleController controllerFor(String department) =>
      controllers.putIfAbsent(department, ExpansibleController.new);

  void handleExpansion(String department, bool expanded) {
    if (!expanded) return;
    for (final entry in controllers.entries) {
      if (entry.key != department && entry.value.isExpanded) {
        entry.value.collapse();
      }
    }
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mobile = MediaQuery.sizeOf(context).width < 700;
    return Dialog(
      backgroundColor: TheWeColor.background,
      insetPadding: EdgeInsets.all(mobile ? 12 : 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 700),
        child: Padding(
          padding: EdgeInsets.all(mobile ? 16 : 24),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text('부서 현황', style: TheWeTextStyle.title)),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: state.departments.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final department = state.departments[index];
                    final members = state.leaveManagementAccounts
                        .where((account) => account.department == department)
                        .toList();
                    return Container(
                      decoration: adminSurface(),
                      child: ExpansionTile(
                        key: ValueKey('department-directory-$department'),
                        controller: controllerFor(department),
                        onExpansionChanged: (expanded) =>
                            handleExpansion(department, expanded),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        title: Text(department, style: TheWeTextStyle.subtitle),
                        subtitle: Text('${members.length}명'),
                        children: [
                          for (final member in members)
                            ListTile(
                              dense: mobile,
                              title: Text(member.name),
                              subtitle: Text(
                                '${member.position} · ${member.id}',
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmployeeLeaveBrowserDialog extends ConsumerStatefulWidget {
  const _EmployeeLeaveBrowserDialog({required this.initialState});

  final ApprovalDashboardState initialState;

  @override
  ConsumerState<_EmployeeLeaveBrowserDialog> createState() =>
      _EmployeeLeaveBrowserDialogState();
}

class _EmployeeLeaveBrowserDialogState
    extends ConsumerState<_EmployeeLeaveBrowserDialog> {
  EmployeeAccount? selected;

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(approvalDashboardControllerProvider).asData?.value ??
        widget.initialState;
    final account = selected;
    if (account == null) {
      return _EmployeeLeaveDirectoryDialog(
        state: state,
        onSelected: (value) => setState(() => selected = value),
      );
    }
    return AdminEmployeeLeaveOverviewDialog(
      state: state,
      account: account,
      onBack: () => setState(() => selected = null),
      onDirectLeave: () => showAdminDirectLeaveDialog(context, ref, account),
      onEditLeave: (request) =>
          showAdminEditLeaveDialog(context, ref, account, request),
      onDeleteLeave: (request) => _deleteLeave(context, request),
    );
  }

  Future<void> _deleteLeave(BuildContext context, LeaveRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => TheWeConfirmDialog(
        title: '휴가 내역을 삭제할까요?',
        message: '삭제하면 해당 휴가의 사용 일수가 잔여 휴가에 다시 반영됩니다.',
        primaryLabel: '삭제',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.pop(dialogContext, true),
        onSecondaryPressed: () => Navigator.pop(dialogContext, false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final message = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .deleteLeaveForEmployee(request.id);
    if (!context.mounted) return;
    if (message == null) {
      showTheWeSnackBar(context, message: '휴가 내역이 삭제되었습니다.');
    } else {
      showTheWeSnackBar(
        context,
        message: message,
        type: TheWeSnackBarType.error,
      );
    }
  }
}

class _EmployeeLeaveDirectoryDialog extends StatefulWidget {
  const _EmployeeLeaveDirectoryDialog({required this.state, this.onSelected});

  final ApprovalDashboardState state;
  final ValueChanged<EmployeeAccount>? onSelected;

  @override
  State<_EmployeeLeaveDirectoryDialog> createState() =>
      _EmployeeLeaveDirectoryDialogState();
}

class _EmployeeLeaveDirectoryDialogState
    extends State<_EmployeeLeaveDirectoryDialog> {
  final _verticalScrollController = ScrollController();
  _EmployeeLeaveDirectoryMode _mode = _EmployeeLeaveDirectoryMode.all;
  String? _department;

  @override
  void dispose() {
    _verticalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 700;
    final departments = widget.state.departments.toList();
    final selectedDepartment = departments.contains(_department)
        ? _department
        : departments.firstOrNull;
    final orderedAccounts =
        widget.state.leaveManagementAccounts
            .where(
              (account) =>
                  _mode == _EmployeeLeaveDirectoryMode.all ||
                  account.department.trim() == selectedDepartment,
            )
            .toList()
          ..sort((left, right) {
            final leftDate = DateTime.tryParse(left.hireDate);
            final rightDate = DateTime.tryParse(right.hireDate);
            if (leftDate == null && rightDate == null) return 0;
            if (leftDate == null) return 1;
            if (rightDate == null) return -1;
            final date = leftDate.compareTo(rightDate);
            return date == 0 ? left.name.compareTo(right.name) : date;
          });
    return Dialog(
      backgroundColor: TheWeColor.surfaceAlt,
      insetPadding: EdgeInsets.all(mobile ? 12 : 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 720),
        child: Padding(
          padding: EdgeInsets.all(mobile ? 16 : 24),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('전체 직원 연차 현황', style: TheWeTextStyle.title),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    tooltip: '닫기',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('employee-leave-filter-all'),
                      label: const Text('전체'),
                      selected: _mode == _EmployeeLeaveDirectoryMode.all,
                      onSelected: (_) => setState(
                        () => _mode = _EmployeeLeaveDirectoryMode.all,
                      ),
                    ),
                    ChoiceChip(
                      key: const ValueKey('employee-leave-filter-department'),
                      label: const Text('부서별'),
                      selected: _mode == _EmployeeLeaveDirectoryMode.department,
                      onSelected: (_) => setState(
                        () => _mode = _EmployeeLeaveDirectoryMode.department,
                      ),
                    ),
                    if (_mode == _EmployeeLeaveDirectoryMode.department)
                      TheWeDropdown<String>(
                        key: const ValueKey('employee-leave-department-filter'),
                        width: mobile ? 180 : 220,
                        value: selectedDepartment,
                        items: departments,
                        labelBuilder: (value) => value,
                        onChanged: (value) =>
                            setState(() => _department = value),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: mobile
                    ? ListView.separated(
                        itemCount: orderedAccounts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final account = orderedAccounts[index];
                          return ListTile(
                            tileColor: TheWeColor.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: TheWeColor.black300.withValues(
                                  alpha: .25,
                                ),
                              ),
                            ),
                            title: Text(account.name),
                            subtitle: Text(
                              '${account.position} · ${account.department}',
                            ),
                            trailing: Text(
                              '${widget.state.isUnderOneYear(account) ? '월차' : '연차'} 잔여 ${adminLeaveDays(widget.state.remainingAnnualLeaveFor(account))}',
                            ),
                            onTap: widget.onSelected == null
                                ? null
                                : () => widget.onSelected!(account),
                          );
                        },
                      )
                    : Scrollbar(
                        controller: _verticalScrollController,
                        thumbVisibility: true,
                        notificationPredicate: (notification) =>
                            notification.depth == 0,
                        child: SingleChildScrollView(
                          key: const ValueKey(
                            'employee-leave-directory-scroll',
                          ),
                          controller: _verticalScrollController,
                          child: TheWeDataTable(
                            verticalScrollController: _verticalScrollController,
                            headers: const ['이름', '직급', '부서', '연차 현황'],
                            columnFlexes: const [1.4, 1.1, 1.5, 2.4],
                            minWidth: 860,
                            rows: orderedAccounts.map((account) {
                              final total = widget.state.totalAnnualLeaveFor(
                                account,
                              );
                              final used = widget.state.usedAnnualLeaveFor(
                                account.id,
                              );
                              final pending = widget.state
                                  .pendingAnnualLeaveFor(account.id);
                              return <Widget>[
                                widget.onSelected == null
                                    ? Text(account.name)
                                    : TextButton(
                                        onPressed: () =>
                                            widget.onSelected!(account),
                                        child: Text(account.name),
                                      ),
                                Text(account.position),
                                Text(account.department),
                                Text(
                                  '${widget.state.isUnderOneYear(account) ? '월차' : '연차'} ${adminLeaveDays(total)} · 사용 ${adminLeaveDays(used)} · 대기 ${adminLeaveDays(pending)} · 잔여 ${adminLeaveDays(widget.state.remainingAnnualLeaveFor(account))}',
                                  textAlign: TextAlign.center,
                                ),
                              ];
                            }).toList(),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
