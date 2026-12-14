import 'dart:typed_data';

import 'package:the_we_system/features/approval/presentation/controllers/approval_controller_models.dart';

part 'approval_dashboard_ordering.dart';
part 'approval_dashboard_leave_state.dart';

class ApprovalDashboardState {
  const ApprovalDashboardState({
    required this.accounts,
    required this.frequentForms,
    required this.formTemplates,
    required this.documents,
    required this.annualLeaveByYear,
    this.notices = const <PortalNotice>[],
    this.organizationDepartments = const <String>[],
    this.monthlyLeavePerMonth = 1,
    this.currentUser,
    this.keyword = '',
    this.zoom = 1.0,
    this.loginError = '',
    this.selectedOrgDepartment = '',
    this.selectedOrgUserId,
    this.adminMode = false,
    this.restrictedDocumentIds = const <String>{},
    this.leaveRequests = const <LeaveRequest>[],
    this.acknowledgedLeaveRequestIds = const <String>{},
    this.acknowledgedLeaveRejectionIds = const <String>{},
    this.portalName = '우리기술 ERP',
    this.customLogoBytes,
    this.customLogoFileName,
    this.adminOtpEnabled = true,
    this.settingsPasswordEnabled = true,
    this.adminDocumentAccessEnabled = true,
    this.enabledAppIds = const <String>{
      PortalAppId.approval,
      PortalAppId.attendance,
      PortalAppId.leave,
    },
    this.disabledFormTemplateIds = const <String>{},
    this.organizationWideDocumentCategories = const <String>{
      '지원',
      '회계',
      '근태',
      '협조',
    },
    this.documentCategoryViewerIds = const <String, Set<String>>{},
    this.leaveApprovalLines = const <String, List<String>>{},
  });

  final List<EmployeeAccount> accounts;
  final List<ApprovalForm> frequentForms;
  final List<ApprovalFormTemplate> formTemplates;
  final List<ApprovalDocument> documents;
  final Map<int, int> annualLeaveByYear;
  final List<PortalNotice> notices;
  final List<String> organizationDepartments;
  final int monthlyLeavePerMonth;
  final EmployeeAccount? currentUser;
  final String keyword;
  final double zoom;
  final String loginError;
  final String selectedOrgDepartment;
  final String? selectedOrgUserId;
  final bool adminMode;
  final Set<String> restrictedDocumentIds;
  final List<LeaveRequest> leaveRequests;
  final Set<String> acknowledgedLeaveRequestIds;
  final Set<String> acknowledgedLeaveRejectionIds;
  final String portalName;
  final Uint8List? customLogoBytes;
  final String? customLogoFileName;
  final bool adminOtpEnabled;
  final bool settingsPasswordEnabled;
  final bool adminDocumentAccessEnabled;
  final Set<String> enabledAppIds;
  final Set<String> disabledFormTemplateIds;
  final Set<String> organizationWideDocumentCategories;
  final Map<String, Set<String>> documentCategoryViewerIds;
  final Map<String, List<String>> leaveApprovalLines;

