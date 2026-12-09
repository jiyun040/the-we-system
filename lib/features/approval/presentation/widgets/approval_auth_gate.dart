import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/features/approval/presentation/controllers/admin_mode_restore_intent.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/pages/admin/approval_admin_page.dart';
import 'package:the_we_system/features/approval/presentation/pages/auth/approval_login_page.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_error_state.dart';

String? _resolvedUserId;

@visibleForTesting
void resetAdminRestoreCheckForTesting() => _resolvedUserId = null;

class ApprovalAuthGate extends ConsumerStatefulWidget {
  const ApprovalAuthGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ApprovalAuthGate> createState() => _ApprovalAuthGateState();
}

class _ApprovalAuthGateState extends ConsumerState<ApprovalAuthGate> {
  bool _checkingRestore = false;
  bool _needsAdminRestore = false;

  void _resolve() {
    _resolvedUserId = ref
        .read(approvalDashboardControllerProvider)
        .asData
        ?.value
        .currentUser
        ?.id;
    _needsAdminRestore = false;
  }

  void _checkAdminRestore(ApprovalDashboardState value) {
    final user = value.currentUser;
    if (user == null) {
      _resolvedUserId = null;
      _needsAdminRestore = false;
      return;
    }
    if (_checkingRestore || _needsAdminRestore) return;
    if (_resolvedUserId == user.id) return;
    if (!user.canAccessAdminMode || value.isAdminMode) {
      _resolvedUserId = user.id;
      return;
    }
    _checkingRestore = true;
    shouldOfferAdminModeAfterRefresh(user.id)
        .then((restore) {
          if (!mounted) return;
          setState(() {
            _checkingRestore = false;
            _needsAdminRestore = restore;
            if (!restore) _resolvedUserId = user.id;
          });
        })
        .catchError((_) {
          if (!mounted) return;
          setState(() {
            _checkingRestore = false;
            _resolvedUserId = user.id;
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalDashboardControllerProvider);

    return state.when(
      data: (value) {
        _checkAdminRestore(value);
        if (value.currentUser == null) return const ApprovalLoginPage();
        if (_checkingRestore) return _loading();
        if (_needsAdminRestore && !value.isAdminMode) {
          return Scaffold(
            backgroundColor: TheWeColor.background,
            body: ApprovalAdminAccessGate(
              onVerified: () => setState(_resolve),
              onDismissed: () => setState(_resolve),
            ),
          );
        }
        return widget.child;
      },
      error: (error, stackTrace) => Scaffold(
        backgroundColor: TheWeColor.white,
        body: ApprovalErrorState(
          error: error,
          title: '서버에 연결할 수 없습니다.',
          onRetry: () => ref.invalidate(approvalDashboardControllerProvider),
        ),
      ),
      loading: _loading,
    );
  }

  Widget _loading() => Scaffold(
    body: Center(child: CircularProgressIndicator(color: TheWeColor.blue300)),
  );
}
