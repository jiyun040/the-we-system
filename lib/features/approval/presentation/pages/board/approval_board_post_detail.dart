import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';

import 'approval_board_attachments.dart';

/// 게시글 상세 창
/// 방 게시글은 마지막으로 읽은 글로 기록함
Future<void> showBoardPostDetail(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> post,
) async {
  final roomId = post['roomId']?.toString();
  if (roomId != null) {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('board-room-$roomId', post['id'].toString());
    if (!context.mounted) return;
  }
  final attachments = BoardAttachmentInfo.listFrom(post['attachments']);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => TheWeModalSurface(
      maxWidth: 720,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: post['title']?.toString() ?? '',
              onClose: () => Navigator.pop(dialogContext),
            ),
            Text(
              '${post['authorName'] ?? ''} · ${formatBoardCreatedAt(post['createdAt'])}',
              style: TheWeTextStyle.caption,
            ),
            const SizedBox(height: 18),
            SelectableText(
              post['content']?.toString() ?? '',
              style: TheWeTextStyle.body,
            ),
            if (attachments.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('첨부파일', style: TheWeTextStyle.subtitle),
              for (final attachment in attachments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.attach_file),
                  title: Text(attachment.name, overflow: TextOverflow.ellipsis),
                  onTap: () => openBoardAttachment(context, ref, attachment),
                  trailing: IconButton(
                    tooltip: '다운로드',
                    icon: const Icon(Icons.download_outlined),
                    onPressed: () =>
                        downloadBoardAttachment(context, ref, attachment),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

String formatBoardCreatedAt(Object? raw) {
  final parsed = DateTime.tryParse(raw?.toString() ?? '');
  if (parsed == null) return raw?.toString() ?? '';
  final value = parsed.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}.${two(value.month)}.${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}
