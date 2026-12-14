import 'dart:typed_data';
import 'dart:async';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/the_we_dropdown.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_provider_helpers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_dialogs.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_document_detail_gate.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_document_sheet.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_input_formatters.dart';

import 'approval_draft_linked_documents.dart';
import 'approval_draft_sheet.dart';
import 'approval_draft_toolbar.dart';

part 'approval_draft_attachments.dart';
part 'approval_draft_actions.dart';

class ApprovalDraftPage extends ConsumerStatefulWidget {
  const ApprovalDraftPage({
    super.key,
    this.reuseDocumentId,
    this.selectedFormId,
  });

  final String? reuseDocumentId;
  final String? selectedFormId;

  @override
  ConsumerState<ApprovalDraftPage> createState() => _ApprovalDraftPageState();
}

class _ApprovalDraftPageState extends ConsumerState<ApprovalDraftPage> {
  final titleController = TextEditingController();
  final contentController = TextEditingController();
  String? selectedFormId;
  String? editingDocumentId;
  String? selectedApprovalLineId;
  List<String> linkedDocuments = [];
  List<ApprovalAttachment> attachments = [];
  Map<String, String> formFields = {};
  List<Map<String, String>> lineItems = [];
  final Set<int> manuallyEditedLineTotals = {};
  bool departmentVisible = false;
  bool initialized = false;
  Timer? _autosaveTimer;
  bool _dirty = false;
  bool _requesting = false;
  Future<void>? _autosaveInFlight;

