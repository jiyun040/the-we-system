import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';

const approvalDetailAccessQuery = 'access';
const approvalDetailOtpAccess = 'otp';

class ApprovalDocumentOtpGate extends StatefulWidget {
  const ApprovalDocumentOtpGate({super.key, required this.child});

  final Widget child;

  @override
  State<ApprovalDocumentOtpGate> createState() =>
      _ApprovalDocumentOtpGateState();
}

class _ApprovalDocumentOtpGateState extends State<ApprovalDocumentOtpGate> {
  bool _unlocked = false;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestOtp());
  }

  Future<void> _requestOtp() async {
    if (!mounted || _unlocked || _dialogOpen) return;
    _dialogOpen = true;
    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DocumentOtpDialog(),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (verified == true) {
      setState(() => _unlocked = true);
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(AppRouteName.admin);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;
    return Stack(
      key: const ValueKey('approval-document-otp-locked'),
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: IgnorePointer(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: widget.child,
            ),
          ),
        ),
        ColoredBox(color: TheWeColor.white.withValues(alpha: 0.2)),
      ],
    );
  }
}

class _DocumentOtpDialog extends ConsumerStatefulWidget {
  const _DocumentOtpDialog();

  @override
  ConsumerState<_DocumentOtpDialog> createState() => _DocumentOtpDialogState();
}

class _DocumentOtpDialogState extends ConsumerState<_DocumentOtpDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _verifying = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final otp = _controller.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'OTP 6자리를 입력해 주세요.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final valid = await ref.read(theWeApiServiceProvider).verifyAdminOtp(otp);
      if (!mounted) return;
      if (valid) {
        Navigator.pop(context, true);
        return;
      }
      setState(() => _error = 'OTP 번호가 올바르지 않습니다.');
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) setState(() => _error = 'OTP를 확인하지 못했습니다.');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TheWeModalSurface(
      maxWidth: 460,
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TheWeModalAlertIcon(
            icon: Icons.lock_outline_rounded,
            foregroundColor: TheWeColor.blue300,
            backgroundColor: TheWeColor.blueSurface,
          ),
          const SizedBox(height: 22),
          Text(
            '이 문서를 확인하시겠습니까?',
            textAlign: TextAlign.center,
            style: TheWeTextStyle.title.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Text(
            '관리자 OTP 앱에 표시된 6자리 번호를 입력하면 문서 내용이 표시됩니다.',
            textAlign: TextAlign.center,
            style: TheWeTextStyle.body.copyWith(
              height: 1.6,
              color: TheWeColor.black500,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            key: const ValueKey('approval-document-otp-field'),
            controller: _controller,
            autofocus: true,
            maxLength: 6,
            obscureText: true,
            obscuringCharacter: '•',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            enabled: !_verifying,
            decoration: InputDecoration(
              labelText: 'OTP 인증번호',
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 24),
          TheWeModalActions(
            centered: true,
            secondaryLabel: '취소',
            primaryLabel: _verifying ? '확인 중' : '확인',
            onSecondaryPressed: _verifying
                ? null
                : () => Navigator.pop(context, false),
            onPrimaryPressed: _verifying ? null : _verify,
          ),
        ],
      ),
    );
  }
}
