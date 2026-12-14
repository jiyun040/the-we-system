import 'package:flutter/material.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';

import 'approval_board_post_detail.dart';

/// 게시글 목록의 카드 한 장
class ApprovalBoardPostCard extends StatelessWidget {
  const ApprovalBoardPostCard({
    super.key,
    required this.post,
    required this.canManage,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenAttachment,
  });

  final Map<String, dynamic> post;

  /// 수정·삭제 버튼 표시 여부
  final bool canManage;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<BoardAttachmentInfo> onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: TheWeColor.surfaceAlt,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post['title']?.toString() ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TheWeTextStyle.subtitle,
              ),
              const SizedBox(height: 4),
              Text(
                '${post['authorName'] ?? ''} · ${formatBoardCreatedAt(post['createdAt'])}',
                style: TheWeTextStyle.caption,
              ),
              const SizedBox(height: 12),
              Text(
                post['content']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TheWeTextStyle.body,
              ),
              const SizedBox(height: 8),
              for (final attachment in BoardAttachmentInfo.listFrom(
                post['attachments'],
              ))
                TextButton.icon(
                  onPressed: () => onOpenAttachment(attachment),
                  icon: const Icon(Icons.attach_file),
                  label: Text(attachment.name),
                ),
              if (canManage)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: onEdit,
                      style: TextButton.styleFrom(
                        foregroundColor: TheWeColor.blue300,
                      ),
                      child: const Text('수정'),
                    ),
                    TextButton(
                      onPressed: onDelete,
                      style: TextButton.styleFrom(
                        foregroundColor: TheWeColor.danger,
                      ),
                      child: const Text('삭제'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
