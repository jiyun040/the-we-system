part of 'approval_dashboard_state.dart';

extension ApprovalDashboardLeaveState on ApprovalDashboardState {
  List<LeaveRequest> get currentUserLeaveRequests {
    final id = currentUser?.id;
    if (id == null) return const [];
    return leaveRequests.where((request) => request.userId == id).toList();
  }

  List<EmployeeAccount> get currentUserLeaveApprovers {
    final user = currentUser;
    if (user == null) return const [];
    final userIds = leaveApprovalLines[user.department.trim()] ?? const [];
    return userIds
        .map(
          (userId) => leaveManagementAccounts
              .where((account) => account.id == userId)
              .firstOrNull,
        )
        .nonNulls
        .toList();
  }

  List<LeaveRequest> get pendingLeaveRequests {
    final pending = leaveRequests
        .where((request) => _isPendingLeaveStatus(request.status))
        .toList();
    if (!isAdminMode) return pending;

    final pendingDocuments = documents
        .where(
          (document) =>
              document.id.startsWith('LEAVE-') && document.status == '결재대기',
        )
        .toList();
    final documentIds = pendingDocuments
        .map(_leaveRequestIdForDocument)
        .toSet();
    pending.removeWhere((request) => !documentIds.contains(request.id));
    final knownIds = pending.map((request) => request.id).toSet();
    for (final document in pendingDocuments) {
      final leaveRequestId = _leaveRequestIdForDocument(document);
      if (!knownIds.add(leaveRequestId)) {
        continue;
      }
      pending.add(_leaveRequestFromDocument(document));
    }
    pending.sort((left, right) => right.id.compareTo(left.id));
    return pending;
  }

  LeaveRequest _leaveRequestFromDocument(ApprovalDocument document) {
    final fields = document.formFields;
    final contentDates = RegExp(
      r'\d{4}-\d{2}-\d{2}',
    ).allMatches(document.content).map((match) => match.group(0)!).toList();
    final employee = accounts
        .where((account) => account.name == document.drafter)
        .firstOrNull;
    final startDate =
        fields['startDate'] ??
        fields['leaveStartDate'] ??
        (contentDates.isNotEmpty ? contentDates.first : '');
    final endDate =
        fields['endDate'] ??
        fields['leaveEndDate'] ??
        (contentDates.length > 1 ? contentDates[1] : startDate);
    final type = fields['type'] ?? fields['leaveType'] ?? '휴가';
    final parsedDays = double.tryParse(
      fields['days'] ?? fields['leaveDays'] ?? '',
    );
    final contentDays = RegExp(
      r'사용\s*일수\s*[:：]\s*([\d.]+)',
    ).firstMatch(document.content)?.group(1);
    final calculatedDays = _calculateLeaveDays(startDate, endDate, type);
    return LeaveRequest(
      id: _leaveRequestIdForDocument(document),
      userId: employee?.id ?? document.drafter,
      type: type,
      startDate: startDate.isEmpty ? document.draftedAt : startDate,
      endDate: endDate.isEmpty ? document.draftedAt : endDate,
      days: parsedDays != null && parsedDays > 0
          ? parsedDays
          : (double.tryParse(contentDays ?? '') ?? calculatedDays),
      reason: fields['reason'] ?? fields['leaveReason'] ?? document.content,
      status: '결재대기',
      leaveYear: _leaveYearOf(document.draftedAt, startDate),
    );
  }

  int? _leaveYearOf(String requestedAt, String startDate) {
    final requested = DateTime.tryParse(requestedAt)?.year;
    final start = DateTime.tryParse(startDate)?.year;
    if (requested == null || start == null) return start ?? requested;
    return requested < start ? requested : start;
  }

  String _leaveRequestIdForDocument(ApprovalDocument document) {
    if (document.documentNo.startsWith('LEAVE-')) {
      return document.documentNo;
    }
    return document.id.replaceFirst('LEAVE-DOC-', '');
  }

