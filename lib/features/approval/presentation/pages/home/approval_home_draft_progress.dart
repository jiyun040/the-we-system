part of 'approval_home_processing.dart';

class ApprovalDraftProgressSection extends StatefulWidget {
  const ApprovalDraftProgressSection({
    super.key,
    required this.documents,
    required this.totalCount,
    required this.onAcknowledgeRejected,
  });

  final List<ApprovalDocument> documents;
  final int totalCount;
  final ValueChanged<ApprovalDocument> onAcknowledgeRejected;

  @override
  State<ApprovalDraftProgressSection> createState() =>
      _ApprovalDraftProgressSectionState();
}

class _ApprovalDraftProgressSectionState
    extends State<ApprovalDraftProgressSection> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final pages = (widget.documents.length / 2).ceil();
    final visible = widget.documents.skip(page * 2).take(2).toList();
    if (widget.documents.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('기안 진행 문서', style: TheWeTextStyle.title),
                const SizedBox(width: 6),
                Tooltip(
                  message: '내가 기안했고 아직 완료되지 않은 문서입니다.',
                  child: Icon(
                    Icons.info_outline,
                    size: 16,
                    color: TheWeColor.black300,
                  ),
                ),
              ],
            ),
            IconButton(
              onPressed: page > 0 ? () => setState(() => page--) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Text('${page + 1} / $pages'),
            IconButton(
              onPressed: page + 1 < pages ? () => setState(() => page++) : null,
              icon: const Icon(Icons.chevron_right),
            ),
            OutlinedButton(
              onPressed: () => context.goNamed(
                AppRouteName.box,
                pathParameters: {'kind': 'sent'},
              ),
              child: Text(
                '더보기 (${widget.totalCount})',
                style: TheWeTextStyle.subtitle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 520) {
              return Column(
                children: visible
                    .map(
                      (document) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ApprovalMobileDocumentCard(
                          document: document,
                          onTap: () => context.pushNamed(
                            AppRouteName.detail,
                            pathParameters: {'id': document.id},
                          ),
                          actions:
                              document.status == '반려' || document.status == '완료'
                              ? [
                                  FilledButton.icon(
                                    key: ValueKey(
                                      'acknowledge-rejected-document-${document.id}',
                                    ),
                                    onPressed: () =>
                                        widget.onAcknowledgeRejected(document),
                                    icon: const Icon(Icons.check, size: 17),
                                    label: const Text('확인'),
                                  ),
                                ]
                              : const [],
                        ),
                      ),
                    )
                    .toList(),
              );
            }

            final tableWidth = constraints.maxWidth < 820
                ? 820.0
                : constraints.maxWidth;

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: TheWeColor.white,
                    border: Border.all(
                      color: TheWeColor.black300.withValues(alpha: 0.35),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      const _DraftProgressHeader(),
                      ...visible.map(
                        (document) => _DraftProgressRow(
                          document: document,
                          onAcknowledgeRejected: widget.onAcknowledgeRejected,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DraftProgressHeader extends StatelessWidget {
  const _DraftProgressHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: TheWeColor.black300.withValues(alpha: 0.08),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Row(
        children: const [
          _DraftProgressCell('기안일', flex: 2, header: true),
          _DraftProgressCell('결재양식', flex: 3, header: true),
          _DraftProgressCell('긴급', flex: 1, header: true),
          _DraftProgressCell('제목', flex: 6, header: true),
          _DraftProgressCell('첨부', flex: 1, header: true),
          _DraftProgressCell('결재상태 / 확인', flex: 3, header: true),
        ],
      ),
    );
  }
}

class _DraftProgressRow extends StatelessWidget {
  const _DraftProgressRow({
    required this.document,
    required this.onAcknowledgeRejected,
  });

  final ApprovalDocument document;
  final ValueChanged<ApprovalDocument> onAcknowledgeRejected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.pushNamed(
        AppRouteName.detail,
        pathParameters: {'id': document.id},
      ),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: TheWeColor.black300.withValues(alpha: 0.2)),
          ),
        ),
        child: Row(
          children: [
            _DraftProgressCell(document.draftedAt, flex: 2),
            _DraftProgressCell(document.form, flex: 3),
            _DraftProgressCell(document.urgent ? '긴급' : '-', flex: 1),
            Expanded(
              flex: 6,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      document.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TheWeTextStyle.body,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.open_in_new, size: 15, color: TheWeColor.black300),
                ],
              ),
            ),
            Expanded(
              flex: 1,
              child: Icon(
                Icons.attach_file,
                size: 16,
                color: document.linkedDocuments.isEmpty
                    ? TheWeColor.black300.withValues(alpha: 0.55)
                    : TheWeColor.black500,
              ),
            ),
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (document.status == '반려'
                                  ? TheWeColor.pink
                                  : TheWeColor.green)
                              .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      document.displayStatus,
                      style: TheWeTextStyle.caption.copyWith(
                        color: document.status == '반려'
                            ? TheWeColor.pink
                            : TheWeColor.green,
                      ),
                    ),
                  ),
                  if (document.status == '반려' || document.status == '완료') ...[
                    const SizedBox(width: 6),
                    TextButton(
                      key: ValueKey(
                        'acknowledge-rejected-document-${document.id}',
                      ),
                      onPressed: () => onAcknowledgeRejected(document),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('확인'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftProgressCell extends StatelessWidget {
  const _DraftProgressCell(
    this.text, {
    required this.flex,
    this.header = false,
  });

  final String text;
  final int flex;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: (header ? TheWeTextStyle.caption : TheWeTextStyle.body).copyWith(
          color: header ? TheWeColor.black500 : TheWeColor.black900,
          fontWeight: header ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
