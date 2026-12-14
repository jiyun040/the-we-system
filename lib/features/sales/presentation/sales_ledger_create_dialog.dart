part of 'sales_ledger_page.dart';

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
        optionsViewBuilder: (context, onSelected, foundOptions) =>
            TheWeAutocompleteOptions(
              options: foundOptions,
              onSelected: onSelected,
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