  double _calculateLeaveDays(String start, String end, String type) {
    final startDate = DateTime.tryParse(start);
    final endDate = DateTime.tryParse(end);
    if (startDate == null || endDate == null || endDate.isBefore(startDate)) {
      return 0;
    }
    if (type.contains('반차')) return .5;
    return endDate.difference(startDate).inDays + 1;
  }

  List<LeaveRequest> get unacknowledgedApprovedLeaveRequests => leaveRequests
      .where(
        (request) =>
            request.status == '승인완료' &&
            !request.directEntry &&
            !acknowledgedLeaveRequestIds.contains(request.id),
      )
      .toList();

  List<LeaveRequest> get actionableLeaveRequests =>
      leaveRequests.where(canActOnLeave).toList();

  List<LeaveRequest> get rejectedLeavesForCurrentFinalApprover {
    final user = currentUser;
    if (user == null) return const [];
    return leaveRequests.where((request) {
      if (request.status != '반려' ||
          request.rejectionReason.isEmpty ||
          acknowledgedLeaveRejectionIds.contains(request.id)) {
        return false;
      }
      if (request.approvalLine.isNotEmpty) {
        return request.approvalLine.last.userId == user.id;
      }
      return user.id == 'ceo' || user.position.contains('대표');
    }).toList();
  }

  List<LeaveRequest> leaveRequestsFor(String userId) =>
      leaveRequests.where((request) => request.userId == userId).toList();

  int serviceYearFor(EmployeeAccount? account) {
    final hireDate = DateTime.tryParse(account?.hireDate ?? '');
    if (hireDate == null) return 1;
    final now = DateTime.now();
    var years = now.year - hireDate.year;
    if (now.month < hireDate.month ||
        (now.month == hireDate.month && now.day < hireDate.day)) {
      years--;
    }
    return years.clamp(1, 99);
  }

  int get currentServiceYear => serviceYearFor(currentUser);

  bool isUnderOneYear(EmployeeAccount? account) {
    final hireDate = DateTime.tryParse(account?.hireDate ?? '');
    if (hireDate == null) return false;
    final now = DateTime.now();
    final firstAnniversary = DateTime(
      hireDate.year + 1,
      hireDate.month,
      hireDate.day,
    );
    return now.isBefore(firstAnniversary);
  }

  int completedServiceMonthsFor(EmployeeAccount? account) {
    return totalCompletedServiceMonthsFor(account).clamp(0, 11);
  }

  int totalCompletedServiceMonthsFor(EmployeeAccount? account) {
    final hireDate = DateTime.tryParse(account?.hireDate ?? '');
    if (hireDate == null) return 0;
    final now = DateTime.now();
    // 월차는 입사한 달에는 발생하지 않고, 다음 달부터 달력 기준으로 매월 1개월차씩 계산
    final months = (now.year - hireDate.year) * 12 + now.month - hireDate.month;
    return months.clamp(0, 1188);
  }

  int accruedMonthlyLeaveFor(EmployeeAccount? account) {
    final hireDate = DateTime.tryParse(account?.hireDate ?? '');
    if (hireDate == null) return 0;
    final now = DateTime.now();
    // 매년 1월 초기화
    final months = hireDate.year < now.year
        ? now.month - 1
        : hireDate.year == now.year
        ? now.month - hireDate.month - (hireDate.day > 1 ? 1 : 0)
        : 0;
    return months.clamp(0, 11) * monthlyLeavePerMonth;
  }

  double annualLeaveDaysFor(EmployeeAccount account) {
    if (isUnderOneYear(account) || account.position.trim() == '실습') return 0;
    return _manualLeave(account.annualLeaveDays, account.annualLeaveYear) ??
        _annualLeaveDaysForServiceYear(serviceYearFor(account)).toDouble();
  }

  /// 직접 입력값은 입력한 연도에만 적용
  double? _manualLeave(double? days, int? year) =>
      year == DateTime.now().year ? days : null;

