part of 'approval_box_page.dart';

class _DocumentTable extends ConsumerWidget {
  const _DocumentTable({required this.kind, required this.documents});

  final String kind;
  final List<ApprovalDocument> documents;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref
        .watch(approvalDashboardControllerProvider)
        .asData
        ?.value;
    final currentUser = appState?.currentUser;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 640) {
          return ApprovalDocumentMobileList(
            kind: kind,
            documents: documents,
            canCancelForCurrentUser: (document) =>
                currentUser != null &&
                _canCancelDocument(document) &&
                (appState?.isAdminMode == true ||
                    document.drafter == currentUser.name),
            onCancel: (id) => ref
                .read(approvalDashboardControllerProvider.notifier)
                .cancelSubmission(id),
            onDelete: (document) =>
                _confirmDraftDeletion(context, ref, document),
          );
        }

        return Align(
          alignment: Alignment.topLeft,
          child: TheWeDataTable(
            headers: const [
              '기안일',
              '완료일',
              '결재양식',
              '긴급',
              '제목',
              '첨부',
              '기안부서',
              '문서번호',
              '결재상태',
              '관리',
            ],
            columnFlexes: const [2, 2, 3, 1, 5, 1, 2, 2, 2, 3],
            minWidth: 1380,
            onRowTaps: documents
                .map<VoidCallback?>(
                  (document) =>
                      () => context.pushNamed(
                        AppRouteName.detail,
                        pathParameters: {'id': document.id},
                      ),
                )
                .toList(),
            rows: documents.map((document) {
              final canCancel =
                  currentUser != null &&
                  _canCancelDocument(document) &&
                  (appState?.isAdminMode == true ||
                      document.drafter == currentUser.name);
              return <Widget>[
                ApprovalDocumentTableText(document.draftedAt),
                ApprovalDocumentTableText(_completedAt(document)),
                ApprovalDocumentTableText(document.form),
                document.urgent
                    ? const ApprovalUrgentChip()
                    : const ApprovalDocumentTableText('-'),
                ApprovalDocumentTableText(
                  document.title.trim().isEmpty ? '-' : document.title,
                ),
                ApprovalDocumentTableText(
                  document.linkedDocuments.isEmpty
                      ? '-'
                      : '${document.linkedDocuments.length}',
                ),
                ApprovalDocumentTableText(document.department),
                ApprovalDocumentTableText(document.documentNo),
                ApprovalDocumentStatusChip(document.displayStatus),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (kind == 'temporary')
                      OutlinedButton(
                        key: ValueKey('delete-draft-${document.id}'),
                        onPressed: () =>
                            _confirmDraftDeletion(context, ref, document),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: TheWeColor.danger,
                          side: const BorderSide(color: TheWeColor.danger),
                        ),
                        child: const Text('삭제'),
                      ),
                    if (kind == 'drafts' && canCancel)
                      OutlinedButton(
                        onPressed: () => ref
                            .read(approvalDashboardControllerProvider.notifier)
                            .cancelSubmission(document.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: TheWeColor.pink,
                          side: BorderSide(color: TheWeColor.pink),
                        ),
                        child: const Text('상신취소'),
                      ),
                    OutlinedButton(
                      onPressed: () => context.pushNamed(
                        AppRouteName.draft,
                        queryParameters: {'reuse': document.id},
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TheWeColor.blue300,
                        side: BorderSide(color: TheWeColor.blue300),
                      ),
                      child: Text(document.status == '작성중' ? '이어쓰기' : '재사용'),
                    ),
                  ],
                ),
              ];
            }).toList(),
          ),
        );
      },
    );
  }

  String _completedAt(ApprovalDocument document) {
    if (document.status != '완료') {
      return '-';
    }

    return document.steps
            .where((step) => step.status == '완료')
            .lastOrNull
            ?.approvedAt
            ?.split(' ')
            .first ??
        document.effectiveDate;
  }

  bool _canCancelDocument(ApprovalDocument document) {
    if (!document.canCancel) {
      return false;
    }

    return !document.steps.skip(1).any((step) => step.status == '완료');
  }
}

Future<void> _confirmDraftDeletion(
  BuildContext context,
  WidgetRef ref,
  ApprovalDocument document,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => TheWeConfirmDialog(
      title: '임시 저장 문서를 삭제할까요?',
      message: '「${document.title}」 문서는 삭제 후 복구할 수 없습니다.',
      primaryLabel: '삭제',
      primaryColor: TheWeColor.danger,
      onPrimaryPressed: () => Navigator.of(dialogContext).pop(true),
      onSecondaryPressed: () => Navigator.of(dialogContext).pop(false),
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final deleted = await ref
      .read(approvalDashboardControllerProvider.notifier)
      .deleteDraftDocument(document.id);
  if (deleted && context.mounted) {
    showTheWeSnackBar(context, message: '임시 저장 문서를 삭제했습니다.');
  }
}
