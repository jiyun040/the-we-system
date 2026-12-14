part of 'approval_dashboard_admin_actions.dart';

/// 사원·부서 관리 작업
extension ApprovalDashboardEmployeeActions on ApprovalDashboardController {
  String? updateEmployee({
    required String userId,
    required String department,
    String affiliation = '',
    required String position,
    required String hireDate,
    String? id,
    String? name,
    String? password,
    bool? isAdmin,
    String? annualLeaveDays,
    String? monthlyLeaveDays,
    String? remainingLeaveDays,
  }) {
    final current = currentDashboardState;
    if (current == null) return '직원 정보를 불러오지 못했습니다.';
    final account = current.accounts
        .where((item) => item.id == userId)
        .firstOrNull;
    if (account == null) return '수정할 직원을 찾지 못했습니다.';
    final normalizedId = (id ?? account.id).trim();
    final normalizedName = (name ?? account.name).trim();
    final normalizedDepartment = department.trim();
    final normalizedAffiliation = affiliation.trim();
    final normalizedPosition = position.trim();
    final normalizedHireDate = hireDate.trim();
    if ([
      normalizedId,
      normalizedName,
      normalizedDepartment,
      normalizedPosition,
      normalizedHireDate,
    ].any((value) => value.isEmpty)) {
      return '필수 항목을 모두 입력해 주세요.';
    }
    if (!RegExp(r'^[a-zA-Z0-9@.+_-]+$').hasMatch(normalizedId)) {
      return '아이디는 영문, 숫자와 @/./+/-/_만 사용할 수 있습니다.';
    }
    if (current.accounts.any(
      (item) =>
          item.id != userId &&
          item.id.toLowerCase() == normalizedId.toLowerCase(),
    )) {
      return '이미 사용 중인 아이디입니다.';
    }
    if (DateTime.tryParse(normalizedHireDate) == null) {
      return '입사일을 YYYY-MM-DD 형식으로 입력해 주세요.';
    }
    // null은 변경 없음, 빈 문자열은 자동 계산으로
    final clearAnnual = annualLeaveDays?.trim().isEmpty == true;
    final clearMonthly = monthlyLeaveDays?.trim().isEmpty == true;
    final annualDays = double.tryParse(annualLeaveDays?.trim() ?? '');
    final monthlyDays = double.tryParse(monthlyLeaveDays?.trim() ?? '');
    final leaveYear = DateTime.now().year;
    final remainingDays = remainingLeaveDays == null
        ? null
        : double.tryParse(remainingLeaveDays.trim());
    if ((annualLeaveDays != null &&
            !clearAnnual &&
            !_validLeaveDays(annualDays)) ||
        (monthlyLeaveDays != null &&
            !clearMonthly &&
            !_validLeaveDays(monthlyDays)) ||
        (remainingLeaveDays != null && !_validLeaveDays(remainingDays))) {
      return '연차, 월차, 잔여 개수는 0일 이상 365일 이하로 입력해 주세요.';
    }
    final preview = account.copyWith(
      hireDate: normalizedHireDate,
      annualLeaveDays: annualDays,
      monthlyLeaveDays: monthlyDays,
      annualLeaveYear: annualDays == null ? null : leaveYear,
      monthlyLeaveYear: monthlyDays == null ? null : leaveYear,
      clearAnnualLeave: clearAnnual,
      clearMonthlyLeave: clearMonthly,
    );
    final adjustment = remainingDays == null
        ? account.leaveBalanceAdjustment
        : remainingDays -
              (current.totalAnnualLeaveFor(preview) -
                  current.usedAnnualLeaveFor(userId) -
                  current.pendingAnnualLeaveFor(userId));
    setApprovalDashboardState(this, (value) {
      final accounts = value.accounts.map((account) {
        if (account.id != userId) return account;
        return account.copyWith(
          id: normalizedId,
          name: normalizedName,
          department: normalizedDepartment,
          affiliation: normalizedAffiliation,
          position: normalizedPosition,
          hireDate: normalizedHireDate,
          password: password?.trim().isEmpty == true ? null : password?.trim(),
          isAdmin: account.isAdmin,
          annualLeaveDays: preview.annualLeaveDays,
          monthlyLeaveDays: preview.monthlyLeaveDays,
          annualLeaveYear: preview.annualLeaveYear,
          monthlyLeaveYear: preview.monthlyLeaveYear,
          clearAnnualLeave: clearAnnual,
          clearMonthlyLeave: clearMonthly,
          leaveBalanceAdjustment: adjustment,
        );
      }).toList();
      final currentUser = value.currentUser?.id == userId
          ? accounts.where((account) => account.id == normalizedId).first
          : value.currentUser;
      final leaveRequests = value.leaveRequests
          .map(
            (request) => request.userId == userId
                ? request.copyWith(
                    userId: normalizedId,
                    approvalLine: [
                      for (final step in request.approvalLine)
                        step.copyWith(
                          userId: step.userId == userId
                              ? normalizedId
                              : step.userId,
                        ),
                    ],
                  )
                : request.copyWith(
                    approvalLine: [
                      for (final step in request.approvalLine)
                        step.copyWith(
                          userId: step.userId == userId
                              ? normalizedId
                              : step.userId,
                        ),
                    ],
                  ),
          )
          .toList();
      final templates = value.formTemplates
          .map(
            (template) => template.copyWith(
              receivers: _replaceUserId(
                template.receivers,
                userId,
                normalizedId,
              ),
              references: _replaceUserId(
                template.references,
                userId,
                normalizedId,
              ),
              viewers: _replaceUserId(template.viewers, userId, normalizedId),
              publicReceivers: _replaceUserId(
                template.publicReceivers,
                userId,
                normalizedId,
              ),
              approvalLines: [
                for (final line in template.approvalLines)
                  ApprovalLinePreset(
                    id: line.id,
                    name: line.name,
                    userIds: _replaceUserId(line.userIds, userId, normalizedId),
                  ),
              ],
            ),
          )
          .toList();
      final documents = value.documents
          .map(
            (document) => document.copyWith(
              receivers: _replaceUserId(
                document.receivers,
                userId,
                normalizedId,
              ),
              references: _replaceUserId(
                document.references,
                userId,
                normalizedId,
              ),
              viewers: _replaceUserId(document.viewers, userId, normalizedId),
              publicReceivers: _replaceUserId(
                document.publicReceivers,
                userId,
                normalizedId,
              ),
            ),
          )
          .toList();
      final viewerIds = {
        for (final entry in value.documentCategoryViewerIds.entries)
          entry.key: {
            for (final id in entry.value) id == userId ? normalizedId : id,
          },
      };
      final leaveApprovalLines = {
        for (final entry in value.leaveApprovalLines.entries)
          entry.key: _replaceUserId(entry.value, userId, normalizedId),
      };
      return value.copyWith(
        accounts: accounts,
        currentUser: currentUser,
        selectedOrgUserId: value.selectedOrgUserId == userId
            ? normalizedId
            : value.selectedOrgUserId,
        leaveRequests: leaveRequests,
        formTemplates: templates,
        documents: documents,
        documentCategoryViewerIds: viewerIds,
        leaveApprovalLines: leaveApprovalLines,
      );
    });
    syncRemote(() {
      final payload = <String, dynamic>{
        'id': normalizedId,
        'name': normalizedName,
        'department': normalizedDepartment,
        'affiliation': normalizedAffiliation,
        'position': normalizedPosition,
        'hireDate': normalizedHireDate,
        if (password?.trim().isNotEmpty == true) 'password': password!.trim(),
        'leaveBalanceAdjustment': adjustment,
      };
      if (annualLeaveDays != null) {
        payload['annualLeaveDays'] = annualDays;
        payload['annualLeaveYear'] = annualDays == null ? null : leaveYear;
      }
      if (monthlyLeaveDays != null) {
        payload['monthlyLeaveDays'] = monthlyDays;
        payload['monthlyLeaveYear'] = monthlyDays == null ? null : leaveYear;
      }
      return api.updateEmployee(userId, payload);
    });
    return null;
  }

