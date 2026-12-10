part of 'approval_admin_people_organization.dart';

class AdminOrganizationManagement extends ConsumerWidget {
  const AdminOrganizationManagement({super.key, required this.state});
  final ApprovalDashboardState state;
  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    key: const ValueKey('admin-organization-page'),
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('조직도 및 부서 관리', style: TheWeTextStyle.title)),
            OutlinedButton.icon(
              key: const ValueKey('add-department-button'),
              onPressed: () => addAdminDepartment(context, ref),
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('부서 추가'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '부서 순서를 변경하고 구성원을 추가·수정·삭제할 수 있으며 전자결재 부서 문서함에 자동 연결됩니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth > 980
                ? 980.0
                : constraints.maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: state.departments.asMap().entries.map((entry) {
                final index = entry.key;
                final department = entry.value;
                final protectsHeadcount = department == '대표이사';
                final members =
                    state.leaveManagementAccounts
                        .where((account) => account.department == department)
                        .toList()
                      ..sort(compareEmployeeOrganizationOrder);
                return Container(
                  key: ValueKey('department-card-$department'),
                  width: width,
                  padding: const EdgeInsets.all(20),
                  decoration: adminSurface(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.folder_shared_outlined,
                            color: TheWeColor.blue300,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              department,
                              style: TheWeTextStyle.subtitle,
                            ),
                          ),
                          _DepartmentOrderButtons(
                            department: department,
                            canMoveUp: index > 0,
                            canMoveDown: index < state.departments.length - 1,
                            onMove: (offset) => ref
                                .read(
                                  approvalDashboardControllerProvider.notifier,
                                )
                                .moveDepartment(department, offset),
                          ),
                          Chip(label: Text('${members.length}명')),
                          if (!protectsHeadcount)
                            IconButton(
                              onPressed: () =>
                                  AdminEmployeeManagement(
                                    state: state,
                                  )._addEmployee(
                                    context,
                                    ref,
                                    initialDepartment: department,
                                  ),
                              icon: const Icon(
                                Icons.person_add_alt_outlined,
                                size: 19,
                              ),
                              tooltip: '$department 구성원 추가',
                            ),
                          IconButton(
                            onPressed: () =>
                                renameAdminDepartment(context, ref, department),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            tooltip: '부서명 수정',
                          ),
                          IconButton(
                            onPressed: () => deleteAdminDepartment(
                              context,
                              ref,
                              department,
                              members,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 19),
                            tooltip: '부서 삭제',
                          ),
                        ],
                      ),
                      adminDivider(height: 26),
                      if (members.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '소속 구성원이 없습니다.',
                            style: TheWeTextStyle.body.copyWith(
                              color: TheWeColor.black500,
                            ),
                          ),
                        ),
                      ...members.map(
                        (member) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: CircleAvatar(
                            child: Text(member.name.substring(0, 1)),
                          ),
                          title: Text(member.name),
                          subtitle: Text('${member.position} · ${member.id}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => AdminEmployeeManagement(
                                  state: state,
                                )._editEmployee(context, ref, member),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                tooltip: '${member.name} 정보 수정',
                              ),
                              if (!protectsHeadcount)
                                IconButton(
                                  onPressed: () =>
                                      deleteAdminEmployee(context, ref, member),
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                    size: 18,
                                  ),
                                  tooltip: '${member.name} 구성원 삭제',
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    ),
  );
}

class _DepartmentOrderButtons extends StatelessWidget {
  const _DepartmentOrderButtons({
    required this.department,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMove,
  });

  final String department;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(
          key: ValueKey('move-department-up-$department'),
          icon: Icons.keyboard_arrow_up,
          tooltip: '$department 위로 이동',
          onPressed: canMoveUp ? () => onMove(-1) : null,
        ),
        _button(
          key: ValueKey('move-department-down-$department'),
          icon: Icons.keyboard_arrow_down,
          tooltip: '$department 아래로 이동',
          onPressed: canMoveDown ? () => onMove(1) : null,
        ),
      ],
    ),
  );

  Widget _button({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) => IconButton(
    key: key,
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
    tooltip: tooltip,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 28, height: 26),
    visualDensity: VisualDensity.compact,
  );
}

Future<void> addAdminDepartment(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _DepartmentNameDialog(
      title: '부서 추가',
      actionLabel: '추가',
      onSave: (name) => ref
          .read(approvalDashboardControllerProvider.notifier)
          .addDepartment(name),
    ),
  );
}

Future<void> renameAdminDepartment(
  BuildContext context,
  WidgetRef ref,
  String department,
) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _DepartmentNameDialog(
      title: '부서명 수정',
      actionLabel: '저장',
      initialName: department,
      onSave: (nextName) => ref
          .read(approvalDashboardControllerProvider.notifier)
          .renameDepartment(department, nextName),
    ),
  );
}

Future<void> deleteAdminDepartment(
  BuildContext context,
  WidgetRef ref,
  String department,
  List<EmployeeAccount> members,
) async {
  if (members.isNotEmpty) {
    showTheWeSnackBar(
      context,
      message: '소속 구성원을 이동하거나 삭제한 뒤 부서를 삭제해 주세요.',
      type: TheWeSnackBarType.error,
    );
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: TheWeColor.surfaceAlt,
      title: const Text('부서 삭제'),
      content: Text('$department 부서를 삭제할까요?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(backgroundColor: TheWeColor.danger),
          child: const Text('삭제'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final message = ref
      .read(approvalDashboardControllerProvider.notifier)
      .deleteDepartment(department);
  if (message != null) {
    showTheWeSnackBar(context, message: message, type: TheWeSnackBarType.error);
  }
}

Future<void> deleteAdminEmployee(
  BuildContext context,
  WidgetRef ref,
  EmployeeAccount employee,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: TheWeColor.surfaceAlt,
      title: const Text('구성원 삭제'),
      content: Text('${employee.name}님의 계정을 비활성화하고 조직도에서 제외할까요?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(backgroundColor: TheWeColor.danger),
          child: const Text('삭제'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final message = ref
      .read(approvalDashboardControllerProvider.notifier)
      .deleteEmployee(employee.id);
  if (message != null) {
    showTheWeSnackBar(context, message: message, type: TheWeSnackBarType.error);
  }
}

class _DepartmentNameDialog extends StatefulWidget {
  const _DepartmentNameDialog({
    required this.title,
    required this.actionLabel,
    required this.onSave,
    this.initialName = '',
  });

  final String title;
  final String actionLabel;
  final String initialName;
  final String? Function(String nextName) onSave;

  @override
  State<_DepartmentNameDialog> createState() => _DepartmentNameDialogState();
}

class _DepartmentNameDialogState extends State<_DepartmentNameDialog> {
  late final TextEditingController _controller;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: TheWeColor.surfaceAlt,
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('department-name-field'),
          controller: _controller,
          autofocus: true,
          onSubmitted: (_) {
            final message = widget.onSave(_controller.text);
            if (message != null) {
              setState(() => _error = message);
              return;
            }
            Navigator.pop(context);
          },
          decoration: InputDecoration(
            labelText: '부서명',
            errorText: _error.isEmpty ? null : _error,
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
            final message = widget.onSave(_controller.text);
            if (message != null) {
              setState(() => _error = message);
              return;
            }
            Navigator.pop(context);
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
