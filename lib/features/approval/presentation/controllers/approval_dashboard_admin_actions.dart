import 'dart:math' as math;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/features/approval/presentation/controllers/admin_mode_restore_intent.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_controller_models.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_provider_helpers.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';

part 'approval_dashboard_employee_actions.dart';
part 'approval_dashboard_leave_actions.dart';
part 'approval_dashboard_department_actions.dart';

extension ApprovalDashboardAdminActions on ApprovalDashboardController {
  void syncRemote(Future<void> Function() operation) {
    unawaited(
      operation().then((_) => reloadRemoteState()).catchError((Object error) {
        debugPrint('서버 동기화 실패: $error');
        reportOperationError(error, fallback: '변경사항을 서버에 저장하지 못했습니다.');
      }),
    );
  }

  Future<bool> enterAdminMode(String otp) async {
    try {
      final current = currentDashboardState;
      if (current == null ||
          current.currentUser?.canAccessAdminMode != true ||
          !await api.verifyAdminOtp(otp)) {
        return false;
      }
      setApprovalDashboardState(
        this,
        (value) => value.copyWith(adminMode: true),
      );
      unawaited(
        reloadRemoteState(adminMode: true).catchError((error) {
          debugPrint('관리자 데이터 새로고침 실패: $error');
        }),
      );
      try {
        await rememberAdminModeForRefresh(current.currentUser!.id);
      } catch (error) {
        debugPrint('관리자 모드 새로고침 상태 저장 실패: $error');
      }
      return true;
    } catch (error) {
      reportOperationError(error, fallback: '관리자 인증을 완료하지 못했습니다.');
      return false;
    }
  }

