import 'package:the_we_system/core/logging/log_swallowed_error.dart';

import 'dart:convert';

import 'approval_document_sheet_dependencies.dart';

class ApprovalDocumentAttachmentArea extends StatelessWidget {
  const ApprovalDocumentAttachmentArea({super.key, required this.files});

  final List<ApprovalAttachment> files;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: TheWeColor.surfaceAlt,
          border: Border.all(color: TheWeColor.black300.withValues(alpha: .4)),
        ),
        child: Text('첨부파일 ${files.length}개', style: TheWeTextStyle.subtitle),
      ),
      ...files.map((attachment) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: TheWeColor.black300.withValues(alpha: .4),
              ),
              right: BorderSide(
                color: TheWeColor.black300.withValues(alpha: .4),
              ),
              bottom: BorderSide(
                color: TheWeColor.black300.withValues(alpha: .4),
              ),
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                attachment.mimeType == 'application/pdf'
                    ? Icons.picture_as_pdf_outlined
                    : Icons.attach_file_outlined,
                color: attachment.mimeType == 'application/pdf'
                    ? TheWeColor.danger
                    : TheWeColor.blue300,
                size: 20,
              ),
              Text(attachment.name, style: TheWeTextStyle.body),
              Text(
                '(${_formatFileSize(attachment.sizeBytes)})',
                style: TheWeTextStyle.caption.copyWith(
                  color: TheWeColor.black500,
                ),
              ),
              OutlinedButton(
                onPressed: () =>
                    showApprovalAttachmentPreview(context, attachment),
                child: const Text('미리보기'),
              ),
              OutlinedButton(
                onPressed: () => _downloadAttachment(context, attachment),
                child: const Text('다운로드'),
              ),
            ],
          ),
        );
      }),
      const SizedBox(height: 12),
      TextField(
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          hintText: '댓글을 남겨보세요.',
          prefixIcon: const Icon(Icons.account_circle_outlined),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ],
  );
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  final kilobytes = bytes / 1024;
  if (kilobytes < 1024) {
    return '${kilobytes.toStringAsFixed(1)}KB';
  }
  return '${(kilobytes / 1024).toStringAsFixed(1)}MB';
}

Future<void> showApprovalAttachmentPreview(
  BuildContext context,
  ApprovalAttachment attachment,
) async {
  final name = attachment.name.toLowerCase();
  if (attachment.mimeType.startsWith('image/') ||
      name.endsWith('.png') ||
      name.endsWith('.jpg') ||
      name.endsWith('.jpeg') ||
      name.endsWith('.gif') ||
      name.endsWith('.webp')) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: TheWeColor.white,
        child: SizedBox(
          width: 900,
          height: MediaQuery.sizeOf(context).height * .8,
          child: Column(
            children: [
              ListTile(
                title: Text(attachment.name, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(dialogContext),
                ),
              ),
              Expanded(child: _RotatableImagePreview(attachment: attachment)),
            ],
          ),
        ),
      ),
    );
    return;
  }
  if (attachment.mimeType.startsWith('text/') ||
      name.endsWith('.txt') ||
      name.endsWith('.csv') ||
      name.endsWith('.json') ||
      name.endsWith('.md') ||
      name.endsWith('.xml')) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: TheWeColor.surfaceAlt,
        title: Text(attachment.name),
        content: SizedBox(
          width: 700,
          height: MediaQuery.sizeOf(context).height * .7,
          child: SingleChildScrollView(
            child: SelectableText(
              utf8.decode(attachment.bytes, allowMalformed: true),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
    return;
  }
  if (attachment.mimeType != 'application/pdf' && !name.endsWith('.pdf')) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: TheWeColor.surfaceAlt,
        title: Text(attachment.name),
        content: const Text('이 파일 형식은 앱에서 미리보기를 지원하지 않습니다. 파일을 내려받아 확인해 주세요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _downloadAttachment(context, attachment);
            },
            child: const Text('다운로드'),
          ),
        ],
      ),
    );
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (dialogContext) =>
        _AttachmentPreviewDialog(attachment: attachment),
  );
}

class _RotatableImagePreview extends StatefulWidget {
  const _RotatableImagePreview({required this.attachment});

  final ApprovalAttachment attachment;

  @override
  State<_RotatableImagePreview> createState() => _RotatableImagePreviewState();
}

class _RotatableImagePreviewState extends State<_RotatableImagePreview> {
  int _turns = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          tooltip: '90도 회전',
          onPressed: () => setState(() => _turns = (_turns + 1) % 4),
          icon: const Icon(Icons.rotate_right),
        ),
      ),
      Expanded(
        child: InteractiveViewer(
          child: RotatedBox(
            quarterTurns: _turns,
            child: Image.memory(widget.attachment.bytes),
          ),
        ),
      ),
    ],
  );
}

