import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';

import '../pages/admin/approval_admin_dependencies.dart';

const designatedAdminAccountId = 'we81049';
const designatedAdminName = '김효민';
const designatedAdminDepartment = '경리부';
const designatedAdminPosition = '대리';
const employeeAffiliations = ['우리기술 본사', '더우리기술', '현장직'];

/// 부서 이름에 '현장'이 들어가면 토요일도 근무하는 현장직
bool isFieldTeamDepartment(String department) =>
    department.replaceAll(RegExp(r'\s+'), '').contains('현장');

class PortalNotice {
  const PortalNotice({
    required this.id,
    required this.title,
    required this.content,
    required this.authorName,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.isDraft = false,
    this.isPublished = true,
    this.draftExpiresAt,
    this.attachments = const [],
  });

  final String id;
  final String title;
  final String content;
  final String authorName;
  final String createdAt;
  final String updatedAt;
  final bool isPinned;
  final bool isDraft;
  final bool isPublished;
  final String? draftExpiresAt;
  final List<PortalNoticeAttachment> attachments;
}

class PortalNoticeAttachment {
  const PortalNoticeAttachment({
    required this.name,
    required this.mimeType,
    required this.size,
    this.id,
    this.base64Data,
  });

  final String? id;
  final String name;
  final String mimeType;
  final int size;
  final String? base64Data;

  Map<String, dynamic> toRequestJson() => id != null
      ? {'id': id}
      : {'name': name, 'mimeType': mimeType, 'base64Data': base64Data};
}

class EmployeeAccount {
  const EmployeeAccount({
    required this.id,
    required this.password,
    required this.name,
    required this.department,
    this.affiliation = '',
    required this.position,
    this.hireDate = '2024-01-15',
    this.isAdmin = false,
    this.canChangeAdminOtp = false,
    this.annualLeaveDays,
    this.monthlyLeaveDays,
    this.annualLeaveYear,
    this.monthlyLeaveYear,
    this.leaveBalanceAdjustment = 0,
    this.retiredAt,
    this.retirementReason = '',
  });

  final String id;
  final String password;
  final String name;
  final String department;
  final String affiliation;
  final String position;
  final String hireDate;
  final bool isAdmin;
  final bool canChangeAdminOtp;
  final double? annualLeaveDays;
  final double? monthlyLeaveDays;

  /// 관리자가 직접 입력한 연차·월차의 적용 연도, null이면 자동 계산
  final int? annualLeaveYear;
  final int? monthlyLeaveYear;
  final double leaveBalanceAdjustment;
  final String? retiredAt;
  final String retirementReason;

  bool get isRetired => retiredAt != null && retiredAt!.trim().isNotEmpty;

  String get normalizedId =>
      id.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  bool get isSystemAdministrator => isAdmin && normalizedId == 'admin';

  bool get isDesignatedAdministrator =>
      normalizedId == designatedAdminAccountId;

  bool get canAccessAdminMode => isAdmin || isDesignatedAdministrator;

  bool get isRepresentativeAccount => normalizedId == 'we8104';

  bool get canViewEmployeeLeaveDirectory =>
      isRepresentativeAccount || normalizedId == 'we81041';

  bool get canAccessSalesLedger {
    if (isSystemAdministrator) return true;
    if (isRepresentativeAccount) return true;
    if (department.trim() == '공무부서' || department.trim() == '공무') return true;
    return (department.trim() == '현장운영팀' || department.trim() == '현장운영') &&
        (name.trim() == '송형숙' || name.trim() == '조세훈');
  }