  int _annualLeaveDaysForServiceYear(int serviceYear) {
    if (annualLeaveByYear.isEmpty) return 19;
    final years = annualLeaveByYear.keys.toList()..sort();
    final applicable = years.where((year) => year <= serviceYear);
    final selectedYear = applicable.isEmpty ? years.first : applicable.last;
    return annualLeaveByYear[selectedYear] ?? 19;
  }

  double monthlyLeaveDaysFor(EmployeeAccount account) {
    if (account.isSystemAdministrator || account.position.trim() == '실습') {
      return 0;
    }
    return _manualLeave(account.monthlyLeaveDays, account.monthlyLeaveYear) ??
        accruedMonthlyLeaveFor(account).toDouble();
  }

  double totalAnnualLeaveFor(EmployeeAccount? account) {
    if (account == null || account.isSystemAdministrator) return 0;
    if (account.position.trim() == '실습') return 0;
    if (isUnderOneYear(account)) return monthlyLeaveDaysFor(account);
    // 1년 이상 직원의 월차는 직접 입력한 값만 총 휴가에 더함
    return annualLeaveDaysFor(account) +
        (_manualLeave(account.monthlyLeaveDays, account.monthlyLeaveYear) ?? 0);
  }

  String leaveEntitlementLabelFor(EmployeeAccount? account) =>
      isUnderOneYear(account) ? '발생 월차' : '총 연차';

  String leaveUsedLabelFor(EmployeeAccount? account) =>
      isUnderOneYear(account) ? '사용 월차' : '사용 연차';

  String leaveRemainingLabelFor(EmployeeAccount? account) =>
      isUnderOneYear(account) ? '잔여 월차' : '잔여 연차';

  String servicePeriodLabelFor(EmployeeAccount? account) {
    final totalMonths = totalCompletedServiceMonthsFor(account);
    return '${totalMonths ~/ 12}년 ${totalMonths % 12}개월차';
  }

  double get totalAnnualLeave => totalAnnualLeaveFor(currentUser);

  double usedAnnualLeaveFor(String userId) => leaveRequestsFor(userId)
      .where(
        (request) => request.status == '승인완료' && _isCurrentLeaveYear(request),
      )
      .fold(0, (sum, request) => sum + request.days);

  double pendingAnnualLeaveFor(String userId) => leaveRequestsFor(userId)
      .where(
        (request) => request.status == '승인대기' && _isCurrentLeaveYear(request),
      )
      .fold(0, (sum, request) => sum + request.days);

  double remainingAnnualLeaveFor(EmployeeAccount account) =>
      (totalAnnualLeaveFor(account) -
              usedAnnualLeaveFor(account.id) -
              pendingAnnualLeaveFor(account.id))
          .clamp(0, 365)
          .toDouble();

  double get usedAnnualLeave => currentUserLeaveRequests
      .where(
        (request) => request.status == '승인완료' && _isCurrentLeaveYear(request),
      )
      .fold(0, (sum, request) => sum + request.days);

  double get pendingAnnualLeave => currentUserLeaveRequests
      .where(
        (request) => request.status == '승인대기' && _isCurrentLeaveYear(request),
      )
      .fold(0, (sum, request) => sum + request.days);

  bool _isCurrentLeaveYear(LeaveRequest request) =>
      request.attributionYear == DateTime.now().year;

  double get remainingAnnualLeave =>
      (totalAnnualLeave - usedAnnualLeave - pendingAnnualLeave)
          .clamp(0, 365)
          .toDouble();

  bool canActOnLeave(LeaveRequest request) {
    final user = currentUser;
    if (user == null || !_isPendingLeaveStatus(request.status)) return false;
    if (isAdmin) return true;
    if (request.approvalLine.isNotEmpty) {
      return request.approvalLine.any(
        (step) => step.status == '진행중' && step.userId == user.id,
      );
    }
    if (request.ceoStatus == '진행중') {
      return user.id == 'ceo' || user.position.contains('대표');
    }
    return false;
  }
}