  ApprovalDashboardState copyWith({
    List<EmployeeAccount>? accounts,
    List<ApprovalForm>? frequentForms,
    List<ApprovalFormTemplate>? formTemplates,
    List<ApprovalDocument>? documents,
    Map<int, int>? annualLeaveByYear,
    List<PortalNotice>? notices,
    List<String>? organizationDepartments,
    int? monthlyLeavePerMonth,
    EmployeeAccount? currentUser,
    bool clearCurrentUser = false,
    String? keyword,
    double? zoom,
    String? loginError,
    String? selectedOrgDepartment,
    String? selectedOrgUserId,
    bool clearSelectedOrgUser = false,
    bool? adminMode,
    Set<String>? restrictedDocumentIds,
    List<LeaveRequest>? leaveRequests,
    Set<String>? acknowledgedLeaveRequestIds,
    Set<String>? acknowledgedLeaveRejectionIds,
    String? portalName,
    Uint8List? customLogoBytes,
    String? customLogoFileName,
    bool clearCustomLogo = false,
    bool? adminOtpEnabled,
    bool? settingsPasswordEnabled,
    bool? adminDocumentAccessEnabled,
    Set<String>? enabledAppIds,
    Set<String>? disabledFormTemplateIds,
    Set<String>? organizationWideDocumentCategories,
    Map<String, Set<String>>? documentCategoryViewerIds,
    Map<String, List<String>>? leaveApprovalLines,
  }) {
    return ApprovalDashboardState(
      accounts: accounts ?? this.accounts,
      frequentForms: frequentForms ?? this.frequentForms,
      formTemplates: formTemplates ?? this.formTemplates,
      documents: documents ?? this.documents,
      annualLeaveByYear: annualLeaveByYear ?? this.annualLeaveByYear,
      notices: notices ?? this.notices,
      organizationDepartments:
          organizationDepartments ?? this.organizationDepartments,
      monthlyLeavePerMonth: monthlyLeavePerMonth ?? this.monthlyLeavePerMonth,
      currentUser: clearCurrentUser ? null : (currentUser ?? this.currentUser),
      keyword: keyword ?? this.keyword,
      zoom: zoom ?? this.zoom,
      loginError: loginError ?? this.loginError,
      selectedOrgDepartment:
          selectedOrgDepartment ?? this.selectedOrgDepartment,
      selectedOrgUserId: clearSelectedOrgUser
          ? null
          : (selectedOrgUserId ?? this.selectedOrgUserId),
      adminMode: adminMode ?? this.adminMode,
      restrictedDocumentIds:
          restrictedDocumentIds ?? this.restrictedDocumentIds,
      leaveRequests: leaveRequests ?? this.leaveRequests,
      acknowledgedLeaveRequestIds:
          acknowledgedLeaveRequestIds ?? this.acknowledgedLeaveRequestIds,
      acknowledgedLeaveRejectionIds:
          acknowledgedLeaveRejectionIds ?? this.acknowledgedLeaveRejectionIds,
      portalName: portalName ?? this.portalName,
      customLogoBytes: clearCustomLogo
          ? null
          : (customLogoBytes ?? this.customLogoBytes),
      customLogoFileName: clearCustomLogo
          ? null
          : (customLogoFileName ?? this.customLogoFileName),
      adminOtpEnabled: adminOtpEnabled ?? this.adminOtpEnabled,
      settingsPasswordEnabled:
          settingsPasswordEnabled ?? this.settingsPasswordEnabled,
      adminDocumentAccessEnabled:
          adminDocumentAccessEnabled ?? this.adminDocumentAccessEnabled,
      enabledAppIds: enabledAppIds ?? this.enabledAppIds,
      disabledFormTemplateIds:
          disabledFormTemplateIds ?? this.disabledFormTemplateIds,
      organizationWideDocumentCategories:
          organizationWideDocumentCategories ??
          this.organizationWideDocumentCategories,
      documentCategoryViewerIds:
          documentCategoryViewerIds ?? this.documentCategoryViewerIds,
      leaveApprovalLines: leaveApprovalLines ?? this.leaveApprovalLines,
    );
  }

  bool get isAuthenticated => currentUser != null;

  bool get isAdmin => currentUser?.canAccessAdminMode ?? false;

  List<EmployeeAccount> get leaveManagementAccounts => accounts
      .where((account) => !account.isSystemAdministrator && !account.isRetired)
      .toList();

  bool get isAdminMode => isAdmin && adminMode;

  bool get hasAdminDocumentAccess => isAdminMode && adminDocumentAccessEnabled;

  bool get canAccessComprehensiveManagement =>
      isAdminMode && currentUser?.isSystemAdministrator == true;

  bool get canManageNotices =>
      isAdminMode &&
      (currentUser?.canChangeAdminOtp == true ||
          currentUser?.isSystemAdministrator == true);

  bool isAppEnabled(String appId) => enabledAppIds.contains(appId);

  List<ApprovalFormTemplate> get activeFormTemplates => formTemplates
      .where((template) => !disabledFormTemplateIds.contains(template.id))
      .toList();

