import 'package:flutter/material.dart';
import 'package:the_we_system/common/components/text_form_field.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';

import 'approval_dialog_layout.dart';
import 'approval_info_dialog.dart';

Future<void> showApprovalDecisionDialog(
  BuildContext context, {
  required ApprovalDocument document,
  required String action,
  required Future<void> Function(String rejectionReason) onConfirm,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => ApprovalDecisionDialog(
      document: document,
      action: action,
      onConfirm: onConfirm,
    ),
  );
}

class ApprovalDecisionDialog extends StatefulWidget {
  const ApprovalDecisionDialog({
    super.key,
    required this.document,
    required this.action,
    required this.onConfirm,
  });

  final ApprovalDocument document;
  final String action;
  final Future<void> Function(String rejectionReason) onConfirm;

  @override
  State<ApprovalDecisionDialog> createState() => _ApprovalDecisionDialogState();
}

class _ApprovalDecisionDialogState extends State<ApprovalDecisionDialog> {
  final _reasonController = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  bool get _isReject => widget.action == '반려';

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_submitting) return;
    final rejectionReason = _reasonController.text.trim();
    if (_isReject && rejectionReason.isEmpty) {
      setState(() => _errorText = '반려 사유를 입력해 주세요.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await widget.onConfirm(rejectionReason);
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: TheWeModalSurface(
        maxWidth: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '${widget.action}하기',
              onClose: _submitting ? null : () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 600,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ApprovalDialogInfoRow(
                    label: '결재문서명',
                    value: widget.document.title,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _isReject ? '반려 사유' : '결재의견',
                    style: TheWeTextStyle.body,
                  ),
                  const SizedBox(height: 8),
                  CustomTextFormField(
                    controller: _reasonController,
                    readOnly: _submitting,
                    minLines: 5,
                    maxLines: 5,
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: _isReject ? '반려 사유를 입력해 주세요.' : '의견을 작성해 주세요.',
                    ),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 16,
                          color: TheWeColor.danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _errorText!,
                            style: TheWeTextStyle.caption.copyWith(
                              color: TheWeColor.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_isReject) ...[
                    const SizedBox(height: 12),
                    Text(
                      '반려 시 기안자에게 수정 요청 알림이 발송됩니다.',
                      style: TheWeTextStyle.caption.copyWith(
                        color: TheWeColor.pink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            TheWeModalActions(
              primaryLabel: _submitting ? '처리 중...' : widget.action,
              secondaryLabel: '취소',
              primaryColor: widget.action == '승인'
                  ? TheWeColor.blue300
                  : TheWeColor.pink,
              onPrimaryPressed: _submitting ? null : _confirm,
              onSecondaryPressed: _submitting
                  ? null
                  : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

Future<ApprovalFormTemplate?> showDraftFormSelectionDialog(
  BuildContext context, {
  required List<ApprovalFormTemplate> templates,
}) async {
  if (templates.isEmpty) {
    showTheWeSnackBar(
      context,
      message: '사용 가능한 결재 양식이 없습니다. 관리자 설정에서 양식을 먼저 등록해 주세요.',
      type: TheWeSnackBarType.info,
    );
    return null;
  }

  return showDialog<ApprovalFormTemplate>(
    context: context,
    builder: (context) =>
        ApprovalDraftFormSelectionDialog(templates: templates),
  );
}

Future<void> showApprovalInfoDialog(
  BuildContext context, {
  required ApprovalDocument document,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => ApprovalInfoDialog(document: document),
  );
}

Future<bool?> showRequestApprovalDialog(
  BuildContext context, {
  required ApprovalDocument document,
}) {
  final controller = TextEditingController();
  var urgent = false;

  return showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => TheWeModalSurface(
        maxWidth: 600,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '결재요청',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ApprovalDialogInfoRow(label: '결재문서명', value: document.title),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text('기안의견', style: TheWeTextStyle.body),
                      ),
                      Expanded(
                        child: CustomTextFormField(
                          controller: controller,
                          minLines: 5,
                          maxLines: 5,
                          style: TheWeTextStyle.body.copyWith(
                            fontSize: 16,
                            height: 1.5,
                          ),
                          decoration: const InputDecoration(
                            hintText: '의견을 작성해 주세요.',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const SizedBox(width: 100),
                      Checkbox(
                        value: urgent,
                        onChanged: (value) =>
                            setState(() => urgent = value ?? false),
                      ),
                      Text('긴급', style: TheWeTextStyle.body),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '선택 시 결재자의 대기문서 가장 상단에 표시됩니다.',
                          style: TheWeTextStyle.caption.copyWith(
                            color: TheWeColor.black500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            TheWeModalActions(
              primaryLabel: '결재요청',
              secondaryLabel: '취소',
              primaryColor: TheWeColor.blue300,
              onPrimaryPressed: () => Navigator.of(context).pop(urgent),
              onSecondaryPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
