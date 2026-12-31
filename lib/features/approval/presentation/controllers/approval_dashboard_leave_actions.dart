part of 'approval_dashboard_admin_actions.dart';

/// 연차 정책·휴가 결재라인·휴가 신청/관리 작업
extension ApprovalDashboardLeaveActions on ApprovalDashboardController {
  void updateAnnualLeavePolicy(int year, int days) {
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        annualLeaveByYear: {...value.annualLeaveByYear, year: days},
      ),
    );
    final policy =
        currentDashboardState?.annualLeaveByYear ?? const <int, int>{};
    syncRemote(
      () => api.updateSettings({
        'annualLeaveByYear': {
          for (final entry in policy.entries) '${entry.key}': entry.value,
        },
      }),
    );
  }

  String? updateAnnualLeavePolicies(
    Map<int, int> policies, {
    int? monthlyLeavePerMonth,
  }) {
    if (policies.isEmpty) return '저장할 연차 설정이 없습니다.';
    if (policies.values.any((days) => days < 1 || days > 365)) {
      return '연차 일수는 1일 이상 365일 이하로 입력해 주세요.';
    }
    if (monthlyLeavePerMonth != null &&
        (monthlyLeavePerMonth < 1 || monthlyLeavePerMonth > 31)) {
      return '월차 지급 일수는 1일 이상 31일 이하로 입력해 주세요.';
    }
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        annualLeaveByYear: {...policies},
        monthlyLeavePerMonth: monthlyLeavePerMonth,
      ),
    );
    syncRemote(
      () => api.updateSettings({
        'annualLeaveByYear': {
          for (final entry in policies.entries) '${entry.key}': entry.value,
        },
        'monthlyLeavePerMonth': ?monthlyLeavePerMonth,
      }),
    );
    return null;
  }

  String? updateDepartmentLeaveApprovalLine(
    String department,
    List<String> userIds,
  ) {
    final current = currentDashboardState;
    if (current == null || !current.isAdmin) {
      return '관리자 모드에서만 휴가 결재라인을 수정할 수 있습니다.';
    }
    if (!current.departments.contains(department)) {
      return '부서 정보를 찾지 못했습니다.';
    }
    final normalized = userIds
        .where((id) => current.accounts.any((account) => account.id == id))
        .toSet()
        .toList();
    if (normalized.isEmpty) return '한 명 이상의 휴가 결재자를 선택해 주세요.';
    final updated = {...current.leaveApprovalLines, department: normalized};
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(leaveApprovalLines: updated),
    );
    syncRemote(() => api.updateSettings({'leaveApprovalLines': updated}));
    return null;
  }

  String? addLeaveForEmployee({
    required String userId,
    required String type,
    required String startDate,
    required String endDate,
    required double days,
    required String reason,
  }) {
    final current = currentDashboardState;
    if (current == null || !current.isAdminMode) {
      return '관리자 모드에서만 휴가를 직접 등록할 수 있습니다.';
    }
    final account = current.leaveManagementAccounts
        .where((item) => item.id == userId)
        .firstOrNull;
    if (account == null) return '직원 정보를 찾을 수 없습니다.';
    if (reason.trim().isEmpty) return '관리자 등록 사유를 입력해 주세요.';
    final parsedStart = DateTime.tryParse(startDate);
    final parsedEnd = DateTime.tryParse(endDate);
    if (parsedStart == null ||
        parsedEnd == null ||
        parsedEnd.isBefore(parsedStart)) {
      return '휴가 날짜를 확인해 주세요.';
    }
    if (days <= 0) return '사용 일수를 확인해 주세요.';
    final remaining = current.remainingAnnualLeaveFor(account);
    if (days > remaining) {
      return '잔여 휴가 ${remaining.toStringAsFixed(remaining == remaining.roundToDouble() ? 0 : 1)}일을 초과했습니다.';
    }
    syncRemote(
      () => api.createLeave(
        userId: userId,
        type: type,
        startDate: startDate,
        endDate: endDate,
        days: days,
        reason: reason.trim(),
        directEntry: true,
      ),
    );
    return null;
  }

  Future<String?> updateLeaveForEmployee({
    required String requestId,
    required String type,
    required String startDate,
    required String endDate,
    required double days,
    required String reason,
  }) async {
    final current = currentDashboardState;
    if (current == null || !current.isAdmin) {
      return '관리자 계정만 휴가 내역을 수정할 수 있습니다.';
    }
    final request = current.leaveRequests
        .where((item) => item.id == requestId)
        .firstOrNull;
    if (request == null) return '수정할 휴가 내역을 찾을 수 없습니다.';
    final account = current.leaveManagementAccounts
        .where((item) => item.id == request.userId)
        .firstOrNull;
    if (account == null) return '직원 정보를 찾을 수 없습니다.';
    final parsedStart = DateTime.tryParse(startDate);
    final parsedEnd = DateTime.tryParse(endDate);
    if (parsedStart == null ||
        parsedEnd == null ||
        parsedEnd.isBefore(parsedStart)) {
      return '휴가 날짜를 확인해 주세요.';
    }
    if (type.trim().isEmpty || days <= 0) return '휴가 종류와 일수를 확인해 주세요.';
    if (reason.trim().isEmpty) return '수정 사유를 입력해 주세요.';
    var available = current.remainingAnnualLeaveFor(account);
    final currentYear = DateTime.now().year;
    final requestYear = request.attributionYear;
    if (requestYear == currentYear &&
        (request.status == '승인완료' || request.status == '승인대기')) {
      available += request.days;
    }
    final editedYear = math.min(requestYear ?? currentYear, parsedStart.year);
    if (editedYear == currentYear && days > available) {
      return '잔여 휴가 ${available.toStringAsFixed(available == available.roundToDouble() ? 0 : 1)}일을 초과했습니다.';
    }
    try {
      await api.updateLeave(
        id: requestId,
        type: type.trim(),
        startDate: startDate,
        endDate: endDate,
        days: days,
        reason: reason.trim(),
      );
      await reloadRemoteState(adminMode: current.adminMode);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: '휴가 내역을 수정하지 못했습니다.');
    }
  }

  Future<String?> deleteLeaveForEmployee(String requestId) async {
    final current = currentDashboardState;
    if (current == null || !current.isAdmin) {
      return '관리자 계정만 휴가 내역을 삭제할 수 있습니다.';
    }
    if (!current.leaveRequests.any((request) => request.id == requestId)) {
      return '삭제할 휴가 내역을 찾을 수 없습니다.';
    }
    try {
      await api.deleteLeave(requestId);
      await reloadRemoteState(adminMode: current.adminMode);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: '휴가 내역을 삭제하지 못했습니다.');
    }
  }

  void requestLeave({
    required String type,
    required String startDate,
    required String endDate,
    required double days,
    required String reason,
  }) {
    syncRemote(
      () => api.createLeave(
        type: type,
        startDate: startDate,
        endDate: endDate,
        days: days,
        reason: reason,
      ),
    );
  }

  Future<String?> actOnLeave(
    String requestId, {
    required bool approve,
    String rejectionReason = '',
  }) async {
    final current = currentDashboardState;
    if (current == null || current.currentUser == null) {
      return '로그인 정보를 불러오지 못했습니다.';
    }
    final request = current.leaveRequests
        .where((item) => item.id == requestId)
        .firstOrNull;
    if (request == null) return '휴가 신청을 찾을 수 없습니다.';
    if (!current.canActOnLeave(request)) {
      return '휴가를 처리할 권한이 없습니다.';
    }
    try {
      await api.actOnLeave(
        requestId,
        approve: approve,
        rejectionReason: rejectionReason,
      );
      await reloadRemoteState(adminMode: current.adminMode);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: '휴가 처리를 완료하지 못했습니다.');
    }
  }

  Future<bool> acknowledgeLeaveRejection(String requestId) async {
    try {
      await api.acknowledgeLeaveRejection(requestId);
    } catch (error) {
      reportOperationError(error, fallback: '반려 알림을 확인 처리하지 못했습니다.');
      return false;
    }
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        acknowledgedLeaveRejectionIds: {
          ...value.acknowledgedLeaveRejectionIds,
          requestId,
        },
      ),
    );
    return true;
  }

  void acknowledgeApprovedLeaves([Iterable<String>? requestIds]) {
    final targets =
        requestIds?.toSet() ??
        currentDashboardState?.unacknowledgedApprovedLeaveRequests
            .map((request) => request.id)
            .toSet() ??
        const <String>{};
    setApprovalDashboardState(this, (value) {
      final targets =
          requestIds?.toSet() ??
          value.unacknowledgedApprovedLeaveRequests
              .map((request) => request.id)
              .toSet();
      return value.copyWith(
        acknowledgedLeaveRequestIds: {
          ...value.acknowledgedLeaveRequestIds,
          ...targets,
        },
      );
    });
    for (final id in targets) {
      syncRemote(() => api.acknowledgeLeave(id));
    }
  }
}
