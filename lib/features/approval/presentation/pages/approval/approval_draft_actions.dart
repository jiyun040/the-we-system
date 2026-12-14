part of 'approval_draft_page.dart';

extension _DraftActions on _ApprovalDraftPageState {
  ApprovalDocument _initialDocument(
    ApprovalDashboardState state,
    ApprovalDocument? sourceDocument,
  ) {
    if (sourceDocument != null && sourceDocument.status == '작성중') {
      selectedFormId ??= _findTemplateIdByName(state, sourceDocument.form);
      return sourceDocument;
    }

    if (sourceDocument != null) {
      final templateId = _findTemplateIdByName(state, sourceDocument.form);
      selectedFormId ??= templateId;
      final template = state.formTemplates
          .where((item) => item.id == templateId)
          .firstOrNull;
      final base = ref
          .read(approvalDashboardControllerProvider.notifier)
          .buildDraftDocument(templateId);
      return base.copyWith(
        title: sourceDocument.title,
        content: sourceDocument.content,
        form: template?.name ?? sourceDocument.form,
        documentLayout: sourceDocument.documentLayout,
        formFields: sourceDocument.formFields,
        lineItems: sourceDocument.lineItems,
        linkedDocuments: sourceDocument.linkedDocuments,
        attachments: sourceDocument.attachments,
      );
    }

    final availableTemplates = state.activeFormTemplates;
    final preferredId = selectedFormId ?? widget.selectedFormId;
    final formId = availableTemplates.any((form) => form.id == preferredId)
        ? preferredId!
        : availableTemplates.first.id;
    selectedFormId ??= formId;
    return ref
        .read(approvalDashboardControllerProvider.notifier)
        .buildDraftDocument(formId);
  }

  String _findTemplateIdByName(ApprovalDashboardState state, String formName) {
    return state.activeFormTemplates
            .where((item) => item.name == formName)
            .firstOrNull
            ?.id ??
        state.activeFormTemplates.first.id;
  }

  String? _approvalLineIdForDocument(
    ApprovalFormTemplate? template,
    ApprovalDocument document,
    List<EmployeeAccount> accounts,
  ) {
    if (template == null || template.approvalLines.isEmpty) return null;
    final documentNames = document.steps
        .skip(1)
        .map((step) => step.name)
        .toList();
    for (final line in template.approvalLines) {
      final lineNames = line.userIds
          .map(
            (id) =>
                accounts.where((account) => account.id == id).firstOrNull?.name,
          )
          .whereType<String>()
          .toList();
      if (lineNames.length == documentNames.length &&
          List.generate(
            lineNames.length,
            (index) => lineNames[index] == documentNames[index],
          ).every((matches) => matches)) {
        return line.id;
      }
    }
    return template.approvalLines.first.id;
  }

  Future<void> _requestApproval(ApprovalDocument document) async {
    if (document.documentLayout == ApprovalDocumentLayout.hospitality &&
        DateTime.tryParse(formFields['draftedAt']?.trim() ?? '') == null) {
      showTheWeSnackBar(
        context,
        message: '기안일을 YYYY-MM-DD 형식으로 입력해 주세요.',
        type: TheWeSnackBarType.error,
      );
      return;
    }
    final urgent = await showRequestApprovalDialog(context, document: document);
    if (urgent == null) {
      return;
    }
    if (!mounted) return;

    final formId = selectedFormId;
    if (formId == null) {
      showTheWeSnackBar(
        context,
        message: '결재 양식을 먼저 선택해 주세요.',
        type: TheWeSnackBarType.error,
      );
      return;
    }

    if (_requesting) return;
    _update(() => _requesting = true);
    final pendingAutosave = _autosaveInFlight;
    if (pendingAutosave != null) await pendingAutosave;
    if (!mounted) return;

    final id = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .requestApproval(
          documentId: editingDocumentId,
          approvalLineId: selectedApprovalLineId,
          draft: ApprovalRequestDraft(
            formId: formId,
            title: titleController.text.trim(),
            content: contentController.text.trim(),
            urgent: urgent,
            linkedDocuments: linkedDocuments,
            attachments: attachments,
            departmentVisible: departmentVisible,
            documentLayout: document.documentLayout,
            formFields: formFields,
            lineItems: lineItems,
          ),
        );
    if (!mounted) return;
    if (id == null) {
      _update(() => _requesting = false);
      return;
    }
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _dirty = false;
    context.goNamed(AppRouteName.detail, pathParameters: {'id': id});
  }

  String _draftToday() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _saveDraft() async {
    final formId = selectedFormId;
    if (formId == null) {
      showTheWeSnackBar(
        context,
        message: '결재 양식을 먼저 선택해 주세요.',
        type: TheWeSnackBarType.error,
      );
      return;
    }

    final id = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .saveDraft(
          formId: formId,
          documentId: editingDocumentId,
          title: titleController.text.trim(),
          content: contentController.text.trim(),
          linkedDocuments: linkedDocuments,
          attachments: attachments,
          departmentVisible: departmentVisible,
          formFields: formFields,
          lineItems: lineItems,
          approvalLineId: selectedApprovalLineId,
        );
    if (id == null || !mounted) {
      return;
    }

    _update(() {
      editingDocumentId = id;
    });
    showTheWeSnackBar(context, message: '임시 저장되었습니다.');
  }

  void _showPreview(BuildContext context, ApprovalDocument document) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: TheWeColor.white,
        surfaceTintColor: TheWeColor.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 1080,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 18, 12),
                child: Row(
                  children: [
                    Text('기안 미리보기', style: TheWeTextStyle.title),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: TheWeColor.black300),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ApprovalDocumentSheet(document: document),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