  EmployeeAccount copyWith({
    String? id,
    String? password,
    String? name,
    String? department,
    String? affiliation,
    String? position,
    String? hireDate,
    bool? isAdmin,
    bool? canChangeAdminOtp,
    double? annualLeaveDays,
    double? monthlyLeaveDays,
    int? annualLeaveYear,
    int? monthlyLeaveYear,
    double? leaveBalanceAdjustment,
    String? retiredAt,
    String? retirementReason,
    bool clearRetirement = false,
    bool clearAnnualLeave = false,
    bool clearMonthlyLeave = false,
  }) {
    return EmployeeAccount(
      id: id ?? this.id,
      password: password ?? this.password,
      name: name ?? this.name,
      department: department ?? this.department,
      affiliation: affiliation ?? this.affiliation,
      position: position ?? this.position,
      hireDate: hireDate ?? this.hireDate,
      isAdmin: isAdmin ?? this.isAdmin,
      canChangeAdminOtp: canChangeAdminOtp ?? this.canChangeAdminOtp,
      annualLeaveDays: clearAnnualLeave
          ? null
          : (annualLeaveDays ?? this.annualLeaveDays),
      monthlyLeaveDays: clearMonthlyLeave
          ? null
          : (monthlyLeaveDays ?? this.monthlyLeaveDays),
      annualLeaveYear: clearAnnualLeave
          ? null
          : (annualLeaveYear ?? this.annualLeaveYear),
      monthlyLeaveYear: clearMonthlyLeave
          ? null
          : (monthlyLeaveYear ?? this.monthlyLeaveYear),
      leaveBalanceAdjustment:
          leaveBalanceAdjustment ?? this.leaveBalanceAdjustment,
      retiredAt: clearRetirement ? null : (retiredAt ?? this.retiredAt),
      retirementReason: retirementReason ?? this.retirementReason,
    );
  }
}

class ApprovalLinePreset {
  const ApprovalLinePreset({
    required this.id,
    required this.name,
    required this.userIds,
  });

  final String id;
  final String name;
  final List<String> userIds;
}

class ApprovalFormTemplate {
  const ApprovalFormTemplate({
    required this.id,
    required this.category,
    required this.name,
    required this.description,
    required this.defaultTitle,
    required this.defaultContent,
    required this.receivers,
    required this.references,
    required this.viewers,
    required this.publicReceivers,
    required this.cooperationDepartment,
    required this.agreement,
    this.documentLayout = ApprovalDocumentLayout.basic,
    this.lineItemRows = 8,
    this.approvalLines = const [],
  });

  final String id;
  final String category;
  final String name;
  final String description;
  final String defaultTitle;
  final String defaultContent;
  final List<String> receivers;
  final List<String> references;
  final List<String> viewers;
  final List<String> publicReceivers;
  final String cooperationDepartment;
  final String agreement;
  final String documentLayout;
  final int lineItemRows;
  final List<ApprovalLinePreset> approvalLines;

  ApprovalFormTemplate copyWith({
    String? id,
    String? category,
    String? name,
    String? description,
    String? defaultTitle,
    String? defaultContent,
    List<String>? receivers,
    List<String>? references,
    List<String>? viewers,
    List<String>? publicReceivers,
    String? cooperationDepartment,
    String? agreement,
    String? documentLayout,
    int? lineItemRows,
    List<ApprovalLinePreset>? approvalLines,
  }) {
    return ApprovalFormTemplate(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      description: description ?? this.description,
      defaultTitle: defaultTitle ?? this.defaultTitle,
      defaultContent: defaultContent ?? this.defaultContent,
      receivers: receivers ?? this.receivers,
      references: references ?? this.references,
      viewers: viewers ?? this.viewers,
      publicReceivers: publicReceivers ?? this.publicReceivers,
      cooperationDepartment:
          cooperationDepartment ?? this.cooperationDepartment,
      agreement: agreement ?? this.agreement,
      documentLayout: documentLayout ?? this.documentLayout,
      lineItemRows: lineItemRows ?? this.lineItemRows,
      approvalLines: approvalLines ?? this.approvalLines,
    );
  }
}

abstract final class ApprovalDocumentLayout {
  static const basic = 'basic';
  static const expense = 'expense';
  static const hospitality = 'hospitality';
  static const purchase = 'purchase';
  static const payroll = 'payroll';

  static const labels = <String, String>{
    basic: '기본 기안서',
    expense: '지출결의서(지급품의)',
    hospitality: '접대비 지출결의서',
    purchase: '비품/소모품 구입신청서',
    payroll: '급여대장 기안서',
  };
}

abstract final class PortalAppId {
  static const approval = 'approval';
  static const attendance = 'attendance';
  static const leave = 'leave';
}

class ApprovalRequestDraft {
  const ApprovalRequestDraft({
    required this.formId,
    required this.title,
    required this.content,
    required this.urgent,
    required this.linkedDocuments,
    this.attachments = const <ApprovalAttachment>[],
    this.departmentVisible = false,
    this.documentLayout = ApprovalDocumentLayout.basic,
    this.formFields = const <String, String>{},
    this.lineItems = const <Map<String, String>>[],
  });

