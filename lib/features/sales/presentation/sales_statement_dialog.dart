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
    setState(() => statement = statement.copyWith(noteOptions: selected));
  }

  Future<void> _editRecipient() async {
    final recipient = await showDialog<String>(
      context: context,
      builder: (_) =>
          _StatementRecipientDialog(initial: statement.recipientName),
    );
    if (recipient == null) return;
    setState(() => statement = statement.copyWith(recipient: recipient));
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
                  () => statement = statement.copyWith(billingType: value),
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
              onPressed: _editRecipient,
              icon: const Icon(Icons.business_outlined),
              label: const Text('수신 수정'),
            ),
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

class _StatementRecipientDialog extends StatefulWidget {
  const _StatementRecipientDialog({required this.initial});

  final String initial;

  @override
  State<_StatementRecipientDialog> createState() =>
      _StatementRecipientDialogState();
}

class _StatementRecipientDialogState extends State<_StatementRecipientDialog> {
  late final controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, controller.text.trim());

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    width: 520,
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TheWeModalHeader(title: '수신 수정', onClose: () => Navigator.pop(context)),
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: controller,
          autofocus: true,
          maxLines: 1,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          decoration: const InputDecoration(hintText: '수신처 이름'),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: _submit, child: const Text('확인')),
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
