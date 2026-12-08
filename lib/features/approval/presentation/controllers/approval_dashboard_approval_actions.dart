import 'package:the_we_system/features/approval/presentation/controllers/approval_provider_helpers.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';

const approvalPostActionRefreshTimeout = Duration(seconds: 3);

extension ApprovalDashboardApprovalActions on ApprovalDashboardController {
  Future<void> updateMaterialPhotos(
    String documentId,
    Map<String, String> photos,
  ) async {
    try {
      replaceApprovalDocument(
        this,
        await api.updateMaterialPhotos(documentId, photos),
      );
    } catch (error) {
      reportOperationError(error, fallback: '자재 사진을 저장하지 못했습니다.');
    }
  }

  Future<void> requestMaterialFinalApproval(String documentId) async {
    try {
      replaceApprovalDocument(
        this,
        await api.requestMaterialFinalApproval(documentId),
      );
    } catch (error) {
      reportOperationError(error, fallback: '2차 최종승인을 요청하지 못했습니다.');
    }
  }

  Future<bool> approveDocument(
    String documentId, {
    required String action,
    required String rejectionReason,
  }) async {
    try {
      if (documentId.startsWith('LEAVE-')) {
        final leaveId = documentId.startsWith('LEAVE-DOC-')
            ? documentId.substring('LEAVE-DOC-'.length)
            : documentId;
        await api.actOnLeave(
          leaveId,
          approve: action != '반려',
          rejectionReason: rejectionReason,
        );
      } else {
        final document = await api.actOnDocument(
          documentId,
          approve: action != '반려',
          rejectionReason: rejectionReason,
        );
        replaceApprovalDocument(this, document);
        return true;
      }
    } catch (error) {
      reportOperationError(error, fallback: '결재 처리를 완료하지 못했습니다.');
      return false;
    }
    await refreshInBackground().timeout(
      approvalPostActionRefreshTimeout,
      onTimeout: () {},
    );
    return true;
  }

  Future<void> cancelSubmission(String documentId) async {
    try {
      final document = await api.cancelDocument(documentId);
      replaceApprovalDocument(this, document);
    } catch (error) {
      reportOperationError(error, fallback: '상신 취소를 완료하지 못했습니다.');
    }
  }
}
