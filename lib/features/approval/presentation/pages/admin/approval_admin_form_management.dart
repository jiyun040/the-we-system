part of 'approval_admin_apps_forms.dart';

Future<void> showAdminFormManagementDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final mobile = MediaQuery.sizeOf(context).width < 600;
  if (mobile) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: TheWeColor.background,
      builder: (sheetContext) => FractionallySizedBox(
        key: const ValueKey('mobile-form-management-sheet'),
        heightFactor: .72,
        child: _FormManagementContent(
          mobile: true,
          onClose: () => Navigator.pop(sheetContext),
        ),
      ),
    );
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: TheWeColor.background,
      child: SizedBox(
        width: 820,
        height: 640,
        child: _FormManagementContent(
          mobile: false,
          onClose: () => Navigator.pop(dialogContext),
        ),
      ),
    ),
  );
}

class _FormManagementContent extends ConsumerWidget {
  const _FormManagementContent({required this.mobile, required this.onClose});

  final bool mobile;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(approvalDashboardControllerProvider).asData?.value;
    if (state == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        mobile ? 16 : 24,
        mobile ? 4 : 24,
        mobile ? 16 : 24,
        mobile ? 16 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mobile) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '전자결재 양식 관리',
                    style: TheWeTextStyle.title.copyWith(fontSize: 20),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                  tooltip: '닫기',
                ),
              ],
            ),
            Text(
              '사용하지 않는 양식은 일반 계정에서 바로 숨겨집니다.',
              style: TheWeTextStyle.caption.copyWith(
                color: TheWeColor.black500,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _showFormEditor(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('양식 추가'),
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('전자결재 양식 관리', style: TheWeTextStyle.title),
                      const SizedBox(height: 4),
                      Text(
                        '사용 여부를 끄면 일반 계정의 기안 양식에서 즉시 제외됩니다.',
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.black500,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _showFormEditor(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('양식 추가'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                  tooltip: '닫기',
                ),
              ],
            ),
          const SizedBox(height: 16),
          Expanded(
            child: state.formTemplates.isEmpty
                ? const Center(child: Text('등록된 양식이 없습니다.'))
                : ListView.separated(
                    itemCount: state.formTemplates.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final template = state.formTemplates[index];
                      final enabled = !state.disabledFormTemplateIds.contains(
                        template.id,
                      );
                      return _FormTemplateCard(
                        template: template,
                        enabled: enabled,
                        mobile: mobile,
                        onEnabledChanged: (value) => ref
                            .read(approvalDashboardControllerProvider.notifier)
                            .toggleFormTemplate(template.id, value),
                        onEdit: () =>
                            _showFormEditor(context, ref, template: template),
                        onDelete: () =>
                            _deleteFormTemplate(context, ref, template),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FormTemplateCard extends StatelessWidget {
  const _FormTemplateCard({
    required this.template,
    required this.enabled,
    required this.mobile,
    required this.onEnabledChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final ApprovalFormTemplate template;
  final bool enabled;
  final bool mobile;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(14, mobile ? 9 : 10, 7, mobile ? 9 : 10),
    decoration: BoxDecoration(
      color: TheWeColor.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: TheWeColor.black300.withValues(alpha: .18)),
    ),
    child: mobile
        ? Column(
            children: [
              Row(
                children: [
                  Expanded(child: _FormTemplateDescription(template: template)),
                  Switch(
                    key: ValueKey('form-switch-${template.id}'),
                    value: enabled,
                    onChanged: onEnabledChanged,
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('수정'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('삭제'),
                    style: TextButton.styleFrom(
                      foregroundColor: TheWeColor.danger,
                    ),
                  ),
                ],
              ),
            ],
          )
        : Row(
            children: [
              Expanded(child: _FormTemplateDescription(template: template)),
              Switch(
                key: ValueKey('form-switch-${template.id}'),
                value: enabled,
                onChanged: onEnabledChanged,
              ),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                tooltip: '양식 수정',
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                color: TheWeColor.danger,
                tooltip: '양식 삭제',
              ),
            ],
          ),
  );
}

class _FormTemplateDescription extends StatelessWidget {
  const _FormTemplateDescription({required this.template});

  final ApprovalFormTemplate template;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(template.name, style: TheWeTextStyle.subtitle),
      const SizedBox(height: 3),
      Text(
        '${template.category} · ${ApprovalDocumentLayout.labels[template.documentLayout]} · ${template.description}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
      ),
    ],
  );
}

Future<void> _deleteFormTemplate(
  BuildContext context,
  WidgetRef ref,
  ApprovalFormTemplate template,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: TheWeColor.surfaceAlt,
      title: const Text('양식 삭제'),
      content: Text('${template.name} 양식을 삭제할까요?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(backgroundColor: TheWeColor.danger),
          child: const Text('삭제'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    ref
        .read(approvalDashboardControllerProvider.notifier)
        .deleteFormTemplate(template.id);
  }
}
