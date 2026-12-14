import 'approval_admin_dependencies.dart';
import 'approval_admin_direct_leave.dart';
import '../../widgets/approval_notice_detail_dialog.dart';
import '../../widgets/approval_document_sheet_attachments.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';
import 'dart:convert';

part 'approval_admin_notice_editor.dart';

class AdminNoticeManagement extends ConsumerWidget {
  const AdminNoticeManagement({super.key, required this.state});

  final ApprovalDashboardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!state.canManageNotices) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: adminSurface(),
        child: const Text('관리자 계정만 공지사항을 관리할 수 있습니다.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('공지사항 관리', style: TheWeTextStyle.title)),
            FilledButton.icon(
              key: const ValueKey('admin-notice-create-button'),
              onPressed: () => _showNoticeEditor(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('공지 작성'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.notices.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
            decoration: adminSurface(),
            alignment: Alignment.center,
            child: Text(
              '작성된 공지사항이 없습니다.',
              style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
            ),
          )
        else
          ...state.notices.map(
            (notice) => Padding(
              key: ValueKey('admin-notice-${notice.id}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: Ink(
                  width: double.infinity,
                  decoration: adminSurface(),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () =>
                        showApprovalNoticeDetailDialog(context, notice),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          if (notice.isPinned) ...[
                            const Icon(
                              Icons.push_pin_outlined,
                              color: TheWeColor.blue300,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                          ],
                          if (notice.isDraft) ...[
                            const Icon(
                              Icons.edit_note_outlined,
                              color: TheWeColor.blue300,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notice.title.isEmpty
                                      ? '(제목 없음)'
                                      : notice.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TheWeTextStyle.subtitle,
                                ),
                                const SizedBox(height: 8),
                                if (!notice.isDraft && !notice.isPublished)
                                  Text(
                                    '미개시',
                                    style: TheWeTextStyle.caption.copyWith(
                                      color: TheWeColor.danger,
                                    ),
                                  ),
                                Text(
                                  notice.content.isEmpty
                                      ? '(내용 없음)'
                                      : notice.content,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TheWeTextStyle.body,
                                ),
                                if (notice.isDraft &&
                                    notice.draftExpiresAt != null)
                                  Text(
                                    '${formatNoticeDate(notice.draftExpiresAt!)} 자동 폐기',
                                    style: TheWeTextStyle.caption.copyWith(
                                      color: TheWeColor.black500,
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                Text(
                                  '${notice.authorName} · ${formatNoticeDate(notice.createdAt)} · 첨부 ${notice.attachments.length}개',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TheWeTextStyle.caption.copyWith(
                                    color: TheWeColor.black500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: ValueKey('admin-notice-edit-${notice.id}'),
                            onPressed: () =>
                                _showNoticeEditor(context, ref, notice: notice),
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: notice.isDraft ? '임시저장본 이어 쓰기' : '공지 수정',
                          ),
                          TextButton(
                            key: ValueKey('admin-notice-publish-${notice.id}'),
                            onPressed: () =>
                                _toggleNoticePublished(context, ref, notice),
                            child: Text(
                              notice.isDraft || !notice.isPublished
                                  ? '개시'
                                  : '미개시',
                            ),
                          ),
                          IconButton(
                            key: ValueKey('admin-notice-delete-${notice.id}'),
                            onPressed: () =>
                                _deleteNotice(context, ref, notice),
                            icon: const Icon(Icons.delete_outline),
                            color: TheWeColor.danger,
                            tooltip: notice.isDraft ? '임시저장본 삭제' : '공지 삭제',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _toggleNoticePublished(
    BuildContext context,
    WidgetRef ref,
    PortalNotice notice,
  ) async {
    final publishing = notice.isDraft || !notice.isPublished;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => TheWeConfirmDialog(
        title: publishing ? '공지사항을 개시할까요?' : '공지사항을 미개시할까요?',
        message: publishing
            ? '개시하면 사용자들이 ‘${notice.title.isEmpty ? '(제목 없음)' : notice.title}’ 공지사항을 볼 수 있습니다.'
            : '미개시하면 관리자 목록에는 남아 있지만 사용자들에게는 표시되지 않습니다.',
        primaryLabel: publishing ? '개시' : '미개시',
        secondaryLabel: '취소',
        onPrimaryPressed: () => Navigator.of(dialogContext).pop(true),
        onSecondaryPressed: () => Navigator.of(dialogContext).pop(false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final message = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .saveNotice(
          noticeId: notice.id,
          title: notice.title,
          content: notice.content,
          isPinned: notice.isPinned,
          isDraft: false,
          isPublished: publishing,
          attachments: notice.attachments,
        );
    if (!context.mounted) return;
    showTheWeSnackBar(
      context,
      message: message ?? (publishing ? '공지사항을 개시했습니다.' : '공지사항을 미개시했습니다.'),
      type: message == null
          ? TheWeSnackBarType.success
          : TheWeSnackBarType.error,
    );
  }

  Future<void> _deleteNotice(
    BuildContext context,
    WidgetRef ref,
    PortalNotice notice,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => TheWeConfirmDialog(
        title: notice.isDraft ? '임시저장본을 삭제할까요?' : '공지사항을 삭제할까요?',
        message:
            '‘${notice.title.isEmpty ? '(제목 없음)' : notice.title}’은 삭제하면 다시 복구할 수 없습니다.',
        primaryLabel: '삭제',
        secondaryLabel: '취소',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.of(context).pop(true),
        onSecondaryPressed: () => Navigator.of(context).pop(false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final message = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .deleteNotice(notice.id);
    if (!context.mounted) return;
    showTheWeSnackBar(
      context,
      message: message ?? '공지사항을 삭제했습니다.',
      type: message == null
          ? TheWeSnackBarType.success
          : TheWeSnackBarType.error,
    );
  }
}