  List<ApprovalForm> get activeFrequentForms {
    if (!isAppEnabled(PortalAppId.approval)) return const [];
    final activeIds = activeFormTemplates
        .map((template) => template.id)
        .toSet();
    final forms =
        frequentForms
            .where(
              (form) => activeIds.contains(form.id) && form.recentCount > 0,
            )
            .toList()
          ..sort((left, right) {
            final countComparison = right.recentCount.compareTo(
              left.recentCount,
            );
            if (countComparison != 0) return countComparison;
            return left.name.compareTo(right.name);
          });
    return forms.take(5).toList();
  }

  static final Expando<List<ApprovalDocument>> _visibleDocumentsCache =
      Expando<List<ApprovalDocument>>('visibleDocuments');

  List<ApprovalDocument> get visibleDocuments {
    final user = currentUser;
    if (user == null) {
      return const [];
    }

    return _visibleDocumentsCache[this] ??= List.unmodifiable(
      _computeVisibleDocuments(user),
    );
  }

  List<ApprovalDocument> _computeVisibleDocuments(EmployeeAccount user) {
    final templateCategories = <String, String>{};
    for (final template in formTemplates) {
      templateCategories.putIfAbsent(template.name, () => template.category);
    }
    return documents.where((document) {
      final isDrafter = document.drafter == user.name;
      final isApprover = document.steps.any((step) => step.name == user.name);
      if (document.status == '작성중') {
        return isDrafter;
      }
      final category = _documentCategory(document, templateCategories);
      final hasCategoryAccess =
          isDocumentCategoryOrganizationWide(category) ||
          (documentCategoryViewerIds[category]?.contains(user.id) ?? false);
      final isRestricted = restrictedDocumentIds.contains(document.id);
      if (isRestricted) {
        return isDrafter || isApprover;
      }
      return isDrafter || isApprover || hasCategoryAccess;
    }).toList();
  }

  String documentCategory(ApprovalDocument document) {
    final template = formTemplates
        .where((item) => item.name == document.form)
        .firstOrNull;
    return _fallbackDocumentCategory(document, template?.category ?? '');
  }

  String _documentCategory(
    ApprovalDocument document,
    Map<String, String> templateCategories,
  ) => _fallbackDocumentCategory(
    document,
    templateCategories[document.form] ?? '',
  );

  String _fallbackDocumentCategory(ApprovalDocument document, String category) {
    if (category.isNotEmpty) return category;
    if (document.documentLayout == ApprovalDocumentLayout.payroll ||
        document.documentLayout == ApprovalDocumentLayout.expense ||
        document.documentLayout == ApprovalDocumentLayout.hospitality) {
      return '회계';
    }
    if (document.form.contains('휴가')) return '근태';
    if (document.form.contains('협조')) return '협조';
    return '지원';
  }

  bool isDocumentCategoryOrganizationWide(String category) =>
      organizationWideDocumentCategories.contains(category) ||
      !documentCategoryViewerIds.containsKey(category);

  List<ApprovalDocument> get authoredDocuments {
    final user = currentUser;
    if (user == null) {
      return const [];
    }

    if (hasAdminDocumentAccess) {
      return documents;
    }

    return documents
        .where((document) => document.drafter == user.name)
        .toList();
  }

  List<ApprovalDocument> get rejectedAuthoredDocuments {
    final user = currentUser;
    if (user == null) return const [];
    return documents
        .where(
          (document) =>
              document.drafter == user.name && document.status == '반려',
        )
        .toList()
      ..sort((left, right) => right.draftedAt.compareTo(left.draftedAt));
  }

  List<ApprovalDocument> get sharedDraftDocuments {
    return [...visibleDocuments]
      ..sort((a, b) => b.draftedAt.compareTo(a.draftedAt));
  }

  List<ApprovalDocument> get departmentDocuments {
    final user = currentUser;
    if (user == null) return const [];
    final result = visibleDocuments.where((document) {
      if (document.department != user.department) return false;
      return true;
    }).toList()..sort((a, b) => b.draftedAt.compareTo(a.draftedAt));
    return result;
  }

  List<ApprovalDocument> get waitingDocuments {
    final user = currentUser;
    if (user == null) {
      return const [];
    }

    return visibleDocuments.where((document) {
      final activeStep = document.steps
          .where((step) => step.status == '진행중')
          .firstOrNull;
      if (activeStep == null) {
        return false;
      }

      return hasAdminDocumentAccess ? true : activeStep.name == user.name;
    }).toList()..sort((a, b) {
      if (a.urgent != b.urgent) {
        return a.urgent ? -1 : 1;
      }
      return b.draftedAt.compareTo(a.draftedAt);
    });
  }

