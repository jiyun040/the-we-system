import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/auth_token_store.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/domain/entities/form/approval_form.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';

part 'the_we_api_mappers.dart';
part 'the_we_bootstrap_data.dart';

class TheWeApiService {
  TheWeApiService(this._dio, this._tokenStore);

  final Dio _dio;
  final AuthTokenStore _tokenStore;

  Future<void> unregisterDeviceToken(String token) => _guard(() async {
    await _dio.delete<void>('/notifications/devices', data: {'token': token});
  });

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<bool> hasStoredToken() async {
    final token = await _tokenStore.read();
    return token != null && token.isNotEmpty;
  }

  Future<void> login(String id, String password) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'id': id, 'password': password},
    );
    final token = response.data?['token']?.toString() ?? '';
    if (token.isEmpty) throw const ApiException('로그인 토큰을 받지 못했습니다.');
    await _tokenStore.write(token);
  });

  Future<void> register({
    required String id,
    required String password,
    required String name,
    required String department,
    required String position,
  }) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/auth/register',
      data: {
        'id': id,
        'password': password,
        'name': name,
        'department': department,
        'position': position,
      },
    );
  });

  Future<void> logout() async {
    try {
      if (await hasStoredToken()) await _dio.post<void>('/auth/logout');
    } finally {
      await _tokenStore.clear();
    }
  }

  Future<bool> verifyPassword(String password) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/verify-password',
      data: {'password': password},
    );
    return response.data?['valid'] == true;
  });

  Future<bool> verifyAdminOtp(String otp) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/verify-otp',
      data: {'otp': otp},
    );
    return response.data?['valid'] == true;
  });

  Future<void> changeAdminOtp({
    required String currentOtp,
    required String newOtp,
  }) => _guard(() async {
    await _dio.post<void>(
      '/admin/change-otp',
      data: {'currentOtp': currentOtp, 'newOtp': newOtp},
    );
  });

  Future<PortalNotice> createNotice({
    required String title,
    required String content,
    required bool isPinned,
    required bool isDraft,
    bool isPublished = true,
    required List<PortalNoticeAttachment> attachments,
  }) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/notices',
      data: _noticePayload(
        title,
        content,
        isPinned,
        isDraft,
        isPublished,
        attachments,
      ),
    );
    return _notice(response.data ?? <String, dynamic>{});
  });

  Future<PortalNotice> updateNotice(
    String id, {
    required String title,
    required String content,
    required bool isPinned,
    required bool isDraft,
    bool isPublished = true,
    required List<PortalNoticeAttachment> attachments,
  }) => _guard(() async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/notices/$id',
      data: _noticePayload(
        title,
        content,
        isPinned,
        isDraft,
        isPublished,
        attachments,
      ),
    );
    return _notice(response.data ?? <String, dynamic>{});
  });

  Future<void> deleteNotice(String id) => _guard(() async {
    await _dio.delete<void>('/notices/$id');
  });

  Future<Uint8List> downloadNoticeAttachment(
    String noticeId,
    String attachmentId,
  ) => _guard(() async {
    final response = await _dio.get<List<int>>(
      '/notices/$noticeId/attachments/$attachmentId',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const []);
  });

  Future<RemoteBootstrapData> fetchBootstrap() => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>('/bootstrap');
    final data = response.data ?? <String, dynamic>{};
    final settings = _map(data['settings']);
    Uint8List? logoBytes;
    final logo = settings['customLogoBase64']?.toString() ?? '';
    if (logo.isNotEmpty) {
      try {
        logoBytes = base64Decode(logo);
      } on FormatException {
        logoBytes = null;
      }
    }
    var leaveRequests = _list(
      data['leaveRequests'],
    ).map((item) => _leaveRequest(_map(item))).toList();
    final currentUser = _account(_map(data['currentUser']));
    if (currentUser.isAdmin) {
      try {
        final leaveResponse = await _dio.get<dynamic>('/leave/requests');
        final leaveData = leaveResponse.data;
        final leaveItems = leaveData is List
            ? leaveData
            : _list(
                leaveData is Map<String, dynamic>
                    ? (leaveData['requests'] ??
                          leaveData['items'] ??
                          leaveData['data'])
                    : null,
              );
        if (leaveItems.isNotEmpty) {
          leaveRequests = leaveItems
              .map((item) => _leaveRequest(_map(item)))
              .toList();
        }
      } on DioException {
        // 이 API가 없는 배포 환경에서는 bootstrap 데이터를 그대로 사용
      }
    }
    return RemoteBootstrapData(
      currentUser: currentUser,
      accounts: _list(
        data['accounts'],
      ).map((item) => _account(_map(item))).toList(),
      departments: _departmentNames(data['departments']),
      frequentForms: _list(
        data['frequentForms'],
      ).map((item) => ApprovalForm.fromJson(_map(item))).toList(),
      formTemplates: _list(
        data['formTemplates'],
      ).map((item) => _formTemplate(_map(item))).toList(),
      disabledFormTemplateIds: _strings(
        data['disabledFormTemplateIds'],
      ).toSet(),
      documents: _list(
        data['documents'],
      ).map((item) => ApprovalDocument.fromJson(_map(item))).toList(),
      restrictedDocumentIds: _strings(data['restrictedDocumentIds']).toSet(),
      leaveRequests: leaveRequests,
      notices: _list(
        data['notices'],
      ).map((item) => _notice(_map(item))).toList(),
      acknowledgedLeaveRequestIds: _strings(
        data['acknowledgedLeaveRequestIds'],
      ).toSet(),
      acknowledgedLeaveRejectionIds: _strings(
        data['acknowledgedLeaveRejectionIds'],
      ).toSet(),
      portalName: _erpPortalName(settings['portalName']?.toString()),
      annualLeaveByYear: _intMap(settings['annualLeaveByYear']),
      monthlyLeavePerMonth: _integer(settings['monthlyLeavePerMonth'], 1),
      adminOtpEnabled: settings['adminOtpEnabled'] != false,
      settingsPasswordEnabled: settings['settingsPasswordEnabled'] != false,
      adminDocumentAccessEnabled:
          settings['adminDocumentAccessEnabled'] != false,
      customLogoBytes: logoBytes,
      customLogoFileName: settings['customLogoFileName']?.toString(),
      enabledAppIds: _strings(settings['enabledAppIds']).toSet(),
      organizationWideDocumentCategories: _strings(
        settings['organizationWideDocumentCategories'],
      ).toSet(),
      documentCategoryViewerIds: _setMap(settings['documentCategoryViewerIds']),
      leaveApprovalLines: _stringListMap(settings['leaveApprovalLines']),
    );
  });

  Future<ApprovalDocument> createDraft({
    required ApprovalRequestDraft draft,
    List<Map<String, dynamic>>? steps,
  }) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/approvals/documents',
      data: _documentPayload(draft, steps: steps),
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<ApprovalDocument> updateDraft(
    String id, {
    required ApprovalRequestDraft draft,
    List<Map<String, dynamic>>? steps,
  }) => _guard(() async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/approvals/documents/$id',
      data: _documentPayload(draft, includeForm: false, steps: steps),
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<ApprovalDocument> fetchDocument(String id) => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/approvals/documents/$id',
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<void> deleteDraft(String id) => _guard(() async {
    await _dio.delete<void>('/approvals/documents/$id');
  });

  Future<ApprovalDocument> submitDocument(String id) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/approvals/documents/$id/submit',
      data: const <String, dynamic>{},
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<ApprovalDocument> updateMaterialPhotos(
    String id,
    Map<String, String> photos,
  ) => _guard(() async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/approvals/documents/$id/material-photos',
      data: photos,
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<ApprovalDocument> requestMaterialFinalApproval(String id) =>
      _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/approvals/documents/$id/material-final-approval',
          data: const <String, dynamic>{},
        );
        return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
      });

  Future<ApprovalDocument> actOnDocument(
    String id, {
    required bool approve,
    required String rejectionReason,
  }) => _guard(() async {
    final action = approve ? 'approve' : 'reject';
    final response = await _dio.post<Map<String, dynamic>>(
      '/approvals/$id/$action',
      data: {'rejectionReason': rejectionReason},
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<ApprovalDocument> cancelDocument(String id) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/approvals/$id/cancel',
      data: const <String, dynamic>{},
    );
    return ApprovalDocument.fromJson(response.data ?? <String, dynamic>{});
  });

  Future<void> createLeave({
    String? userId,
    required String type,
    required String startDate,
    required String endDate,
    required double days,
    required String reason,
    bool directEntry = false,
  }) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/leave/requests',
      data: {
        'userId': ?userId,
        'type': type,
        'startDate': startDate,
        'endDate': endDate,
        'days': days,
        'reason': reason,
        'directEntry': directEntry,
      },
    );
  });

  Future<void> updateLeave({
    required String id,
    required String type,
    required String startDate,
    required String endDate,
    required double days,
    required String reason,
  }) => _guard(() async {
    await _dio.patch<Map<String, dynamic>>(
      '/leave/requests/$id',
      data: {
        'type': type,
        'startDate': startDate,
        'endDate': endDate,
        'days': days,
        'reason': reason,
      },
    );
  });

  Future<void> deleteLeave(String id) => _guard(() async {
    await _dio.delete<Map<String, dynamic>>('/leave/requests/$id');
  });

  Future<void> actOnLeave(
    String id, {
    required bool approve,
    String rejectionReason = '',
  }) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/leave/requests/$id/${approve ? 'approve' : 'reject'}',
      data: approve
          ? const <String, dynamic>{}
          : {'rejectionReason': rejectionReason},
    );
  });

  Future<void> acknowledgeLeave(String id) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/leave/requests/$id/acknowledge',
      data: const <String, dynamic>{},
    );
  });

  Future<void> acknowledgeLeaveRejection(String id) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/leave/requests/$id/acknowledge-rejection',
      data: const <String, dynamic>{},
    );
  });

  Future<void> createEmployee(Map<String, dynamic> data) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/organization/employees',
      data: data,
    );
  });

  Future<void> updateEmployee(String id, Map<String, dynamic> data) =>
      _guard(() async {
        await _dio.patch<Map<String, dynamic>>(
          '/organization/employees/$id',
          data: data,
        );
      });

  Future<void> deleteEmployee(String id) => _guard(() async {
    await _dio.delete<void>('/organization/employees/$id');
  });

  Future<void> createDepartment(String name) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/organization/departments',
      data: {'name': name},
    );
  });

  Future<void> reorderDepartments(List<String> departments) => _guard(() async {
    await _dio.patch<Map<String, dynamic>>(
      '/organization/departments/reorder',
      data: {'departments': departments},
    );
  });

  Future<void> renameDepartment(String currentName, String nextName) =>
      _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/organization/departments',
        );
        final departments = _list(response.data?['departments']);
        final department = departments
            .map(_map)
            .where((item) => item['name']?.toString() == currentName)
            .firstOrNull;
        if (department == null) throw const ApiException('부서를 찾을 수 없습니다.');
        await _dio.patch<Map<String, dynamic>>(
          '/organization/departments/${department['id']}',
          data: {'name': nextName},
        );
      });

  Future<void> deleteDepartment(String name) => _guard(() async {
    final id = await _departmentId(name);
    await _dio.delete<void>('/organization/departments/$id');
  });

  Future<Object> _departmentId(String name) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/organization/departments',
    );
    final department = _list(
      response.data?['departments'],
    ).map(_map).where((item) => item['name']?.toString() == name).firstOrNull;
    if (department == null) throw const ApiException('부서를 찾을 수 없습니다.');
    return department['id']!;
  }

  Future<void> updateSettings(Map<String, dynamic> data) => _guard(() async {
    await _dio.patch<Map<String, dynamic>>('/settings', data: data);
  });

  Future<void> setFormEnabled(String id, bool enabled) => _guard(() async {
    await _dio.patch<Map<String, dynamic>>(
      '/approval-forms/$id',
      data: {'enabled': enabled},
    );
  });

  Future<void> saveForm({String? id, required Map<String, dynamic> data}) =>
      _guard(() async {
        if (id == null) {
          await _dio.post<Map<String, dynamic>>('/approval-forms', data: data);
        } else {
          await _dio.patch<Map<String, dynamic>>(
            '/approval-forms/$id',
            data: data,
          );
        }
      });

  Future<void> deleteForm(String id) => _guard(() async {
    await _dio.delete<void>('/approval-forms/$id');
  });
}