  final String formId;
  final String title;
  final String content;
  final bool urgent;
  final List<String> linkedDocuments;
  final List<ApprovalAttachment> attachments;
  final bool departmentVisible;
  final String documentLayout;
  final Map<String, String> formFields;
  final List<Map<String, String>> lineItems;
}

class LeaveApprovalStep {
  const LeaveApprovalStep({
    required this.userId,
    required this.name,
    required this.department,
    required this.position,
    required this.status,
  });

  final String userId;
  final String name;
  final String department;
  final String position;
  final String status;

  LeaveApprovalStep copyWith({String? userId, String? status}) =>
      LeaveApprovalStep(
        userId: userId ?? this.userId,
        name: name,
        department: department,
        position: position,
        status: status ?? this.status,
      );
}

class LeaveDateSelection {
  LeaveDateSelection({
    required this.type,
    required DateTime startDate,
    this.department = '',
  }) : startDate = DateUtils.dateOnly(startDate),
       endDate = DateUtils.dateOnly(startDate);

  String type;
  final String department;
  DateTime startDate;
  DateTime endDate;
  bool _endDateWasEdited = false;

  bool get isHalfDay => type == '반차';

  bool get isFieldTeam => isFieldTeamDepartment(department);

  double get days {
    if (isHalfDay) return .5;
    var workdays = 0;
    for (
      var date = startDate;
      !date.isAfter(endDate);
      date = date.add(const Duration(days: 1))
    ) {
      final isSunday = date.weekday == DateTime.sunday;
      final isSaturday = date.weekday == DateTime.saturday;
      final includesSaturday = isFieldTeam;
      if (!isSunday && (!isSaturday || includesSaturday)) {
        workdays++;
      }
    }
    return workdays.toDouble();
  }

  void selectType(String value) {
    type = value;
    if (isHalfDay) {
      endDate = startDate;
      _endDateWasEdited = false;
    }
  }

  void selectStartDate(DateTime value) {
    startDate = DateUtils.dateOnly(value);
    if (isHalfDay || !_endDateWasEdited || endDate.isBefore(startDate)) {
      endDate = startDate;
      _endDateWasEdited = false;
    }
  }

  void selectEndDate(DateTime value) {
    final normalized = DateUtils.dateOnly(value);
    if (normalized.isBefore(startDate)) {
      endDate = startDate;
      _endDateWasEdited = false;
      return;
    }
    endDate = normalized;
    _endDateWasEdited = true;
  }
}

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.userId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.reason,
    this.status = '승인대기',
    this.ceoStatus = '진행중',
    this.approvalLine = const [],
    this.rejectedBy = '',
    this.rejectionReason = '',
    this.directEntry = false,
    this.registeredBy = '',
    this.leaveYear,
  });

  final String id;
  final String userId;
  final String type;
  final String startDate;
  final String endDate;
  final double days;
  final String reason;
  final String status;
  final String ceoStatus;
  final List<LeaveApprovalStep> approvalLine;
  final String rejectedBy;
  final String rejectionReason;
  final bool directEntry;
  final String registeredBy;
  final int? leaveYear;

  /// 차감 연도: 신청한 해. 서버 값이 없으면 시작일의 연도를 쓴다.
  int? get attributionYear => leaveYear ?? DateTime.tryParse(startDate)?.year;

  LeaveRequest copyWith({
    String? userId,
    String? status,
    String? ceoStatus,
    List<LeaveApprovalStep>? approvalLine,
    String? rejectedBy,
    String? rejectionReason,
    bool? directEntry,
    String? registeredBy,
  }) => LeaveRequest(
    id: id,
    userId: userId ?? this.userId,
    type: type,
    startDate: startDate,
    endDate: endDate,
    days: days,
    reason: reason,
    status: status ?? this.status,
    ceoStatus: ceoStatus ?? this.ceoStatus,
    approvalLine: approvalLine ?? this.approvalLine,
    rejectedBy: rejectedBy ?? this.rejectedBy,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    directEntry: directEntry ?? this.directEntry,
    registeredBy: registeredBy ?? this.registeredBy,
    leaveYear: leaveYear,
  );
}
