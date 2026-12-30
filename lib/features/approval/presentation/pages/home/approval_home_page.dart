import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/side_bar.dart';
import 'package:the_we_system/common/components/text_form_field.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/router/app_router.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_document.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/controllers/admin_mode_restore_intent.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_notice_detail_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'approval_home_overview.dart';
import 'approval_home_processing.dart';

class ApprovalHomePage extends ConsumerStatefulWidget {
  const ApprovalHomePage({super.key});

  @override
  ConsumerState<ApprovalHomePage> createState() => _ApprovalHomePageState();
}

class _ApprovalHomePageState extends ConsumerState<ApprovalHomePage> {
  final TextEditingController searchController = TextEditingController();
  final ScrollController waitingScrollController = ScrollController();
  final ScrollController searchScrollController = ScrollController();
  bool _checkedAdminRestore = false;
  bool _noticePopupChecked = false;

  @override
  void initState() {
    super.initState();
    // 화면이 다시 만들어져도 남아 있는 검색어와 입력창을 맞춘다.
    searchController.text =
        ref.read(approvalDashboardControllerProvider).asData?.value.keyword ??
        '';
  }

  Future<void> _returnToAdminAccessGate(String userId) async {
    final shouldRestore = await shouldOfferAdminModeAfterRefresh(userId);
    if (!mounted || !shouldRestore) return;
    final current = ref.read(approvalDashboardControllerProvider).asData?.value;
    if (current?.currentUser?.id == userId && current?.isAdminMode != true) {
      context.goNamed(AppRouteName.admin);
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    waitingScrollController.dispose();
    searchScrollController.dispose();
    super.dispose();
  }

  void _scrollDocuments(ScrollController controller, double delta) {
    if (!controller.hasClients) {
      return;
    }

    final target = (controller.offset + delta).clamp(
      0.0,
      controller.position.maxScrollExtent,
    );

    controller.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalDashboardControllerProvider);

    return Scaffold(
      backgroundColor: TheWeColor.white,
      appBar: MediaQuery.sizeOf(context).width < 520
          ? const MobileNavigationAppBar()
          : null,
      drawer: MediaQuery.sizeOf(context).width < 520
          ? const MobileNavigationDrawer()
          : null,
      body: state.when(
        data: (approvalState) {
          _showUnreadNotice(approvalState);
          if (!_checkedAdminRestore &&
              approvalState.currentUser?.canAccessAdminMode == true) {
            _checkedAdminRestore = true;
            if (!approvalState.isAdminMode) {
              final userId = approvalState.currentUser!.id;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _returnToAdminAccessGate(userId);
              });
            }
          }
          final dashboard = approvalState.dashboard;
          final keyword = approvalState.keyword.trim();
          final showSearchResults =
              keyword.isNotEmpty &&
              approvalState.isAppEnabled(PortalAppId.approval);

          final isPhone = MediaQuery.sizeOf(context).width < 520;

          final content = Expanded(
            child: SafeArea(
              child: RefreshIndicator(
                color: TheWeColor.blue300,
                onRefresh: () => ref
                    .read(approvalDashboardControllerProvider.notifier)
                    .refresh(),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        isPhone ? 18 : 28,
                        isPhone ? 18 : 24,
                        isPhone ? 18 : 28,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _Header(
                          userName: approvalState.currentUser?.name ?? '사용자',
                          controller: searchController,
                          showAdminAction:
                              isPhone &&
                              approvalState.currentUser?.canAccessAdminMode ==
                                  true,
                          adminActionLabel: approvalState.isAdminMode
                              ? '관리자 관리 화면'
                              : '관리자 계정 전환',
                          onAdminPressed: () =>
                              context.goNamed(AppRouteName.admin),
                          onChanged: ref
                              .read(
                                approvalDashboardControllerProvider.notifier,
                              )
                              .updateKeyword,
                        ),
                      ),
                    ),
                    if (showSearchResults)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          isPhone ? 18 : 28,
                          isPhone ? 18 : 24,
                          isPhone ? 18 : 28,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: ApprovalProcessingSection(
                            title: '검색 결과',
                            documents: _searchDocuments(approvalState, keyword),
                            controller: searchScrollController,
                            mobileLimit: null,
                            onScrollLeft: () =>
                                _scrollDocuments(searchScrollController, -300),
                            onScrollRight: () =>
                                _scrollDocuments(searchScrollController, 300),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        isPhone ? 18 : 28,
                        isPhone ? 18 : 24,
                        isPhone ? 18 : 28,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: ApprovalHomeOverview(state: approvalState),
                      ),
                    ),
                    if (approvalState.isAppEnabled(PortalAppId.approval))
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          isPhone ? 18 : 28,
                          isPhone ? 18 : 28,
                          isPhone ? 18 : 28,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: ApprovalProcessingSection(
                            title: '결재 대기 문서',
                            documents: dashboard.waitingDocuments,
                            controller: waitingScrollController,
                            onScrollLeft: () =>
                                _scrollDocuments(waitingScrollController, -300),
                            onScrollRight: () =>
                                _scrollDocuments(waitingScrollController, 300),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: isPhone ? 18 : 28),
                    ),
                  ],
                ),
              ),
            ),
          );

          if (isPhone) {
            return Row(children: [content]);
          }

          return Row(
            children: [
              SideBar(
                frequentForms: dashboard.frequentForms,
                pendingDocument: dashboard.pendingCount,
                receiveDocument: dashboard.receivedCount,
                openPendingDocument: dashboard.referenceCount,
                scheduledDocument: dashboard.scheduledCount,
              ),
              const SideBarDivider(),
              content,
            ],
          );
        },
        error: (error, stackTrace) => ApprovalHomeLoadFailed(
          onRetry: () =>
              ref.read(approvalDashboardControllerProvider.notifier).refresh(),
        ),
        loading: () =>
            Center(child: CircularProgressIndicator(color: TheWeColor.blue300)),
      ),
    );
  }

  Future<void> _showUnreadNotice(ApprovalDashboardState approvalState) async {
    if (_noticePopupChecked || !mounted) return;
    final userId = approvalState.currentUser?.id;
    if (userId == null) return;
    final notices =
        approvalState.notices
            .where((notice) => !notice.isDraft && notice.isPublished)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (notices.isEmpty) return;

    _noticePopupChecked = true;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final notice = notices.first;
    final key = 'approval_notice_seen_${userId}_${notice.id}';
    if (prefs.getBool(key) == true) return;
    await prefs.setBool(key, true);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        showApprovalNoticeDetailDialog(context, notice);
      }
    });
  }

  /// 상세 화면에서 열 수 있는 문서만 검색한다. 완료 문서와 남의 작성중 문서는 제외한다.
  List<ApprovalDocument> _searchDocuments(
    ApprovalDashboardState state,
    String keyword,
  ) {
    final documents = state.canAccessComprehensiveManagement
        ? state.documents
        : state.visibleDocuments;
    final query = keyword.toLowerCase();
    final userName = state.currentUser?.name;

    return documents.where((document) {
      if (document.status == '완료') return false;
      if (document.status == '작성중' && document.drafter != userName) {
        return false;
      }
      return [
        document.title,
        document.drafter,
        document.form,
        document.department,
      ].any((value) => value.toLowerCase().contains(query));
    }).toList()..sort((a, b) => b.draftedAt.compareTo(a.draftedAt));
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.userName,
    required this.controller,
    required this.onChanged,
    required this.showAdminAction,
    required this.adminActionLabel,
    required this.onAdminPressed,
  });

  final String userName;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool showAdminAction;
  final String adminActionLabel;
  final VoidCallback onAdminPressed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760;

        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 16,
          children: [
            SizedBox(
              width: narrow ? constraints.maxWidth : 360,
              child: Row(
                children: [
                  Text('홈', style: TheWeTextStyle.pageTitle),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: TheWeColor.blue100.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$userName님',
                      style: TheWeTextStyle.caption.copyWith(
                        color: TheWeColor.blue300,
                      ),
                    ),
                  ),
                  if (showAdminAction) ...[
                    const Spacer(),
                    IconButton(
                      onPressed: onAdminPressed,
                      tooltip: adminActionLabel,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(
              width: narrow ? constraints.maxWidth : 360,
              child: Row(
                children: [
                  Expanded(
                    child: CustomTextFormField(
                      controller: controller,
                      height: 42,
                      maxLines: 1,
                      textInputAction: TextInputAction.search,
                      onChanged: onChanged,
                      decoration: InputDecoration(
                        hintText: '문서명, 기안자, 양식 검색',
                        prefixIcon: Icon(
                          Icons.search,
                          color: TheWeColor.black500,
                          size: 18,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ApprovalHomeIconAction(
                    icon: Icons.settings_outlined,
                    message: '설정',
                    onPressed: () => context.pushNamed(AppRouteName.settings),
                  ),
                  const SizedBox(width: 6),
                  ApprovalHomeIconAction(
                    icon: Icons.help_outline,
                    message: '도움말',
                    onPressed: () => context.pushNamed(AppRouteName.help),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