  /// 분리한 확장에서 화면 상태를 바꿀 때 사용함
  void _update(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    titleController.addListener(_markDirty);
    contentController.addListener(_markDirty);
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    titleController.removeListener(_markDirty);
    contentController.removeListener(_markDirty);
    titleController.dispose();
    contentController.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!initialized) return;
    _dirty = true;
    _autosaveTimer ??= Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_dirty || !mounted || selectedFormId == null) return;
      if (_requesting || _autosaveInFlight != null) return;
      _dirty = false;
      final autosave = _autosave();
      _autosaveInFlight = autosave;
      autosave.whenComplete(() {
        if (identical(_autosaveInFlight, autosave)) _autosaveInFlight = null;
      });
    });
  }

  Future<void> _autosave() async {
    final id = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .saveDraft(
          formId: selectedFormId!,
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
    if (id != null && mounted) {
      setState(() => editingDocumentId = id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalDashboardControllerProvider);

    return Scaffold(
      backgroundColor: TheWeColor.white,
      appBar: MediaQuery.sizeOf(context).width < 520
          ? const MobileNavigationAppBar()
          : null,
      drawer: MediaQuery.sizeOf(context).width < 520
          ? const MobileNavigationDrawer()
          : null,
      body: SafeArea(
        child: state.when(
          data: (appState) {
            final availableTemplates = appState.activeFormTemplates;
            if (availableTemplates.isEmpty) {
              return Center(
                child: Text(
                  '서버에 사용 가능한 결재 양식이 없습니다.',
                  style: TheWeTextStyle.subtitle,
                ),
              );
            }
            final sourceDocument = widget.reuseDocumentId == null
                ? null
                : ref.watch(approvalDocumentProvider(widget.reuseDocumentId!));
            if (!initialized && sourceDocument?.detailOmitted == true) {
              return ApprovalDocumentDetailGate(
                document: sourceDocument,
                builder: (_) => const SizedBox.shrink(),
              );
            }
            final initialDocument = _initialDocument(appState, sourceDocument);
            final currentFormId =
                availableTemplates.any((form) => form.id == selectedFormId)
                ? selectedFormId!
                : availableTemplates.any(
                    (form) => form.id == widget.selectedFormId,
                  )
                ? widget.selectedFormId!
                : availableTemplates.first.id;
            final currentTemplate = availableTemplates
                .where((template) => template.id == currentFormId)
                .firstOrNull;

            if (!initialized) {
              selectedFormId = currentFormId;
              titleController.text = initialDocument.title;
              contentController.text = initialDocument.content;
              linkedDocuments = [...initialDocument.linkedDocuments];
              attachments = [...initialDocument.attachments];
              formFields = {...initialDocument.formFields};
              if (currentTemplate?.documentLayout ==
                      ApprovalDocumentLayout.hospitality &&
                  (formFields['draftedAt']?.isEmpty ?? true)) {
                formFields['draftedAt'] = initialDocument.draftedAt;
              }
              lineItems = initialDocument.lineItems
                  .map((item) => {...item})
                  .toList();
              departmentVisible = false;
              editingDocumentId = sourceDocument?.status == '작성중'
                  ? sourceDocument?.id
                  : null;
              selectedApprovalLineId = _approvalLineIdForDocument(
                currentTemplate,
                initialDocument,
                appState.accounts,
              );
              initialized = true;
            }

            final selectedApprovalLine = currentTemplate?.approvalLines
                .where((line) => line.id == selectedApprovalLineId)
                .firstOrNull;

            final draftDocument = initialDocument.copyWith(
              title: titleController.text,
              content: contentController.text,
              form: currentTemplate?.name ?? initialDocument.form,
              linkedDocuments: linkedDocuments,
              attachments: attachments,
              draftedAt:
                  currentTemplate?.documentLayout ==
                      ApprovalDocumentLayout.hospitality
                  ? (formFields['draftedAt'] ?? initialDocument.draftedAt)
                  : initialDocument.draftedAt,
              documentLayout:
                  currentTemplate?.documentLayout ??
                  initialDocument.documentLayout,
              formFields: formFields,
              lineItems: lineItems,
              steps: appState.currentUser == null
                  ? initialDocument.steps
                  : buildApprovalStepsFor(
                      appState.currentUser!,
                      appState.accounts,
                      approverIds: selectedApprovalLine?.userIds,
                    ),
            );

            return Column(
              children: [
                ApprovalDraftToolbar(
                  document: draftDocument,
                  canRequest: selectedFormId != null,
                  requesting: _requesting,
                  onPreview: () => _showPreview(context, draftDocument),
                  onRequest: () => _requestApproval(draftDocument),
                  onSave: _saveDraft,
                ),
                Divider(
                  height: 1,
                  color: TheWeColor.black300.withValues(alpha: 0.35),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 760;
                      void selectForm(String formId) {
                        setState(() {
                          selectedFormId = formId;
                          final template = availableTemplates
                              .where((item) => item.id == formId)
                              .first;
                          titleController.text = template.defaultTitle;
                          contentController.text = template.defaultContent;
                          linkedDocuments = [];
                          attachments = [];
                          formFields =
                              template.documentLayout ==
                                  ApprovalDocumentLayout.hospitality
                              ? {'draftedAt': _draftToday()}
                              : {};
                          lineItems =
                              template.documentLayout ==
                                      ApprovalDocumentLayout.basic ||
                                  template.documentLayout ==
                                      ApprovalDocumentLayout.payroll
                              ? []
                              : List.generate(
                                  template.lineItemRows,
                                  (_) => <String, String>{},
                                );
                          manuallyEditedLineTotals.clear();
                          departmentVisible = false;
                          editingDocumentId = null;
                          selectedApprovalLineId =
                              template.approvalLines.firstOrNull?.id;
                        });
                      }

                      final catalog = isNarrow
                          ? ApprovalCompactFormSelector(
                              templates: availableTemplates,
                              selectedFormId: currentFormId,
                              onFormSelected: selectForm,
                            )
                          : ResizableFormCatalogPanel(
                              templates: availableTemplates,
                              selectedFormId: currentFormId,
                              onFormSelected: selectForm,
                              initialWidth: 320,
                              maxWidth: math.min(
                                480,
                                constraints.maxWidth - 440,
                              ),
                            );
                      final sheet = SingleChildScrollView(
                        padding: EdgeInsets.all(isNarrow ? 16 : 28),
                        child: Center(
                          child: ApprovalEditableDraftSheet(
                            document: draftDocument,
                            titleController: titleController,
                            contentController: contentController,
                            onAddAttachment: _addAttachmentFile,
                            onDropAttachments: _addAttachmentFiles,
                            onAddLinkedDocument: () =>
                                _addLinkedDocument(appState),
                            onRemoveLinkedDocument: (item) {
                              setState(() {
                                linkedDocuments = [
                                  for (final current in linkedDocuments)
                                    if (current != item) current,
                                ];
                              });
                            },
                            onRemoveAttachment: (attachment) {
                              setState(() {
                                attachments = [
                                  for (final current in attachments)
                                    if (current != attachment) current,
                                ];
                              });
                            },
                            departmentVisible: departmentVisible,
                            onDepartmentVisibilityChanged: (value) {
                              setState(() => departmentVisible = value);
                            },
                            onFormFieldChanged: (key, value) {
                              setState(() => formFields[key] = value);
                            },
                            onLineItemChanged: (index, key, value) {
                              setState(() {
                                final updatedItem = <String, String>{
                                  ...lineItems[index],
                                  key: value,
                                };
                                if (key == 'total') {
                                  final calculated =
                                      calculateApprovalLineItemTotal(
                                        quantity: updatedItem['quantity'] ?? '',
                                        amount: updatedItem['amount'] ?? '',
                                      );
                                  final entered = value.replaceAll(
                                    RegExp(r'[^0-9]'),
                                    '',
                                  );
                                  if (entered == calculated) {
                                    manuallyEditedLineTotals.remove(index);
                                  } else {
                                    manuallyEditedLineTotals.add(index);
                                  }
                                } else if ((key == 'quantity' ||
                                        key == 'amount') &&
                                    !manuallyEditedLineTotals.contains(index)) {
                                  updatedItem['total'] =
                                      calculateApprovalLineItemTotal(
                                        quantity: updatedItem['quantity'] ?? '',
                                        amount: updatedItem['amount'] ?? '',
                                      );
                                }
                                lineItems[index] = updatedItem;
                              });
                            },
                          ),
                        ),
                      );
                      final lineSelector =
                          currentTemplate == null ||
                              currentTemplate.approvalLines.isEmpty
                          ? const SizedBox.shrink()
                          : _DraftApprovalLineSelector(
                              lines: currentTemplate.approvalLines,
                              selectedLine:
                                  selectedApprovalLine ??
                                  currentTemplate.approvalLines.first,
                              onChanged: (line) => setState(
                                () => selectedApprovalLineId = line.id,
                              ),
                            );

                      if (isNarrow) {
                        return Column(
                          children: [
                            catalog,
                            Divider(
                              height: 1,
                              color: TheWeColor.black300.withValues(
                                alpha: 0.35,
                              ),
                            ),
                            lineSelector,
                            Expanded(child: sheet),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          catalog,
                          Expanded(
                            child: Column(
                              children: [
                                lineSelector,
                                Expanded(child: sheet),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
          error: (error, stackTrace) => Center(
            child: Text('기안 문서를 불러오지 못했습니다.', style: TheWeTextStyle.subtitle),
          ),
          loading: () => Center(
            child: CircularProgressIndicator(color: TheWeColor.blue300),
          ),
        ),
      ),
    );
  }
}

class _DraftApprovalLineSelector extends StatelessWidget {
  const _DraftApprovalLineSelector({
    required this.lines,
    required this.selectedLine,
    required this.onChanged,
  });

  final List<ApprovalLinePreset> lines;
  final ApprovalLinePreset selectedLine;
  final ValueChanged<ApprovalLinePreset> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('draft-approval-line-selector'),
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
    color: TheWeColor.blueSurface,
    child: Row(
      children: [
        const Icon(Icons.account_tree_outlined, color: TheWeColor.blue300),
        const SizedBox(width: 10),
        Text('결재라인 선택', style: TheWeTextStyle.subtitle),
        const SizedBox(width: 16),
        Expanded(
          child: TheWeDropdown<ApprovalLinePreset>(
            key: const ValueKey('draft-approval-line-dropdown'),
            value: selectedLine,
            items: lines,
            labelBuilder: (line) => line.name,
            onChanged: (line) {
              if (line != null) onChanged(line);
            },
          ),
        ),
      ],
    ),
  );
}
