part of 'approval_admin_document_access.dart';

class _DocumentAccessOrganizationDialog extends StatefulWidget {
  const _DocumentAccessOrganizationDialog({
    required this.accounts,
    required this.selectedUserIds,
  });

  final List<EmployeeAccount> accounts;
  final Set<String> selectedUserIds;

  @override
  State<_DocumentAccessOrganizationDialog> createState() =>
      _DocumentAccessOrganizationDialogState();
}

class _DocumentAccessOrganizationDialogState
    extends State<_DocumentAccessOrganizationDialog> {
  late Set<String> selectedUserIds = {...widget.selectedUserIds};

  @override
  Widget build(BuildContext context) {
    final departments = <String>[];
    for (final account in widget.accounts) {
      final department = account.department.trim();
      if (department.isNotEmpty && !departments.contains(department)) {
        departments.add(department);
      }
    }
    return AlertDialog(
      key: const ValueKey('document-access-organization-dialog'),
      backgroundColor: TheWeColor.white,
      title: const Text('사용자 · 부서 선택'),
      content: SizedBox(
        width: 520,
        height: MediaQuery.sizeOf(context).height * .58,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ListView.separated(
            itemCount: departments.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final department = departments[index];
              final members = widget.accounts
                  .where((account) => account.department == department)
                  .toList();
              final selectedCount = members
                  .where((member) => selectedUserIds.contains(member.id))
                  .length;
              final allSelected =
                  members.isNotEmpty && selectedCount == members.length;
              final partiallySelected = selectedCount > 0 && !allSelected;
              return Container(
                decoration: BoxDecoration(
                  color: TheWeColor.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: TheWeColor.black300.withValues(alpha: .28),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: ValueKey('document-access-department-$department'),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                  childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  shape: const RoundedRectangleBorder(side: BorderSide.none),
                  collapsedShape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                  ),
                  leading: Icon(
                    Icons.folder_outlined,
                    color: TheWeColor.blue300,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          department,
                          style: TheWeTextStyle.body.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '$selectedCount/${members.length}명',
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.black500,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Checkbox(
                        tristate: true,
                        value: allSelected
                            ? true
                            : partiallySelected
                            ? null
                            : false,
                        activeColor: TheWeColor.blue300,
                        onChanged: (_) =>
                            _toggleDepartment(members, selected: !allSelected),
                      ),
                    ],
                  ),
                  children: members
                      .map(
                        (account) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Material(
                            color: TheWeColor.white,
                            borderRadius: BorderRadius.circular(9),
                            child: CheckboxListTile(
                              key: ValueKey(
                                'document-access-user-${account.id}',
                              ),
                              value: selectedUserIds.contains(account.id),
                              activeColor: TheWeColor.blue300,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              title: Text(account.name),
                              subtitle: Text(
                                '${account.position} · ${account.id}',
                              ),
                              onChanged: (selected) => setState(() {
                                if (selected == true) {
                                  selectedUserIds.add(account.id);
                                } else {
                                  selectedUserIds.remove(account.id);
                                }
                              }),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: TheWeColor.blue300,
            foregroundColor: TheWeColor.white,
          ),
          onPressed: () => Navigator.pop(context, selectedUserIds),
          child: const Text('저장'),
        ),
      ],
    );
  }

  void _toggleDepartment(
    List<EmployeeAccount> members, {
    required bool selected,
  }) {
    setState(() {
      if (selected) {
        selectedUserIds.addAll(members.map((member) => member.id));
      } else {
        selectedUserIds.removeAll(members.map((member) => member.id));
      }
    });
  }
}
