part of 'approval_admin_notices.dart';

extension _NoticeEditor on AdminNoticeManagement {
  Future<void> _showNoticeEditor(
    BuildContext context,
    WidgetRef ref, {
    PortalNotice? notice,
  }) async {
    final pageContext = context;
    final title = TextEditingController(text: notice?.title ?? '');
    final content = TextEditingController(text: notice?.content ?? '');
    var isPinned = notice?.isPinned ?? false;
    final attachments = <PortalNoticeAttachment>[...?notice?.attachments];
    var saving = false;
    var draggingFiles = false;
    var error = '';
    Future<void> addFiles(
      List<XFile> files,
      BuildContext dialogContext,
      void Function(void Function()) setDialogState,
    ) async {
      try {
        var total = attachments.fold<int>(0, (sum, item) => sum + item.size);
        for (final file in files) {
          final bytes = await file.readAsBytes();
          if (bytes.isEmpty ||
              bytes.length > 10 * 1024 * 1024 ||
              total + bytes.length > 14 * 1024 * 1024 ||
              attachments.length >= 10) {
            if (dialogContext.mounted) {
              setDialogState(
                () => error = '첨부파일은 개별 10MB, 전체 14MB, 최대 10개까지 가능합니다.',
              );
            }
            return;
          }
          total += bytes.length;
          attachments.add(
            PortalNoticeAttachment(
              name: file.name,
              mimeType: file.mimeType ?? 'application/octet-stream',
              size: bytes.length,
              base64Data: base64Encode(bytes),
            ),
          );
        }
        if (dialogContext.mounted) setDialogState(() => error = '');
      } catch (cause, stackTrace) {
        logSwallowedError(cause, stackTrace);
        if (dialogContext.mounted) {
          setDialogState(() => error = '첨부파일을 읽지 못했습니다. 다시 선택해 주세요.');
        }
      }
    }

    // 저장 성공 시 창을 닫고 안내, 실패 시 오류 문구 표시
    Future<void> submit(
      BuildContext dialogContext,
      StateSetter setDialogState, {
      required bool isDraft,
      required String successMessage,
    }) async {
      setDialogState(() {
        saving = true;
        error = '';
      });
      final message = await ref
          .read(approvalDashboardControllerProvider.notifier)
          .saveNotice(
            noticeId: notice?.id,
            title: title.text,
            content: content.text,
            isPinned: isPinned,
            isDraft: isDraft,
            // 미개시 공지는 수정 저장 후에도 미개시 유지
            isPublished:
                notice == null || notice.isDraft || notice.isPublished,
            attachments: attachments,
          );
      if (!dialogContext.mounted) return;
      if (message != null) {
        setDialogState(() {
          saving = false;
          error = message;
        });
        return;
      }
      Navigator.pop(dialogContext);
      showTheWeSnackBar(pageContext, message: successMessage);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          key: const ValueKey('admin-notice-editor'),
          backgroundColor: TheWeColor.surfaceAlt,
          title: Text(
            notice == null
                ? '공지 작성'
                : notice.isDraft
                ? '임시저장본 이어 쓰기'
                : '공지 수정',
          ),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const ValueKey('admin-notice-title-field'),
                    controller: title,
                    maxLength: 200,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: '제목'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('admin-notice-content-field'),
                    controller: content,
                    minLines: 6,
                    maxLines: 12,
                    decoration: const InputDecoration(labelText: '내용'),
                  ),
                  if (notice == null || notice.isDraft) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '임시저장본은 마지막 저장 후 7일 동안 보관되며, 이후 자동 폐기됩니다.',
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.black500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropTarget(
                    key: const ValueKey('admin-notice-drop-target'),
                    onDragEntered: (_) =>
                        setDialogState(() => draggingFiles = true),
                    onDragExited: (_) =>
                        setDialogState(() => draggingFiles = false),
                    onDragDone: (details) async {
                      setDialogState(() => draggingFiles = false);
                      if (!saving) {
                        await addFiles(
                          details.files,
                          dialogContext,
                          setDialogState,
                        );
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: draggingFiles
                            ? TheWeColor.blueSurface
                            : TheWeColor.white,
                        border: Border.all(
                          color: draggingFiles
                              ? TheWeColor.blue300
                              : TheWeColor.black300,
                          width: draggingFiles ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('admin-notice-add-attachment'),
                            onPressed: saving
                                ? null
                                : () async {
                                    final files = await openFiles();
                                    if (!dialogContext.mounted) return;
                                    await addFiles(
                                      files,
                                      dialogContext,
                                      setDialogState,
                                    );
                                  },
                            icon: const Icon(Icons.attach_file),
                            label: const Text('이미지·파일 첨부'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            draggingFiles
                                ? '여기에 놓으면 파일이 첨부됩니다.'
                                : '파일을 이 영역으로 드래그해도 됩니다.',
                            style: TheWeTextStyle.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ...attachments.asMap().entries.map(
                    (entry) => ListTile(
                      key: ValueKey('admin-notice-attachment-${entry.key}'),
                      dense: true,
                      onTap: () async {
                        try {
                          final attachment = entry.value;
                          final bytes = attachment.base64Data != null
                              ? base64Decode(attachment.base64Data!)
                              : await ref
                                    .read(theWeApiServiceProvider)
                                    .downloadNoticeAttachment(
                                      notice!.id,
                                      attachment.id!,
                                    );
                          if (!dialogContext.mounted) return;
                          await showApprovalAttachmentPreview(
                            dialogContext,
                            ApprovalAttachment.fromBytes(
                              name: attachment.name,
                              mimeType: attachment.mimeType,
                              bytes: bytes,
                            ),
                          );
                        } catch (cause, stackTrace) {
                          logSwallowedError(cause, stackTrace);
                          if (dialogContext.mounted) {
                            setDialogState(() => error = '첨부파일을 열지 못했습니다.');
                          }
                        }
                      },
                      leading: Icon(
                        entry.value.mimeType.startsWith('image/')
                            ? Icons.image_outlined
                            : Icons.insert_drive_file_outlined,
                      ),
                      title: Text(
                        entry.value.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${(entry.value.size / 1024).toStringAsFixed(1)}KB',
                      ),
                      trailing: IconButton(
                        key: ValueKey(
                          'admin-notice-remove-attachment-${entry.key}',
                        ),
                        tooltip: '첨부파일 제거',
                        onPressed: saving
                            ? null
                            : () => setDialogState(
                                () => attachments.removeAt(entry.key),
                              ),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
                  CheckboxListTile(
                    key: const ValueKey('admin-notice-pinned-field'),
                    contentPadding: EdgeInsets.zero,
                    value: isPinned,
                    onChanged: saving
                        ? null
                        : (value) =>
                              setDialogState(() => isPinned = value ?? false),
                    title: const Text('상단 고정'),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  if (error.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        error,
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.danger,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('취소'),
            ),
            if (notice == null || notice.isDraft)
              OutlinedButton(
                key: const ValueKey('admin-notice-save-draft-button'),
                onPressed: saving
                    ? null
                    : () => submit(
                        dialogContext,
                        setDialogState,
                        isDraft: true,
                        successMessage: '임시저장했습니다. 7일 후 자동 폐기됩니다.',
                      ),
                child: Text(saving ? '저장 중...' : '임시저장'),
              ),
            FilledButton(
              key: const ValueKey('admin-notice-save-button'),
              onPressed: saving
                  ? null
                  : () => submit(
                      dialogContext,
                      setDialogState,
                      isDraft: false,
                      successMessage: notice == null
                          ? '공지사항을 작성했습니다.'
                          : '공지사항을 수정했습니다.',
                    ),
              child: Text(
                saving
                    ? '저장 중...'
                    : notice?.isDraft == true
                    ? '공지 게시'
                    : '저장',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