class _AttachmentPreviewDialog extends StatefulWidget {
  const _AttachmentPreviewDialog({required this.attachment});

  final ApprovalAttachment attachment;

  @override
  State<_AttachmentPreviewDialog> createState() =>
      _AttachmentPreviewDialogState();
}

class _AttachmentPreviewDialogState extends State<_AttachmentPreviewDialog> {
  final PdfViewerController _controller = PdfViewerController();
  int _rotation = 0;

  Future<void> _fitWidth() async {
    if (!_controller.isReady) return;
    await _controller.goTo(
      _controller.calcMatrixFitWidthForPage(
        pageNumber: _controller.pageNumber ?? 1,
      ),
    );
  }

  Future<void> _fitPage() async {
    if (!_controller.isReady) return;
    await _controller.goTo(
      _controller.calcMatrixForFit(pageNumber: _controller.pageNumber ?? 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 760;
    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 8 : 24),
      clipBehavior: Clip.antiAlias,
      backgroundColor: TheWeColor.white,
      surfaceTintColor: TheWeColor.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: compact ? double.infinity : (size.width - 48).clamp(0.0, 1280.0),
        height: compact ? size.height * .94 : size.height * .92,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 20,
                10,
                compact ? 4 : 10,
                8,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: TheWeColor.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.attachment.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TheWeTextStyle.subtitle,
                    ),
                  ),
                  if (!compact) ...[
                    TextButton.icon(
                      key: const ValueKey('attachment-preview-fit-width'),
                      onPressed: _fitWidth,
                      icon: const Icon(Icons.fit_screen_outlined, size: 18),
                      label: const Text('너비 맞춤'),
                    ),
                    TextButton.icon(
                      key: const ValueKey('attachment-preview-fit-page'),
                      onPressed: _fitPage,
                      icon: const Icon(Icons.fullscreen_outlined, size: 18),
                      label: const Text('한 페이지'),
                    ),
                  ],
                  IconButton(
                    tooltip: '90도 회전',
                    onPressed: () =>
                        setState(() => _rotation = (_rotation + 90) % 360),
                    icon: const Icon(Icons.rotate_right),
                  ),
                  IconButton(
                    tooltip: '축소',
                    onPressed: _controller.zoomDown,
                    icon: const Icon(Icons.zoom_out),
                  ),
                  IconButton(
                    tooltip: '확대',
                    onPressed: _controller.zoomUp,
                    icon: const Icon(Icons.zoom_in),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: TheWeColor.black300.withValues(alpha: .5),
            ),
            Expanded(
              child: ColoredBox(
                color: TheWeColor.background,
                child: RotatedBox(
                  quarterTurns: _rotation ~/ 90,
                  child: PdfViewer.data(
                    widget.attachment.bytes,
                    sourceName:
                        '${widget.attachment.name}-${widget.attachment.base64Data.hashCode}',
                    controller: _controller,
                    params: PdfViewerParams(
                      margin: compact ? 8 : 20,
                      backgroundColor: TheWeColor.background,
                      pageAnchor: PdfPageAnchor.topCenter,
                      underflowAnchor: PdfPageAnchor.topCenter,
                      panAxis: PanAxis.free,
                      scrollByMouseWheel: .65,
                      interactionDelegateProvider:
                          const PdfViewerScrollInteractionDelegateProviderPhysics(
                            panFriction: 16,
                          ),
                      onViewerReady: (document, controller) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted || !controller.isReady) return;
                          controller.goTo(
                            controller.calcMatrixFitWidthForPage(pageNumber: 1),
                            duration: Duration.zero,
                          );
                        });
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _downloadAttachment(
  BuildContext context,
  ApprovalAttachment attachment,
) async {
  final dotIndex = attachment.name.lastIndexOf('.');
  final hasExtension = dotIndex > 0 && dotIndex < attachment.name.length - 1;
  final name = hasExtension
      ? attachment.name.substring(0, dotIndex)
      : attachment.name;
  final extension = hasExtension
      ? attachment.name.substring(dotIndex + 1)
      : 'pdf';

  try {
    await FileSaver.instance.saveFile(
      name: name,
      bytes: attachment.bytes,
      fileExtension: extension,
      mimeType: attachment.mimeType == 'application/pdf'
          ? MimeType.pdf
          : MimeType.custom,
      customMimeType: attachment.mimeType,
    );
    if (!context.mounted) {
      return;
    }
    showTheWeSnackBar(context, message: '${attachment.name} 파일을 저장했습니다.');
  } catch (cause, stackTrace) {
    logSwallowedError(cause, stackTrace);
    if (!context.mounted) {
      return;
    }
    showTheWeSnackBar(
      context,
      message: '파일을 저장하지 못했습니다. 다시 시도해 주세요.',
      type: TheWeSnackBarType.error,
    );
  }
}