  String? deleteEmployee(String userId) {
    final current = currentDashboardState;
    if (current == null) return '직원 정보를 불러오지 못했습니다.';
    if (current.currentUser?.id == userId) return '현재 로그인한 계정은 삭제할 수 없습니다.';
    if (!current.accounts.any((account) => account.id == userId)) {
      return '삭제할 직원을 찾지 못했습니다.';
    }
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        accounts: value.accounts
            .where((account) => account.id != userId)
            .toList(),
        clearSelectedOrgUser: value.selectedOrgUserId == userId,
      ),
    );
    syncRemote(() => api.deleteEmployee(userId));
    return null;
  }

  String? retireEmployee({
    required String userId,
    required String retiredAt,
    required String reason,
  }) {
    final current = currentDashboardState;
    if (current == null) return '직원 정보를 불러오지 못했습니다.';
    final account = current.accounts
        .where((item) => item.id == userId)
        .firstOrNull;
    if (account == null) return '퇴사 처리할 직원을 찾지 못했습니다.';
    if (DateTime.tryParse(retiredAt) == null) {
      return '퇴사일을 YYYY-MM-DD 형식으로 입력해 주세요.';
    }
    if (reason.trim().isEmpty) return '퇴사 사유를 입력해 주세요.';
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        accounts: value.accounts
            .map(
              (item) => item.id == userId
                  ? item.copyWith(
                      retiredAt: retiredAt.trim(),
                      retirementReason: reason.trim(),
                    )
                  : item,
            )
            .toList(),
      ),
    );
    syncRemote(
      () => api.updateEmployee(userId, {
        'retiredAt': retiredAt.trim(),
        'retirementReason': reason.trim(),
      }),
    );
    return null;
  }

  Future<String?> rehireEmployee({
    required String userId,
    required String hireDate,
    required String reason,
  }) async {
    final current = currentDashboardState;
    final account = current?.accounts
        .where((item) => item.id == userId)
        .firstOrNull;
    if (account == null) return '재입사 처리할 직원을 찾지 못했습니다.';
    if (reason.trim().isEmpty) return '재입사 사유를 입력해 주세요.';
    if (DateTime.tryParse(hireDate) == null) {
      return '재입사일을 YYYY-MM-DD 형식으로 입력해 주세요.';
    }
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        accounts: value.accounts
            .map(
              (item) => item.id == userId
                  ? item.copyWith(
                      clearRetirement: true,
                      hireDate: hireDate.trim(),
                      retirementReason: reason.trim(),
                    )
                  : item,
            )
            .toList(),
      ),
    );
    try {
      await api.updateEmployee(userId, {
        'retiredAt': null,
        'retirementReason': reason.trim(),
        'hireDate': hireDate.trim(),
      });
      return null;
    } catch (error) {
      await reloadRemoteState();
      return userFacingErrorMessage(error, fallback: '재입사 처리에 실패했습니다.');
    }
  }

  String? addEmployee({
    required String id,
    required String password,
    required String name,
    required String department,
    String affiliation = '',
    required String position,
    required String hireDate,
    required bool isAdmin,
    String? annualLeaveDays,
    String? monthlyLeaveDays,
    required String remainingLeaveDays,
  }) {
    final current = currentDashboardState;
    if (current == null) return '직원 정보를 불러오지 못했습니다.';
    final normalizedId = id.trim();
    final isIntern = position.trim() == '실습';
    if ([
      normalizedId,
      password.trim(),
      name.trim(),
      department.trim(),
      position.trim(),
      if (!isIntern) hireDate.trim(),
    ].any((value) => value.isEmpty)) {
      return '모든 항목을 입력해 주세요.';
    }
    if (current.accounts.any((account) => account.id == normalizedId)) {
      return '이미 사용 중인 아이디입니다.';
    }
    if (!isIntern && DateTime.tryParse(hireDate.trim()) == null) {
      return '입사일을 YYYY-MM-DD 형식으로 입력해 주세요.';
    }
    // 직접 입력하지 않은 항목은 비워 자동 계산
    final annualText = isIntern ? '' : (annualLeaveDays?.trim() ?? '');
    final monthlyText = isIntern ? '' : (monthlyLeaveDays?.trim() ?? '');
    final annualDays = double.tryParse(annualText);
    final monthlyDays = double.tryParse(monthlyText);
    final leaveYear = DateTime.now().year;
    final remainingDays = isIntern
        ? 0.0
        : double.tryParse(remainingLeaveDays.trim());
    if ((annualText.isNotEmpty && !_validLeaveDays(annualDays)) ||
        (monthlyText.isNotEmpty && !_validLeaveDays(monthlyDays)) ||
        !_validLeaveDays(remainingDays)) {
      return '연차, 월차, 잔여 개수는 0일 이상 365일 이하로 입력해 주세요.';
    }
    final preview = EmployeeAccount(
      id: normalizedId,
      password: password.trim(),
      name: name.trim(),
      department: department.trim(),
      affiliation: affiliation.trim(),
      position: position.trim(),
      hireDate: isIntern ? '' : hireDate.trim(),
      isAdmin: false,
      annualLeaveDays: annualDays,
      monthlyLeaveDays: monthlyDays,
      annualLeaveYear: annualDays == null ? null : leaveYear,
      monthlyLeaveYear: monthlyDays == null ? null : leaveYear,
    );
    final adjustment = remainingDays! - current.totalAnnualLeaveFor(preview);
    final account = preview.copyWith(leaveBalanceAdjustment: adjustment);
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(accounts: [...value.accounts, account]),
    );
    syncRemote(
      () => api.createEmployee({
        'id': normalizedId,
        'password': password.trim(),
        'name': name.trim(),
        'department': department.trim(),
        'affiliation': affiliation.trim(),
        'position': position.trim(),
        'hireDate': isIntern ? '' : hireDate.trim(),
        'annualLeaveDays': annualDays,
        'monthlyLeaveDays': monthlyDays,
        'annualLeaveYear': preview.annualLeaveYear,
        'monthlyLeaveYear': preview.monthlyLeaveYear,
        'leaveBalanceAdjustment': adjustment,
      }),
    );
    return null;
  }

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
