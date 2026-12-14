part of 'approval_dashboard_admin_actions.dart';

extension ApprovalDashboardDepartmentActions on ApprovalDashboardController {
  String? renameDepartment(String currentName, String nextName) {
    final normalized = nextName.trim();
    if (normalized.isEmpty) return '변경할 부서명을 입력해 주세요.';
    final current = currentDashboardState;
    if (current == null) return '조직 정보를 불러오지 못했습니다.';
    if (normalized != currentName && current.departments.contains(normalized)) {
      return '이미 사용 중인 부서명입니다.';
    }
    final accounts = current.accounts
        .map(
          (account) => account.department == currentName
              ? account.copyWith(department: normalized)
              : account,
        )
        .toList();
    final currentUser = current.currentUser == null
        ? null
        : accounts
                  .where((account) => account.id == current.currentUser!.id)
                  .firstOrNull ??
              current.currentUser;
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        accounts: accounts,
        organizationDepartments: value.organizationDepartments
            .map((name) => name == currentName ? normalized : name)
            .toSet()
            .toList(),
        currentUser: currentUser,
        selectedOrgDepartment: value.selectedOrgDepartment == currentName
            ? normalized
            : value.selectedOrgDepartment,
        leaveApprovalLines: {
          for (final entry in value.leaveApprovalLines.entries)
            (entry.key == currentName ? normalized : entry.key): entry.value,
        },
      ),
    );
    syncRemote(() => api.renameDepartment(currentName, normalized));
    return null;
  }

  String? addDepartment(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty) return '추가할 부서명을 입력해 주세요.';
    final current = currentDashboardState;
    if (current == null) return '조직 정보를 불러오지 못했습니다.';
    if (current.departments.contains(normalized)) return '이미 사용 중인 부서명입니다.';
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        organizationDepartments: [...value.organizationDepartments, normalized],
      ),
    );
    syncRemote(() => api.createDepartment(normalized));
    return null;
  }

  void moveDepartment(String name, int offset) {
    final current = currentDashboardState;
    if (current == null) return;
    final reordered = current.reorderedDepartments(name, offset);
    if (reordered.indexOf(name) == current.departments.indexOf(name)) return;
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(organizationDepartments: reordered),
    );
    syncRemote(() => api.reorderDepartments(reordered));
  }

  String? deleteDepartment(String name) {
    final current = currentDashboardState;
    if (current == null) return '조직 정보를 불러오지 못했습니다.';
    if (!current.departments.contains(name)) return '삭제할 부서를 찾지 못했습니다.';
    if (current.accounts.any((account) => account.department == name)) {
      return '소속 직원이 있는 부서는 삭제할 수 없습니다.';
    }
    final remainingDepartments = current.departments
        .where((department) => department != name)
        .toList();
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        organizationDepartments: value.organizationDepartments
            .where((department) => department != name)
            .toList(),
        selectedOrgDepartment: value.selectedOrgDepartment == name
            ? (remainingDepartments.firstOrNull ?? '')
            : value.selectedOrgDepartment,
        clearSelectedOrgUser: value.selectedOrgDepartment == name,
        leaveApprovalLines: {
          for (final entry in value.leaveApprovalLines.entries)
            if (entry.key != name) entry.key: entry.value,
        },
      ),
    );
    syncRemote(() => api.deleteDepartment(name));
    return null;
  }
}
