part of 'sales_ledger_page.dart';

class _SalesLedgerArchivesPage extends StatefulWidget {
  const _SalesLedgerArchivesPage({required this.api});

  final SalesApiService api;

  @override
  State<_SalesLedgerArchivesPage> createState() =>
      _SalesLedgerArchivesPageState();
}

class _SalesLedgerArchivesPageState extends State<_SalesLedgerArchivesPage> {
  List<SalesLedgerArchive> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.api.fetchArchives();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _rename(SalesLedgerArchive item) async {
    final controller = TextEditingController(
      text: item.name.replaceAll(RegExp(r'\.xlsx$'), ''),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TheWeModalSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TheWeModalHeader(
              title: '파일 이름 수정',
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 18),
            TextField(controller: controller, autofocus: true),
            const SizedBox(height: 18),
            TheWeModalActions(
              primaryLabel: '저장',
              secondaryLabel: '취소',
              onPrimaryPressed: () => Navigator.pop(context, controller.text),
              onSecondaryPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    await widget.api.renameArchive(item.year, name.trim());
    await _load();
  }

  Future<void> _download(SalesLedgerArchive item) async {
    final bytes = await widget.api.downloadArchive(item.year);
    await FileSaver.instance.saveFile(
      name: item.name.replaceAll(RegExp(r'\.xlsx$'), ''),
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  Future<void> _delete(SalesLedgerArchive item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => TheWeConfirmDialog(
        title: '보관 파일을 삭제할까요?',
        message: '${item.year}년 매출관리대장이 삭제됩니다.',
        primaryLabel: '삭제',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.pop(context, true),
        onSecondaryPressed: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true) return;
    await widget.api.deleteArchive(item.year);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return TheWeSubPageScaffold(
      title: '보관된 연간 매출관리대장',
      subtitle: '해당 리스트 클릭 시 파일이 다운로드되며, 파일명 수정이 가능합니다.',
      child: _items.isEmpty
          ? Center(
              child: Text(
                '보관된 연간 매출관리대장이 없습니다.',
                style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
              ),
            )
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    color: TheWeColor.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: TheWeColor.black300.withValues(alpha: 0.35),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 6,
                      ),
                      leading: const Icon(
                        Icons.description_outlined,
                        color: TheWeColor.green,
                      ),
                      title: Text(
                        '${item.year}년 매출관리대장',
                        style: TheWeTextStyle.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: TheWeTextStyle.caption),
                          const SizedBox(height: 2),
                          Text(
                            '보관일 ${_formatArchiveDate(item.updatedAt)}',
                            style: TheWeTextStyle.caption.copyWith(
                              fontSize: 11,
                              color: TheWeColor.black500,
                            ),
                          ),
                        ],
                      ),
                      onTap: () => _download(item),
                      trailing: Wrap(
                        children: [
                          IconButton(
                            tooltip: '파일 이름 수정',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _rename(item),
                          ),
                          IconButton(
                            tooltip: '삭제',
                            color: TheWeColor.danger,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(item),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

String _formatArchiveDate(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${local.year}.${twoDigits(local.month)}.${twoDigits(local.day)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}