  List<ApprovalDocument> get scheduledDocuments {
    final user = currentUser;
    if (user == null) {
      return const [];
    }

    return visibleDocuments.where((document) {
      final scheduled = document.steps.any(
        (step) => step.name == user.name && step.status == '결재 예정',
      );
      return hasAdminDocumentAccess ? document.status == '결재대기' : scheduled;
    }).toList();
  }

  List<ApprovalDocument> get referenceDocuments {
    final user = currentUser;
    if (user == null) {
      return const [];
    }

    return visibleDocuments
        .where(
          (document) => _audienceIncludesCurrentUser([
            ...document.references,
            ...document.viewers,
          ], user),
        )
        .toList();
  }

  List<ApprovalDocument> get receivedDocuments {
    final user = currentUser;
    if (user == null) return const [];
    return visibleDocuments
        .where(
          (document) =>
              document.receivedRequest &&
              document.drafter != user.name &&
              _audienceIncludesCurrentUser(document.receivers, user),
        )
        .toList()
      ..sort((a, b) => b.draftedAt.compareTo(a.draftedAt));
  }

  ApprovalDashboard get dashboard => ApprovalDashboard(
    pendingCount: waitingDocuments.length,
    receivedCount: receivedDocuments.length,
    referenceCount: referenceDocuments.length,
    scheduledCount: scheduledDocuments.length,
    frequentForms: activeFrequentForms,
    processingDocuments:
        authoredDocuments.where((document) => document.status != '작성중').toList()
          ..sort((a, b) => b.draftedAt.compareTo(a.draftedAt)),
    waitingDocuments: waitingDocuments,
  );

  List<String> get departments {
    final ordered = <String>[];
    for (final department in organizationDepartments) {
      final normalized = department.trim();
      if (normalized.isNotEmpty && !ordered.contains(normalized)) {
        ordered.add(normalized);
      }
    }
    final missing =
        accounts
            .where(
              (account) => !account.isSystemAdministrator && !account.isRetired,
            )
            .map((account) => account.department.trim())
            .where(
              (department) =>
                  department.isNotEmpty && !ordered.contains(department),
            )
            .toSet()
            .toList()
          ..sort(_compareDepartments);
    return [...ordered, ...missing];
  }

  List<EmployeeAccount> get selectedDepartmentMembers {
    if (selectedOrgDepartment.isEmpty) {
      return const [];
    }

    return accounts
        .where(
          (account) =>
              !account.isSystemAdministrator &&
              !account.isRetired &&
              account.department.trim() == selectedOrgDepartment,
        )
        .toList()
      ..sort(compareEmployeeOrganizationOrder);
  }

  List<EmployeeAccount> get organizationOrderedAccounts {
    final departmentOrder = departments;
    return accounts
        .where(
          (account) => !account.isSystemAdministrator && !account.isRetired,
        )
        .toList()
      ..sort((left, right) {
        final leftIndex = departmentOrder.indexOf(left.department.trim());
        final rightIndex = departmentOrder.indexOf(right.department.trim());
        final departmentComparison = leftIndex.compareTo(rightIndex);
        if (departmentComparison != 0) return departmentComparison;
        return compareEmployeeOrganizationOrder(left, right);
      });
  }

  List<String> reorderedDepartments(String department, int offset) {
    final ordered = departments;
    final currentIndex = ordered.indexOf(department);
    final targetIndex = currentIndex + offset;
    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= ordered.length) {
      return ordered;
    }
    final reordered = [...ordered];
    final moved = reordered.removeAt(currentIndex);
    reordered.insert(targetIndex, moved);
    return reordered;
  }

  EmployeeAccount? get selectedOrgMember {
    final members = selectedDepartmentMembers;
    if (members.isEmpty) {
      return null;
    }

    return members
            .where((account) => account.id == selectedOrgUserId)
            .firstOrNull ??
        members.first;
  }
}
