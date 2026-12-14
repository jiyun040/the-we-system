part of 'approval_admin_settings.dart';

class _LoginSecurityHeader extends ConsumerWidget {
  const _LoginSecurityHeader({required this.account});

  final EmployeeAccount? account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changeButton = account?.canChangeAdminOtp == true
        ? FilledButton.icon(
            key: const ValueKey('admin-otp-change-button'),
            onPressed: () async {
              final changed = await showDialog<bool>(
                context: context,
                builder: (context) => const _ChangeAdminOtpDialog(),
              );
              if (changed == true && context.mounted) {
                showTheWeSnackBar(context, message: 'OTP 번호가 변경되었습니다.');
              }
            },
            icon: const Icon(Icons.pin_outlined, size: 18),
            label: const Text('OTP 번호 변경'),
          )
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final description = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('로그인·2차 인증', style: TheWeTextStyle.title),
            const SizedBox(height: 6),
            Text(
              '관리자 모드 진입에는 OTP 인증이 항상 필요합니다.',
              style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
            ),
          ],
        );
        if (constraints.maxWidth < 640 || changeButton == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              description,
              if (changeButton != null) ...[
                const SizedBox(height: 12),
                changeButton,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: description),
            changeButton,
          ],
        );
      },
    );
  }
}

class _ChangeAdminOtpDialog extends ConsumerStatefulWidget {
  const _ChangeAdminOtpDialog();

  @override
  ConsumerState<_ChangeAdminOtpDialog> createState() =>
      _ChangeAdminOtpDialogState();
}

class _ChangeAdminOtpDialogState extends ConsumerState<_ChangeAdminOtpDialog> {
  final currentController = TextEditingController();
  final nextController = TextEditingController();
  final confirmController = TextEditingController();
  String error = '';
  bool saving = false;

  @override
  void dispose() {
    currentController.dispose();
    nextController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const ValueKey('admin-otp-change-dialog'),
    backgroundColor: TheWeColor.white,
    title: const Text('OTP 번호 변경'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _otpField(controller: currentController, label: '현재 OTP'),
          const SizedBox(height: 10),
          _otpField(controller: nextController, label: '새 OTP'),
          const SizedBox(height: 10),
          _otpField(
            controller: confirmController,
            label: '새 OTP 확인',
            onSubmitted: (_) {
              if (!saving) _submit();
            },
          ),
          if (error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                error,
                style: TheWeTextStyle.caption.copyWith(
                  color: TheWeColor.danger,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context, false),
        child: const Text('취소'),
      ),
      FilledButton(
        key: const ValueKey('admin-otp-change-submit'),
        onPressed: saving ? null : _submit,
        child: Text(saving ? '변경 중...' : '변경'),
      ),
    ],
  );

  Widget _otpField({
    required TextEditingController controller,
    required String label,
    ValueChanged<String>? onSubmitted,
  }) => TextField(
    controller: controller,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 6,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label, counterText: ''),
    onSubmitted: onSubmitted,
  );

  Future<void> _submit() async {
    final currentOtp = currentController.text;
    final nextOtp = nextController.text;
    if (currentOtp.length != 6 || nextOtp.length != 6) {
      setState(() => error = 'OTP는 숫자 6자리로 입력해 주세요.');
      return;
    }
    if (nextOtp != confirmController.text) {
      setState(() => error = '새 OTP 번호가 일치하지 않습니다.');
      return;
    }
    setState(() {
      saving = true;
      error = '';
    });
    final result = await ref
        .read(approvalDashboardControllerProvider.notifier)
        .changeAdminOtp(currentOtp: currentOtp, newOtp: nextOtp);
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      saving = false;
      error = result;
    });
  }
}
