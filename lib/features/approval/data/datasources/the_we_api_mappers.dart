part of 'the_we_api_service.dart';

Map<String, dynamic> _documentPayload(
  ApprovalRequestDraft draft, {
  bool includeForm = true,
  List<Map<String, dynamic>>? steps,
}) => {
  if (includeForm) 'formId': draft.formId,
  'title': draft.title,
  'content': draft.content,
  'urgent': draft.urgent,
  'departmentVisible': draft.departmentVisible,
  'linkedDocuments': draft.linkedDocuments,
  'attachments': draft.attachments.map((item) => item.toJson()).toList(),
  'documentLayout': draft.documentLayout,
  'formFields': draft.formFields,
  'lineItems': draft.lineItems,
  'steps': ?steps,
};

Map<String, dynamic> _noticePayload(
  String title,
  String content,
  bool isPinned,
  bool isDraft,
  bool isPublished,
  List<PortalNoticeAttachment> attachments,
) => {
  'title': title,
  'content': content,
  'isPinned': isPinned,
  'isDraft': isDraft,
  'isPublished': !isDraft && isPublished,
  'attachments': attachments.map((item) => item.toRequestJson()).toList(),
};

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<dynamic> _list(dynamic value) => value is List ? value : const [];

bool _flag(dynamic value) {
  if (value == true || value == 1) return true;
  return value?.toString().toLowerCase() == 'true';
}

List<String> _strings(dynamic value) =>
    _list(value).map((item) => item.toString()).toList();

List<String> _departmentNames(dynamic value) => _list(value)
    .map((item) => item is Map ? _map(item)['name'] : item)
    .map((item) => item?.toString().trim() ?? '')
    .where((item) => item.isNotEmpty)
    .toList();

int _integer(dynamic value, int fallback) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;

Map<int, int> _intMap(dynamic value) => _map(value).map(
  (key, item) => MapEntry(int.tryParse(key) ?? 0, _integer(item, 0)),
)..remove(0);

Map<String, Set<String>> _setMap(dynamic value) =>
    _map(value).map((key, item) => MapEntry(key, _strings(item).toSet()));

Map<String, List<String>> _stringListMap(dynamic value) =>
    _map(value).map((key, item) => MapEntry(key, _strings(item)));

EmployeeAccount _account(Map<String, dynamic> data) => EmployeeAccount(
  id: data['id']?.toString() ?? '',
  password: '',
  name: data['name']?.toString() ?? '',
  department: data['department']?.toString() ?? '',
  affiliation: data['affiliation']?.toString() ?? '',
  position: data['position']?.toString() ?? '',
  hireDate: data['hireDate']?.toString() ?? '',
  isAdmin:
      _flag(data['isAdmin']) ||
      _flag(data['is_staff']) ||
      _flag(data['isStaff']),
  canChangeAdminOtp: data['canChangeAdminOtp'] == true,
  annualLeaveDays: (data['annualLeaveDays'] as num?)?.toDouble(),
  monthlyLeaveDays: (data['monthlyLeaveDays'] as num?)?.toDouble(),
  annualLeaveYear: (data['annualLeaveYear'] as num?)?.toInt(),
  monthlyLeaveYear: (data['monthlyLeaveYear'] as num?)?.toInt(),
  leaveBalanceAdjustment:
      (data['leaveBalanceAdjustment'] as num?)?.toDouble() ?? 0,
  retiredAt: data['retiredAt']?.toString(),
  retirementReason: data['retirementReason']?.toString() ?? '',
);

ApprovalFormTemplate _formTemplate(Map<String, dynamic> data) =>
    ApprovalFormTemplate(
      id: data['id']?.toString() ?? '',
      category: data['category']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      description: data['description']?.toString() ?? '',
      defaultTitle: data['defaultTitle']?.toString() ?? '',
      defaultContent: data['defaultContent']?.toString() ?? '',
      receivers: _strings(data['receivers']),
      references: _strings(data['references']),
      viewers: _strings(data['viewers']),
      publicReceivers: _strings(data['publicReceivers']),
      cooperationDepartment: data['cooperationDepartment']?.toString() ?? '',
      agreement: data['agreement']?.toString() ?? '',
      documentLayout: data['documentLayout']?.toString() ?? 'basic',
      lineItemRows: _integer(data['lineItemRows'], 8),
      approvalLines: _list(data['approvalLines'])
          .map(_map)
          .map(
            (line) => ApprovalLinePreset(
              id: line['id']?.toString() ?? '',
              name: line['name']?.toString() ?? '',
              userIds: _strings(line['userIds']),
            ),
          )
          .where((line) => line.id.isNotEmpty && line.name.isNotEmpty)
          .toList(),
    );

LeaveRequest _leaveRequest(Map<String, dynamic> data) => LeaveRequest(
  id: data['id']?.toString() ?? '',
  userId: data['userId']?.toString() ?? '',
  type: data['type']?.toString() ?? '',
  startDate: data['startDate']?.toString() ?? '',
  endDate: data['endDate']?.toString() ?? '',
  days: (data['days'] as num?)?.toDouble() ?? 0,
  leaveYear: (data['leaveYear'] as num?)?.toInt(),
  reason: data['reason']?.toString() ?? '',
  status: data['status']?.toString() == '승인'
      ? '승인완료'
      : data['status']?.toString() ?? '승인대기',
  ceoStatus: data['ceoStatus']?.toString() ?? '진행중',
  approvalLine: _list(data['approvalLine'])
      .map(_map)
      .map(
        (step) => LeaveApprovalStep(
          userId: step['userId']?.toString() ?? '',
          name: step['name']?.toString() ?? '',
          department: step['department']?.toString() ?? '',
          position: step['position']?.toString() ?? '',
          status: step['status']?.toString() ?? '예정',
        ),
      )
      .where((step) => step.userId.isNotEmpty)
      .toList(),
  rejectedBy: data['rejectedBy']?.toString() ?? '',
  rejectionReason: data['rejectionReason']?.toString() ?? '',
  directEntry: data['directEntry'] == true,
  registeredBy: data['registeredBy']?.toString() ?? '',
);

PortalNotice _notice(Map<String, dynamic> data) => PortalNotice(
  id: data['id']?.toString() ?? '',
  title: data['title']?.toString() ?? '',
  content: data['content']?.toString() ?? '',
  authorName: data['authorName']?.toString() ?? '',
  createdAt: data['createdAt']?.toString() ?? '',
  updatedAt: data['updatedAt']?.toString() ?? '',
  isPinned: data['isPinned'] == true,
  isDraft: data['isDraft'] == true,
  // 이전 공지에는 isPublished 값이 없음
  // 임시저장으로 표시된 것만 제외하고 홈 화면에 계속 노출함
  isPublished: data['isPublished'] != false && data['isDraft'] != true,
  draftExpiresAt: data['draftExpiresAt']?.toString(),
  attachments: _list(data['attachments']).map((item) {
    final entry = _map(item);
    return PortalNoticeAttachment(
      id: entry['id']?.toString(),
      name: entry['name']?.toString() ?? '',
      mimeType: entry['mimeType']?.toString() ?? 'application/octet-stream',
      size: (entry['size'] as num?)?.toInt() ?? 0,
    );
  }).toList(),
);

String _erpPortalName(String? value) {
  final portalName = (value ?? '').trim();
  if (portalName.isEmpty || portalName.contains('전자결재')) return '우리기술 ERP';
  return portalName.replaceAll('더우리기술', '우리기술');
}
