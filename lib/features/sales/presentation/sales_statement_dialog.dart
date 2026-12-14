part of 'sales_ledger_page.dart';

class _StatementDialog extends StatefulWidget {
  const _StatementDialog({required this.statement, required this.month});

  final SalesStatement statement;
  final DateTime month;

  @override
  State<_StatementDialog> createState() => _StatementDialogState();
}

class _StatementDialogState extends State<_StatementDialog> {
  late SalesStatement statement;

  @override
  void initState() {
    super.initState();
    statement = widget.statement;
  }

  Future<void> _editNotes() async {
    final selected = await showDialog<Set<String>>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _StatementNoteOptionsDialog(initial: statement.noteOptions),
    );
    if (selected == null) return;
    setState(
      () => statement = SalesStatement(
        projectName: statement.projectName,
        items: statement.items,
        noteOptions: selected,
        billingType: statement.billingType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    maxWidth: 1000,
    maxHeightFactor: .94,
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: TheWeModalHeader(title: '내역서')),
            OutlinedButton.icon(
              onPressed: _editNotes,
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('비고 수정'),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 132,
              child: TheWeDropdown<String>(
                value: statement.billingType,
                items: const ['월대', '일대'],
                labelBuilder: (value) => value,
                labelText: '청구 방식',
                onChanged: (value) => setState(
                  () => statement = SalesStatement(
                    projectName: statement.projectName,
                    items: statement.items,
                    noteOptions: statement.noteOptions,
                    billingType: value ?? statement.billingType,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: '닫기',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, size: 20),
              splashRadius: 18,
              color: TheWeColor.black500,
            ),
          ],
        ),
        Expanded(
          child: SalesStatementPreview(
            statement: statement,
            issued: DateTime.now(),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _downloadStatementExcel(context, statement),
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('엑셀 다운로드'),
            ),
            FilledButton.icon(
              onPressed: () =>
                  _downloadStatementPdf(context, statement, widget.month),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF 다운로드'),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _downloadStatementExcel(
  BuildContext context,
  SalesStatement statement,
) async {
  await FileSaver.instance.saveFile(
    name: '내역서_${statement.projectName}',
    bytes: await statementTemplateXlsx(statement),
    fileExtension: 'xlsx',
    mimeType: MimeType.microsoftExcel,
  );
  if (context.mounted) showTheWeSnackBar(context, message: '엑셀 파일로 저장했습니다.');
}

Future<void> _downloadStatementPdf(
  BuildContext context,
  SalesStatement statement,
  DateTime month,
) async {
  try {
    await FileSaver.instance.saveFile(
      name: '내역서_${statement.projectName}',
      bytes: await statementTemplatePdf(statement),
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
    if (context.mounted) {
      showTheWeSnackBar(context, message: '내역서를 PDF로 저장했습니다.');
    }
  } catch (error) {
    if (context.mounted) {
      showTheWeSnackBar(
        context,
        message: 'PDF 생성에 실패했습니다.',
        type: TheWeSnackBarType.error,
      );
    }
  }
}
