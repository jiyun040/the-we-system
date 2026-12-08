import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_error_state.dart';

class ApprovalDocumentDetailGate extends ConsumerStatefulWidget {
  const ApprovalDocumentDetailGate({
    super.key,
    required this.document,
    required this.builder,
  });

  final ApprovalDocument? document;
  final WidgetBuilder builder;

  @override
  ConsumerState<ApprovalDocumentDetailGate> createState() =>
      _ApprovalDocumentDetailGateState();
}

class _ApprovalDocumentDetailGateState
    extends ConsumerState<ApprovalDocumentDetailGate> {
  String? _requestedId;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(covariant ApprovalDocumentDetailGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document?.id != widget.document?.id) {
      _requestedId = null;
      _failed = false;
    }
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    final document = widget.document;
    if (document == null || !document.detailOmitted) return;
    if (_requestedId == document.id) return;
    _requestedId = document.id;
    Future.microtask(() async {
      final loaded = await ref
          .read(approvalDashboardControllerProvider.notifier)
          .loadDocumentDetail(document.id);
      if (!mounted || loaded) return;
      setState(() => _failed = true);
    });
  }

  void _retry() {
    setState(() {
      _failed = false;
      _requestedId = null;
    });
    _loadIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.document;
    if (document == null || !document.detailOmitted) {
      return widget.builder(context);
    }
    if (_failed) {
      return ApprovalErrorState(
        error: StateError('document_detail_unavailable'),
        title: '문서 내용을 불러오지 못했습니다.',
        fallbackMessage: '네트워크 상태를 확인한 뒤 다시 시도해 주세요.',
        onRetry: _retry,
      );
    }
    return const Center(
      child: CircularProgressIndicator(color: TheWeColor.blue300),
    );
  }
}
