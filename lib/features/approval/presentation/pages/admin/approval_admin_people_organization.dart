import 'package:flutter/services.dart';
import 'package:the_we_system/common/components/the_we_autocomplete_options.dart';

import 'approval_admin_dependencies.dart';
import 'approval_admin_direct_leave.dart';

part 'approval_admin_employee_directory.dart';
part 'approval_admin_organization.dart';
part 'approval_admin_employee_fields.dart';
part 'approval_admin_employee_leave_form.dart';
part 'approval_admin_employee_add.dart';
part 'approval_admin_employee_edit.dart';

class AdminEmployeeManagement extends ConsumerWidget {
  const AdminEmployeeManagement({
    super.key,
    required this.state,
    this.scrollController,
  });
  final ApprovalDashboardState state;
  final ScrollController? scrollController;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = MediaQuery.sizeOf(context).width < 700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '전체 직원 사원관리',
                style: mobile
                    ? TheWeTextStyle.title.copyWith(fontSize: 19)
                    : TheWeTextStyle.title,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _addEmployee(context, ref),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('직원 추가'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _EmployeeManagementDirectory(
          state: state,
          scrollController: scrollController,
          onEdit: (account) => _editEmployee(context, ref, account),
        ),
      ],
    );
  }

  Future<void> _retireEmployee(
    BuildContext context,
    WidgetRef ref,
    EmployeeAccount account,
  ) async {
    final date = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final reason = TextEditingController();
    var errorMessage = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => TheWeModalSurface(
          maxWidth: 540,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TheWeModalHeader(title: '${account.name} 퇴사 처리'),
              const SizedBox(height: 18),
              TextField(
                controller: date,
                decoration: const InputDecoration(
                  labelText: '퇴사일',
                  hintText: 'YYYY-MM-DD',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '퇴사 사유'),
              ),
              if (errorMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.danger,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              TheWeModalActions(
                primaryLabel: '퇴사 처리',
                secondaryLabel: '취소',
                primaryColor: TheWeColor.danger,
                onSecondaryPressed: () => Navigator.pop(dialogContext),
                onPrimaryPressed: () async {
                  final retiredAt = date.text.trim();
                  final retirementReason = reason.text.trim();
                  if (DateTime.tryParse(retiredAt) == null ||
                      retirementReason.isEmpty) {
                    setDialogState(
                      () => errorMessage = DateTime.tryParse(retiredAt) == null
                          ? '퇴사일을 YYYY-MM-DD 형식으로 입력해 주세요.'
                          : '퇴사 사유를 입력해 주세요.',
                    );
                    return;
                  }
                  setDialogState(() => errorMessage = '');
                  final confirmed = await showDialog<bool>(
                    context: dialogContext,
                    builder: (confirmContext) => TheWeConfirmDialog(
                      title: '퇴사 처리할까요?',
                      message:
                          '${account.name}님을 $retiredAt 퇴사 처리합니다.\n사유: $retirementReason',
                      primaryLabel: '확인',
                      secondaryLabel: '취소',
                      primaryColor: TheWeColor.danger,
                      onPrimaryPressed: () =>
                          Navigator.of(confirmContext).pop(true),
                      onSecondaryPressed: () =>
                          Navigator.of(confirmContext).pop(false),
                    ),
                  );
                  if (confirmed != true || !dialogContext.mounted) return;
                  final message = ref
                      .read(approvalDashboardControllerProvider.notifier)
                      .retireEmployee(
                        userId: account.id,
                        retiredAt: retiredAt,
                        reason: retirementReason,
                      );
                  if (message != null) {
                    showTheWeSnackBar(
                      context,
                      message: message,
                      type: TheWeSnackBarType.error,
                    );
                    return;
                  }
                  Navigator.pop(dialogContext);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _rehireEmployee(
    BuildContext context,
    WidgetRef ref,
    EmployeeAccount account,
  ) async {
    final reason = TextEditingController();
    var rehireDate = DateTime.now();
    var errorMessage = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => TheWeModalSurface(
          maxWidth: 540,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TheWeModalHeader(title: '${account.name} 재입사 처리'),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '재입사일  ${DateFormat('yyyy-MM-dd').format(rehireDate)}',
                ),
                onPressed: () async {
                  final picked = await showTheWeDatePicker(
                    dialogContext,
                    initialDate: rehireDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(DateTime.now().year + 2, 12, 31),
                    title: '재입사일 선택',
                    dialogKey: const ValueKey('employee-rehire-date-picker'),
                  );
                  if (picked != null) setDialogState(() => rehireDate = picked);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '재입사 사유'),
              ),
              if (errorMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.danger,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              TheWeModalActions(
                primaryLabel: '재입사 처리',
                secondaryLabel: '취소',
                onSecondaryPressed: () => Navigator.pop(dialogContext),
                onPrimaryPressed: () async {
                  final text = reason.text.trim();
                  if (text.isEmpty) {
                    setDialogState(() => errorMessage = '재입사 사유를 입력해 주세요.');
                    return;
                  }
                  final confirmed = await showDialog<bool>(
                    context: dialogContext,
                    builder: (confirmContext) => TheWeConfirmDialog(
                      title: '재입사 처리할까요?',
                      message:
                          '${account.name}님의 계정을 다시 사용할 수 있도록 처리합니다.\n사유: $text',
                      primaryLabel: '확인',
                      secondaryLabel: '취소',
                      onPrimaryPressed: () =>
                          Navigator.of(confirmContext).pop(true),
                      onSecondaryPressed: () =>
                          Navigator.of(confirmContext).pop(false),
                    ),
                  );
                  if (confirmed != true || !dialogContext.mounted) return;
                  final message = await ref
                      .read(approvalDashboardControllerProvider.notifier)
                      .rehireEmployee(
                        userId: account.id,
                        hireDate: DateFormat('yyyy-MM-dd').format(rehireDate),
                        reason: text,
                      );
                  if (!dialogContext.mounted) return;
                  if (message != null) {
                    setDialogState(() => errorMessage = message);
                    return;
                  }
                  Navigator.pop(dialogContext);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
