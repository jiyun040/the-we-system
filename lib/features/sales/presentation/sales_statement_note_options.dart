part of 'sales_ledger_page.dart';

class _StatementNoteOptionsDialog extends StatefulWidget {
  const _StatementNoteOptionsDialog({this.initial = const {}});

  final Set<String> initial;

  @override
  State<_StatementNoteOptionsDialog> createState() =>
      _StatementNoteOptionsDialogState();
}

class _StatementNoteOptionsDialogState
    extends State<_StatementNoteOptionsDialog> {
  late final Set<String> selected = {...widget.initial};

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: TheWeModalSurface(
      width: 520,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TheWeModalHeader(
            title: '내역서 비고 선택',
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 12),
          for (final option in const [
            ('shortRental', statementShortRentalNote),
            ('shortMonth', statementShortMonthNote),
            ('negotiation', '※ 현장 여건으로 네고된 사항입니다.'),
          ])
            CheckboxListTile(
              value: selected.contains(option.$1),
              title: Text(option.$2),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (value) => setState(
                () => value == true
                    ? selected.add(option.$1)
                    : selected.remove(option.$1),
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('확인'),
            ),
          ),
        ],
      ),
    ),
  );
}