  Future<void> leaveAdminMode() async {
    await clearAdminModeRefreshIntent();
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(adminMode: false),
    );
  }

  Future<bool> verifyCurrentPassword(String password) async {
    try {
      return await api.verifyPassword(password);
    } catch (error) {
      reportOperationError(error, fallback: '비밀번호 확인을 완료하지 못했습니다.');
      return false;
    }
  }

  Future<String?> changeAdminOtp({
    required String currentOtp,
    required String newOtp,
  }) async {
    try {
      await api.changeAdminOtp(currentOtp: currentOtp, newOtp: newOtp);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: 'OTP 번호를 변경하지 못했습니다.');
    }
  }

  Future<String?> saveNotice({
    String? noticeId,
    required String title,
    required String content,
    required bool isPinned,
    required bool isDraft,
    bool isPublished = true,
    required List<PortalNoticeAttachment> attachments,
  }) async {
    final current = currentDashboardState;
    if (current?.canManageNotices != true) {
      return '관리자 계정만 공지사항을 관리할 수 있습니다.';
    }
    final normalizedTitle = title.trim();
    final normalizedContent = content.trim();
    if (!isDraft && (normalizedTitle.isEmpty || normalizedContent.isEmpty)) {
      return '공지 제목과 내용을 모두 입력해 주세요.';
    }
    if (normalizedTitle.length > 200) {
      return '공지 제목은 200자 이하로 입력해 주세요.';
    }
    try {
      final notice = noticeId == null
          ? await api.createNotice(
              title: normalizedTitle,
              content: normalizedContent,
              isPinned: isPinned,
              isDraft: isDraft,
              isPublished: isPublished,
              attachments: attachments,
            )
          : await api.updateNotice(
              noticeId,
              title: normalizedTitle,
              content: normalizedContent,
              isPinned: isPinned,
              isDraft: isDraft,
              isPublished: isPublished,
              attachments: attachments,
            );
      setApprovalDashboardState(this, (value) {
        final notices = noticeId == null
            ? [notice, ...value.notices]
            : value.notices
                  .map((item) => item.id == noticeId ? notice : item)
                  .toList();
        notices.sort(_compareNotices);
        return value.copyWith(notices: notices);
      });
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: '공지사항을 저장하지 못했습니다.');
    }
  }

  Future<String?> deleteNotice(String noticeId) async {
    if (currentDashboardState?.canManageNotices != true) {
      return '관리자 계정만 공지사항을 관리할 수 있습니다.';
    }
    try {
      await api.deleteNotice(noticeId);
      setApprovalDashboardState(
        this,
        (value) => value.copyWith(
          notices: value.notices
              .where((notice) => notice.id != noticeId)
              .toList(),
        ),
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(error, fallback: '공지사항을 삭제하지 못했습니다.');
    }
  }

  void toggleApp(String appId, bool enabled) {
    setApprovalDashboardState(this, (value) {
      final enabledIds = {...value.enabledAppIds};
      if (enabled) {
        enabledIds.add(appId);
      } else {
        enabledIds.remove(appId);
      }
      return value.copyWith(enabledAppIds: enabledIds);
    });
    final enabledIds = {...?currentDashboardState?.enabledAppIds};
    if (enabled) {
      enabledIds.add(appId);
    } else {
      enabledIds.remove(appId);
    }
    syncRemote(
      () => api.updateSettings({'enabledAppIds': enabledIds.toList()}),
    );
  }

  void toggleFormTemplate(String templateId, bool enabled) {
    setApprovalDashboardState(this, (value) {
      final disabledIds = {...value.disabledFormTemplateIds};
      if (enabled) {
        disabledIds.remove(templateId);
      } else {
        disabledIds.add(templateId);
      }
      return value.copyWith(disabledFormTemplateIds: disabledIds);
    });
    syncRemote(() => api.setFormEnabled(templateId, enabled));
  }

  String? saveFormTemplate({
    String? templateId,
    required String category,
    required String name,
    required String description,
    required String defaultTitle,
    required String defaultContent,
    String documentLayout = ApprovalDocumentLayout.basic,
    int lineItemRows = 8,
    List<ApprovalLinePreset> approvalLines = const [],
  }) {
    final current = currentDashboardState;
    if (current == null) return '양식 정보를 불러오지 못했습니다.';
    if ([category, name, defaultTitle].any((value) => value.trim().isEmpty)) {
      return '분류, 양식명, 기본 제목을 입력해 주세요.';
    }

    final templates = [...current.formTemplates];
    if (templateId == null) {
      final nextId = 'custom-${DateTime.now().microsecondsSinceEpoch}';
      templates.add(
        ApprovalFormTemplate(
          id: nextId,
          category: category.trim(),
          name: name.trim(),
          description: description.trim(),
          defaultTitle: defaultTitle.trim(),
          defaultContent: defaultContent.trim(),
          receivers: const [],
          references: const [],
          viewers: const [],
          publicReceivers: const [],
          cooperationDepartment: '',
          agreement: '',
          documentLayout: documentLayout,
          lineItemRows: lineItemRows,
          approvalLines: approvalLines,
        ),
      );
    } else {
      final index = templates.indexWhere((item) => item.id == templateId);
      if (index < 0) return '수정할 양식을 찾지 못했습니다.';
      templates[index] = templates[index].copyWith(
        category: category.trim(),
        name: name.trim(),
        description: description.trim(),
        defaultTitle: defaultTitle.trim(),
        defaultContent: defaultContent.trim(),
        documentLayout: documentLayout,
        lineItemRows: lineItemRows,
        approvalLines: approvalLines,
      );
    }
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(formTemplates: templates),
    );
    final saved = currentDashboardState?.formTemplates
        .where(
          (item) =>
              item.id == templateId ||
              (templateId == null && item.name == name.trim()),
        )
        .lastOrNull;
    syncRemote(
      () => api.saveForm(
        id: templateId,
        data: {
          if (saved != null && templateId == null) 'id': saved.id,
          'category': category.trim(),
          'name': name.trim(),
          'description': description.trim(),
          'defaultTitle': defaultTitle.trim(),
          'defaultContent': defaultContent.trim(),
          'documentLayout': documentLayout,
          'lineItemRows': lineItemRows,
          'approvalLines': [
            for (final line in approvalLines)
              {'id': line.id, 'name': line.name, 'userIds': line.userIds},
          ],
        },
      ),
    );
    return null;
  }

  void deleteFormTemplate(String templateId) {
    setApprovalDashboardState(this, (value) {
      final disabledIds = {...value.disabledFormTemplateIds}
        ..remove(templateId);
      return value.copyWith(
        formTemplates: value.formTemplates
            .where((template) => template.id != templateId)
            .toList(),
        frequentForms: value.frequentForms
            .where((form) => form.id != templateId)
            .toList(),
        disabledFormTemplateIds: disabledIds,
      );
    });
    syncRemote(() => api.deleteForm(templateId));
  }

  void updatePortalName(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty) return;
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(portalName: normalized),
    );
    syncRemote(() => api.updateSettings({'portalName': normalized}));
  }

  String? updatePortalLogo(Uint8List bytes, String fileName) {
    if (bytes.isEmpty) return '선택한 로고 파일을 읽을 수 없습니다.';
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      return '로고 파일은 5MB 이하만 사용할 수 있습니다.';
    }
    setApprovalDashboardState(
      this,
      (value) =>
          value.copyWith(customLogoBytes: bytes, customLogoFileName: fileName),
    );
    syncRemote(
      () => api.updateSettings({
        'customLogoBase64': base64Encode(bytes),
        'customLogoFileName': fileName,
      }),
    );
    return null;
  }

  void resetPortalLogo() {
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(clearCustomLogo: true),
    );
    syncRemote(
      () => api.updateSettings({
        'customLogoBase64': '',
        'customLogoFileName': '',
      }),
    );
  }

  void updateSecurityPolicy({
    bool? adminOtpEnabled,
    bool? settingsPasswordEnabled,
    bool? adminDocumentAccessEnabled,
  }) {
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        adminOtpEnabled: adminOtpEnabled,
        settingsPasswordEnabled: settingsPasswordEnabled,
        adminDocumentAccessEnabled: adminDocumentAccessEnabled,
      ),
    );
    syncRemote(
      () => api.updateSettings({
        'adminOtpEnabled': ?adminOtpEnabled,
        'settingsPasswordEnabled': ?settingsPasswordEnabled,
        'adminDocumentAccessEnabled': ?adminDocumentAccessEnabled,
      }),
    );
  }

  Future<String?> saveDocumentCategoryAccess({
    required Set<String> organizationWideCategories,
    required Map<String, Set<String>> viewerIds,
  }) async {
    final current = currentDashboardState;
    if (current == null) return '결재 문서 설정을 불러오지 못했습니다.';
    final categories = current.formTemplates
        .map((template) => template.category)
        .where((category) => category.isNotEmpty)
        .toSet();
    final normalizedWide = {
      for (final category in organizationWideCategories)
        if (categories.contains(category)) category,
    };
    final normalizedViewerIds = {
      for (final category in categories) category: {...?viewerIds[category]},
    };
    setApprovalDashboardState(
      this,
      (value) => value.copyWith(
        organizationWideDocumentCategories: normalizedWide,
        documentCategoryViewerIds: normalizedViewerIds,
      ),
    );
    try {
      await api.updateSettings({
        'organizationWideDocumentCategories': normalizedWide.toList(),
        'documentCategoryViewerIds': {
          for (final entry in normalizedViewerIds.entries)
            entry.key: entry.value.toList(),
        },
      });
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return userFacingErrorMessage(
        error,
        fallback: '결재 문서 열람 권한을 저장하지 못했습니다.',
      );
    }
  }

  String? setAdminPermission(String userId, bool enabled) {
    final account = currentDashboardState?.accounts
        .where((item) => item.id == userId)
        .firstOrNull;
    return account?.isAdmin == true && enabled
        ? null
        : '관리자 권한은 서버의 사용자 권한 설정에서 관리해 주세요.';
  }
}

bool _validLeaveDays(double? value) =>
    value != null && value.isFinite && value >= 0 && value <= 365;

List<String> _replaceUserId(List<String> values, String oldId, String newId) =>
    values.map((value) => value == oldId ? newId : value).toList();

int _compareNotices(PortalNotice left, PortalNotice right) {
  if (left.isDraft != right.isDraft) return left.isDraft ? -1 : 1;
  if (left.isPinned != right.isPinned) return left.isPinned ? -1 : 1;
  return right.createdAt.compareTo(left.createdAt);
}
