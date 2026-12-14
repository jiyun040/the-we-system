import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/core/platform/link_download.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_document_sheet_attachments.dart';

const _previewMaxBytes = 30 * 1024 * 1024;

bool _canPreview(String name, String mimeType, int size) {
  if (size > _previewMaxBytes) return false;
  final lower = name.toLowerCase();
  return mimeType.startsWith('image/') ||
      mimeType.startsWith('text/') ||
      mimeType == 'application/pdf' ||
      const [
        '.png', '.jpg', '.jpeg', '.gif', '.webp', '.pdf', //
        '.txt', '.csv', '.json', '.md', '.xml',
      ].any(lower.endsWith);
}

String formatBoardUploadPercent(int sent, int total) =>
    total <= 0 ? '0%' : '${(sent * 100 ~/ total).clamp(0, 100)}%';

Widget boardAttachmentChip({
  required String name,
  required VoidCallback onPressed,
  required VoidCallback? onDeleted,
}) => InputChip(
  avatar: const Icon(Icons.attach_file_outlined, size: 18),
  label: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 360),
    child: Text(name, overflow: TextOverflow.ellipsis),
  ),
  tooltip: '미리보기',
  onPressed: onPressed,
  onDeleted: onDeleted,
);

Future<Uint8List?> _fetchAttachment(
  BuildContext context,
  WidgetRef ref,
  BoardAttachmentInfo attachment,
) async {
  showTheWeSnackBar(
    context,
    message: '${attachment.name} 파일을 불러오는 중입니다.',
    type: TheWeSnackBarType.info,
  );
  try {
    final bytes = await BoardAttachmentApi(
      ref.read<Dio>(dioProvider),
    ).download(attachment.id);
    if (context.mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return bytes;
  } on ApiException catch (error) {
    if (context.mounted) {
      showTheWeSnackBar(
        context,
        message: '첨부파일을 불러오지 못했습니다. ${error.message}',
        type: TheWeSnackBarType.error,
      );
    }
    return null;
  }
}

Future<void> previewBoardPendingFile(
  BuildContext context,
  BoardPendingFile file,
) async {
  if (!_canPreview(file.name, file.mimeType, file.size)) {
    showTheWeSnackBar(
      context,
      message: '이 파일은 미리보기를 지원하지 않습니다. 올린 뒤 내려받아 확인해 주세요.',
      type: TheWeSnackBarType.info,
    );
    return;
  }
  final bytes = await file.file.readAsBytes();
  if (!context.mounted) return;
  await showApprovalAttachmentPreview(
    context,
    ApprovalAttachment.fromBytes(
      name: file.name,
      mimeType: file.mimeType,
      bytes: bytes,
    ),
  );
}

/// 미리보기 가능한 파일은 화면에 띄우고 나머지는 내려받음
Future<void> openBoardAttachment(
  BuildContext context,
  WidgetRef ref,
  BoardAttachmentInfo attachment,
) async {
  if (!_canPreview(attachment.name, attachment.mimeType, attachment.size)) {
    await downloadBoardAttachment(context, ref, attachment);
    return;
  }
  final bytes = await _fetchAttachment(context, ref, attachment);
  if (bytes == null || !context.mounted) return;
  await showApprovalAttachmentPreview(
    context,
    ApprovalAttachment.fromBytes(
      name: attachment.name,
      mimeType: attachment.mimeType,
      bytes: bytes,
    ),
  );
}

Future<void> downloadBoardAttachment(
  BuildContext context,
  WidgetRef ref,
  BoardAttachmentInfo attachment,
) async {
  showTheWeSnackBar(
    context,
    message: '${attachment.name} 다운로드를 시작합니다.',
    type: TheWeSnackBarType.info,
  );
  try {
    final url = await BoardAttachmentApi(
      ref.read<Dio>(dioProvider),
    ).downloadLink(attachment.id);
    await startLinkDownload(
      url: url,
      name: attachment.name,
      mimeType: attachment.mimeType,
    );
  } on ApiException catch (error) {
    if (!context.mounted) return;
    showTheWeSnackBar(
      context,
      message: '첨부파일을 내려받지 못했습니다. ${error.message}',
      type: TheWeSnackBarType.error,
    );
  } on Object {
    if (!context.mounted) return;
    showTheWeSnackBar(
      context,
      message: '첨부파일을 내려받지 못했습니다. 잠시 후 다시 시도해 주세요.',
      type: TheWeSnackBarType.error,
    );
  }
}
