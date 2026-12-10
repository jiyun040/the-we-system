part of 'sales_ledger_page.dart';

class LedgerEditDialog extends StatefulWidget {
  const LedgerEditDialog({super.key, required this.item, this.onDelete});

  final SalesLedgerEntry item;
  final Future<void> Function()? onDelete;

  @override
  State<LedgerEditDialog> createState() => LedgerEditDialogState();
}

class _LedgerCreateDialog extends StatefulWidget {
  const _LedgerCreateDialog({
    required this.contractors,
    required this.partners,
  });
  final List<String> contractors;
  final List<String> partners;
  @override
  State<_LedgerCreateDialog> createState() => _LedgerCreateDialogState();
}

class _LedgerCreateDialogState extends State<_LedgerCreateDialog> {
  final project = TextEditingController(),
      contractor = TextEditingController(),
      partner = TextEditingController(),
      elevator = TextEditingController();
  @override
  void dispose() {
    project.dispose();
    contractor.dispose();
    partner.dispose();
    elevator.dispose();
    super.dispose();
  }

  Widget companyField(
    String label,
    TextEditingController controller,
    List<String> options,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Autocomplete<String>(
        optionsBuilder: (value) {
          final query = value.text.trim().toLowerCase();
          if (query.isEmpty) return const Iterable<String>.empty();
          return options.where((item) => item.toLowerCase().contains(query));
        },
        onSelected: (value) => controller.text = value,
        optionsViewBuilder: (context, onSelected, foundOptions) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: TheWeColor.white,
            elevation: 12,
            shadowColor: TheWeColor.black900.withValues(alpha: .18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: TheWeColor.blue200.withValues(alpha: .7)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                shrinkWrap: true,
                itemCount: foundOptions.length,
                itemBuilder: (context, index) {
                  final option = foundOptions.elementAt(index);
                  return InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onSelected(option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Text(
                        option,
                        style: TheWeTextStyle.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: TheWeColor.black900,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        fieldViewBuilder: (context, textController, focusNode, onSubmitted) =>
            TextField(
              controller: textController,
              focusNode: focusNode,
              onChanged: (value) => controller.text = value,
              decoration: InputDecoration(
                filled: true,
                fillColor: TheWeColor.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: TheWeColor.blue200.withValues(alpha: .8),
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(
                    color: TheWeColor.blue300,
                    width: 1.4,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TheWeModalHeader(title: '매출관리대장 추가'),
        const SizedBox(height: 16),
        const Text('공사명'),
        TextField(controller: project),
        const SizedBox(height: 10),
        companyField('시공사', contractor, widget.contractors),
        const SizedBox(height: 10),
        companyField('협력사', partner, widget.partners),
        const SizedBox(height: 10),
        const Text('호기'),
        TextField(controller: elevator),
        const SizedBox(height: 10),
        TheWeModalActions(
          primaryLabel: '추가',
          secondaryLabel: '취소',
          onSecondaryPressed: () => Navigator.pop(context),
          onPrimaryPressed: () {
            if (project.text.trim().isEmpty) return;
            Navigator.pop(context, {
              'projectName': project.text.trim(),
              'contractor': contractor.text.trim(),
              'partner': partner.text.trim(),
              'machineNumber': elevator.text.trim(),
              'startDate': DateTime.now().toIso8601String().substring(0, 10),
              'status': '신규',
              'category': '본사',
              'installment': 1,
              'supplyAmount': 0,
              'invoiceIssuer': '협력사',
            });
          },
        ),
      ],
    ),
  );
}

class LedgerEditDialogState extends State<LedgerEditDialog> {
  late String category;
  late String status;
  late TextEditingController amount;
  late TextEditingController installment;
  late TextEditingController note;
  late TextEditingController adjustment;
  late TextEditingController adjustmentReason;
  late TextEditingController invoiceIssuer;
  late String issuerSelection;
  DateTime? usageStart;
  DateTime? usageEnd;
  DateTime? billing;
  DateTime? invoice;
  DateTime? deposit;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    category = item.category;
    status = item.status;
    final baseAmount = item.supplyAmount + item.adjustmentAmount;
    amount = TextEditingController(
      text: _money(baseAmount == 0 ? 3000000 : baseAmount),
    );
    installment = TextEditingController(text: item.installment.toString());
    note = TextEditingController(text: item.note);
    adjustment = TextEditingController(text: item.adjustmentAmount.toString());
    adjustmentReason = TextEditingController(text: item.adjustmentReason);
    invoiceIssuer = TextEditingController();
    invoiceIssuer.text = item.invoiceIssuerType.isNotEmpty
        ? item.invoiceIssuerType
        : item.invoiceIssuer;
    issuerSelection = item.invoiceIssuerType.isNotEmpty
        ? item.invoiceIssuerType
        : '직접입력';
    usageStart = item.startDate;
    usageEnd = item.endDate;
    billing = item.billingDate;
    invoice = item.invoiceDate;
    deposit = item.depositDate;
  }

  @override
  void dispose() {
    amount.dispose();
    installment.dispose();
    note.dispose();
    adjustment.dispose();
    adjustmentReason.dispose();
    invoiceIssuer.dispose();
    super.dispose();
  }

  Future<void> choose(String kind) async {
    final current = switch (kind) {
      'start' => usageStart,
      'end' => usageEnd,
      'billing' => billing,
      'invoice' => invoice,
      _ => deposit,
    };
    final selected = await showTheWeDatePicker(
      context,
      initialDate: current ?? DateTime.now(),
      clearOnReselect: true,
      hasSelection: current != null,
      firstDate: DateTime(DateTime.now().year - 5),
      lastDate: DateTime.now(),
      title:
          '${switch (kind) {
            'start' => '시작일',
            'end' => '종료일',
            'billing' => '청구',
            'invoice' => '계산서 발행',
            _ => '입금',
          }} 날짜 선택',
    );
    if (selected == null) return;
    if (selected.year == 1) {
      setState(() {
        if (kind == 'start') usageStart = null;
        if (kind == 'end') usageEnd = null;
        if (kind == 'billing') billing = null;
        if (kind == 'invoice') invoice = null;
        if (kind == 'deposit') deposit = null;
      });
      return;
    }
    setState(() {
      if (kind == 'billing') billing = selected;
      if (kind == 'invoice') invoice = selected;
      if (kind == 'deposit') deposit = selected;
      if (kind == 'start') usageStart = selected;
      if (kind == 'end') usageEnd = selected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final enteredSupply = int.tryParse(amount.text.replaceAll(',', '')) ?? 0;
    final adjustmentValue =
        int.tryParse(adjustment.text.replaceAll(',', '')) ?? 0;
    final supply = enteredSupply - adjustmentValue;
    final tax = (supply * .1).round();
    final modalContentWidth = compact
        ? MediaQuery.sizeOf(context).width - 72
        : 640.0 - 56;
    final fieldWidth = compact ? double.infinity : (modalContentWidth - 16) / 2;
    Widget field(String label, Widget child, {double? width}) => SizedBox(
      width: width ?? fieldWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
          ),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
    Widget dateField(String label, DateTime? value, String kind) => field(
      label,
      OutlinedButton.icon(
        onPressed: () => choose(kind),
        icon: const Icon(Icons.calendar_month_outlined, size: 18),
        label: Text(value == null ? 'YYYY.MM.DD' : _date(value)),
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(42),
          foregroundColor: TheWeColor.black900,
          side: const BorderSide(color: TheWeColor.blue100),
        ),
      ),
    );
    return TheWeModalSurface(
      width: 640,
      maxWidth: 640,
      maxHeightFactor: .94,
      padding: EdgeInsets.all(compact ? 18 : 28),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '${item.projectName} · ${item.elevator}',
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${item.contractor} / ${item.partner} · ${item.startDate?.year ?? "-"}년 ${item.startDate?.month ?? "-"}월 ·',
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${item.installment}회차',
                      style: TheWeTextStyle.caption.copyWith(
                        color: TheWeColor.black500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(status: status),
                  ],
                ),
              ],
            ),
            const Divider(height: 30),
            Text('계약 조건', style: TheWeTextStyle.section),
            const SizedBox(height: 10),
            Text(
              '단가     월정산 · 월 ${_money(item.supplyAmount)}원',
              style: TheWeTextStyle.caption,
            ),
            const SizedBox(height: 5),
            Text('정산일  말일', style: TheWeTextStyle.caption),
            const SizedBox(height: 5),
            Text(
              '계약기간  ${_date(item.contractStartDate ?? item.startDate)} ~ ${(item.contractEndDate ?? item.endDate) == null ? '사용중' : _date(item.contractEndDate ?? item.endDate)}',
              style: TheWeTextStyle.caption,
            ),
            const SizedBox(height: 25),
            Text('사용기간 · 금액', style: TheWeTextStyle.section),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                field(
                  '분류',
                  TheWeDropdown<String>(
                    value: category.isEmpty ? null : category,
                    items: const ['본사', '가맹'],
                    labelBuilder: (value) => value,
                    hintText: '선택',
                    width: double.infinity,
                    onChanged: (value) =>
                        setState(() => category = value ?? ''),
                  ),
                ),
                field(
                  '상태',
                  TheWeDropdown<String>(
                    value: status,
                    items: const ['신규', '진행', '종료'],
                    labelBuilder: (value) => value,
                    width: double.infinity,
                    onChanged: (value) =>
                        setState(() => status = value ?? '신규'),
                  ),
                ),
                dateField('시작일', usageStart, 'start'),
                dateField('종료일', usageEnd, 'end'),
                field(
                  '조정액 (네고)',
                  TextField(
                    controller: adjustment,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                field(
                  '조정사유',
                  TextField(
                    controller: adjustmentReason,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '예) 계약 특가, 장기사용',
                    ),
                  ),
                ),
                field(
                  '회차',
                  TextField(
                    controller: installment,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                  ),
                ),
                field(
                  '공급가',
                  TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [_currencyInputFormatter],
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(isDense: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: TheWeColor.blue100),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _editAmountRow('공급가', _money(supply)),
                  _editAmountRow('부가세 10%', _money(tax)),
                  _editAmountRow('합계', _money(supply + tax), bold: true),
                ],
              ),
            ),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity,
              child: field(
                '입금액 (자동계산)',
                InputDecorator(
                  decoration: const InputDecoration(isDense: true),
                  child: Text('합계 ${_money(supply + tax)}'),
                ),
                width: double.infinity,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: field(
                '계산서 발행처',
                TheWeDropdown<String>(
                  value: issuerSelection,
                  width: double.infinity,
                  items: const ['시공사', '협력사', '직접입력'],
                  labelBuilder: (value) => switch (value) {
                    '시공사' => '시공사 · ${item.contractor}',
                    '협력사' => '협력사 · ${item.partner}',
                    _ => '직접입력',
                  },
                  onChanged: (value) => setState(() {
                    issuerSelection = value ?? '협력사';
                    if (issuerSelection != '직접입력') {
                      invoiceIssuer.text = issuerSelection;
                    }
                    if (issuerSelection == '직접입력' &&
                        ['시공사', '협력사'].contains(invoiceIssuer.text)) {
                      invoiceIssuer.clear();
                    }
                  }),
                ),
                width: double.infinity,
              ),
            ),
            if (issuerSelection == '직접입력') ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: field(
                  '업체명',
                  TextField(
                    controller: invoiceIssuer,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '계산서 발행 업체명 입력',
                    ),
                  ),
                  width: double.infinity,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: field(
                '비고',
                TextField(
                  controller: note,
                  decoration: const InputDecoration(isDense: true),
                ),
                width: double.infinity,
              ),
            ),
            const SizedBox(height: 24),
            TheWeModalActions(
              primaryLabel: '저장',
              secondaryLabel: '취소',
              onSecondaryPressed: () => Navigator.pop(context),
              tertiaryLabel: widget.onDelete == null ? null : '삭제',
              onTertiaryPressed: widget.onDelete,
              onPrimaryPressed: () {
                if (issuerSelection == '직접입력' &&
                    invoiceIssuer.text.trim().isEmpty) {
                  showTheWeSnackBar(
                    context,
                    message: '계산서 발행 업체명을 입력해 주세요.',
                    type: TheWeSnackBarType.error,
                  );
                  return;
                }
                final cycle = int.tryParse(installment.text) ?? 1;
                Navigator.pop(
                  context,
                  item.copyWith(
                    startDate: usageStart,
                    clearStartDate: usageStart == null,
                    endDate: usageEnd,
                    clearEndDate: usageEnd == null,
                    category: category,
                    status: status,
                    installment: cycle < 1 ? 1 : cycle,
                    supplyAmount: supply < 0 ? 0 : supply,
                    adjustmentAmount: adjustmentValue,
                    adjustmentReason: adjustmentReason.text.trim(),
                    note: _mergeNote(note.text, adjustmentReason.text),
                    invoiceIssuer: invoiceIssuer.text.trim(),
                    billingDate: billing,
                    clearBillingDate: billing == null,
                    invoiceDate: invoice,
                    clearInvoiceDate: invoice == null,
                    depositDate: deposit,
                    clearDepositDate: deposit == null,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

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

Widget _cell(
  String value, {
  bool left = false,
  int maxLines = 2,
  bool fitToWidth = false,
}) => Align(
  alignment: left ? Alignment.centerLeft : Alignment.center,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    child: fitToWidth
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: TheWeTextStyle.caption,
            ),
          )
        : Text(
            value,
            textAlign: left ? TextAlign.left : TextAlign.center,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TheWeTextStyle.caption,
          ),
  ),
);
