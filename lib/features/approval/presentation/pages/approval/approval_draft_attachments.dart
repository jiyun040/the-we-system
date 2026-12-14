part of 'approval_draft_page.dart';

extension _DraftAttachments on _ApprovalDraftPageState {
  Future<void> _addAttachmentFile() async {
    final file = await openFile();
    if (file == null) {
      return;
    }

    await _addAttachmentFiles([file]);
  }

  Future<void> _addAttachmentFiles(List<XFile> files) async {
    final accepted = <ApprovalAttachment>[];
    var oversizedCount = 0;
    var emptyCount = 0;
    var unreadableCount = 0;

    for (final file in files) {
      Uint8List bytes;
      try {
        bytes = await _readAttachmentBytes(file);
      } catch (cause, stackTrace) {
        logSwallowedError(cause, stackTrace);
        unreadableCount++;
        continue;
      }
      if (bytes.isEmpty) {
        emptyCount++;
        continue;
      }
      if (bytes.lengthInBytes > 10 * 1024 * 1024) {
        oversizedCount++;
        continue;
      }

      accepted.add(
        ApprovalAttachment.fromBytes(
          name: file.name,
          mimeType: file.mimeType ?? 'application/octet-stream',
          bytes: bytes,
        ),
      );
    }

    if (!mounted) return;

    if (accepted.isNotEmpty) {
      final acceptedNames = accepted.map((item) => item.name).toSet();
      _update(() {
        attachments = [
          for (final current in attachments)
            if (!acceptedNames.contains(current.name)) current,
          ...accepted,
        ];
      });
    }

    if (oversizedCount > 0 || emptyCount > 0 || unreadableCount > 0) {
      final reasons = [
        if (oversizedCount > 0) '10MB 초과 파일 $oversizedCount개',
        if (emptyCount > 0) '빈 파일 $emptyCount개',
        if (unreadableCount > 0) '읽을 수 없는 파일 $unreadableCount개',
      ].join(', ');
      showTheWeSnackBar(
        context,
        message: '$reasons는 첨부하지 않았습니다.',
        type: TheWeSnackBarType.error,
      );
    }
  }

  Future<Uint8List> _readAttachmentBytes(XFile file) async {
    final bookmark = file is DropItem ? file.extraAppleBookmark : null;
    var securityAccessStarted = false;
    try {
      if (bookmark != null && bookmark.isNotEmpty) {
        securityAccessStarted = await DesktopDrop.instance
            .startAccessingSecurityScopedResource(bookmark: bookmark);
      }
      return await file.readAsBytes();
    } finally {
      if (securityAccessStarted && bookmark != null) {
        await DesktopDrop.instance.stopAccessingSecurityScopedResource(
          bookmark: bookmark,
        );
      }
    }
  }

  Future<void> _addLinkedDocument(ApprovalDashboardState appState) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => ApprovalLinkedDocumentDialog(
        documents: appState.documents
            .where((document) => document.id != editingDocumentId)
            .toList(),
      ),
    );
    if (selected == null || selected.isEmpty) {
      return;
    }

    _update(() {
      if (!linkedDocuments.contains(selected)) {
        linkedDocuments = [...linkedDocuments, selected];
      }
    });
  }
}
