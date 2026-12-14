part of 'the_we_api_service.dart';

class RemoteBootstrapData {
  const RemoteBootstrapData({
    required this.currentUser,
    required this.accounts,
    required this.departments,
    required this.frequentForms,
    required this.formTemplates,
    required this.disabledFormTemplateIds,
    required this.documents,
    required this.restrictedDocumentIds,
    required this.leaveRequests,
    required this.notices,
    required this.acknowledgedLeaveRequestIds,
    this.acknowledgedLeaveRejectionIds = const <String>{},
    required this.portalName,
    required this.annualLeaveByYear,
    required this.monthlyLeavePerMonth,
    required this.adminOtpEnabled,
    required this.settingsPasswordEnabled,
    required this.adminDocumentAccessEnabled,
    required this.customLogoBytes,
    required this.customLogoFileName,
    required this.enabledAppIds,
    required this.organizationWideDocumentCategories,
    required this.documentCategoryViewerIds,
    required this.leaveApprovalLines,
  });

  final EmployeeAccount currentUser;
  final List<EmployeeAccount> accounts;
  final List<String> departments;
  final List<ApprovalForm> frequentForms;
  final List<ApprovalFormTemplate> formTemplates;
  final Set<String> disabledFormTemplateIds;
  final List<ApprovalDocument> documents;
  final Set<String> restrictedDocumentIds;
  final List<LeaveRequest> leaveRequests;
  final List<PortalNotice> notices;
  final Set<String> acknowledgedLeaveRequestIds;
  final Set<String> acknowledgedLeaveRejectionIds;
  final String portalName;
  final Map<int, int> annualLeaveByYear;
  final int monthlyLeavePerMonth;
  final bool adminOtpEnabled;
  final bool settingsPasswordEnabled;
  final bool adminDocumentAccessEnabled;
  final Uint8List? customLogoBytes;
  final String? customLogoFileName;
  final Set<String> enabledAppIds;
  final Set<String> organizationWideDocumentCategories;
  final Map<String, Set<String>> documentCategoryViewerIds;
  final Map<String, List<String>> leaveApprovalLines;
}
