import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/side_bar.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'approval_board_attachments.dart';
import 'approval_board_filter_bar.dart';
import 'approval_board_post_card.dart';
import 'approval_board_post_detail.dart';
import 'approval_board_post_editor.dart';

class ApprovalBoardPage extends ConsumerStatefulWidget {
  const ApprovalBoardPage({
    super.key,
    this.initialDepartment,
    this.initialRoomId,
    this.initialPostId,
  });
  final String? initialDepartment;
  final String? initialRoomId;
  final String? initialPostId;

  @override
  ConsumerState<ApprovalBoardPage> createState() => _ApprovalBoardPageState();
}

class _ApprovalBoardPageState extends ConsumerState<ApprovalBoardPage> {
  List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> rooms = [];
  String? selectedRoomId;
  String selectedDepartment = '';
  bool onlyMyPosts = false;
  String? error;
  bool loading = true;
  String? _autoOpenPostId;

  @override
  void initState() {
    super.initState();
    selectedDepartment = widget.initialDepartment ?? '';
    selectedRoomId = widget.initialRoomId;
    _load();
  }

  Future<void> _load() async {
    final api = ref.read<Dio>(dioProvider);
    List<Map<String, dynamic>> loadedRooms = rooms;
    try {
      final roomsResponse = await api.get<Map<String, dynamic>>('/board/rooms');
      loadedRooms = (roomsResponse.data?['rooms'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final selectedRoom = loadedRooms.where(
        (room) => room['id'].toString() == selectedRoomId,
      );
      if (selectedRoomId != null &&
          selectedRoom.isNotEmpty &&
          selectedRoom.first['canAccess'] != true) {
        final deniedName = selectedRoom.first['name']?.toString() ?? '자료공유 방';
        selectedRoomId = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showBoardRoomPermissionDialog(context, deniedName);
        });
      }
      if (selectedRoomId == null && widget.initialPostId == null) {
        final prefs = await SharedPreferences.getInstance();
        Map<String, dynamic>? newest;
        String? newestRoomId;
        for (final room in loadedRooms) {
          final roomId = room['id'].toString();
          final roomPosts = await api.get<Map<String, dynamic>>(
            '/board/posts',
            queryParameters: {'roomId': roomId},
          );
          final candidates =
              (roomPosts.data?['posts'] as List<dynamic>? ?? const [])
                  .whereType<Map>()
                  .map((post) => Map<String, dynamic>.from(post));
          for (final post in candidates) {
            final postId = post['id']?.toString();
            if (postId == null ||
                prefs.getString('board-room-$roomId') == postId) {
              continue;
            }
            if (newest == null ||
                _createdAt(post).isAfter(_createdAt(newest))) {
              newest = post;
              newestRoomId = roomId;
            }
          }
        }
        if (newestRoomId != null) {
          selectedRoomId = newestRoomId;
          _autoOpenPostId = newest?['id']?.toString();
        }
      }
    } on DioException catch (exception) {
      developer.log(
        '자료공유 방 목록 조회 실패: ${exception.response?.statusCode ?? 'network'} ${exception.message}',
        name: 'approval_board',
        error: exception.error,
      );
      loadedRooms = const [];
    } catch (exception, stackTrace) {
      developer.log(
        '자료공유 방 목록 조회 중 예외 발생',
        name: 'approval_board',
        error: exception,
        stackTrace: stackTrace,
      );
      loadedRooms = const [];
    }
    try {
      final response = await api.get<Map<String, dynamic>>(
        '/board/posts',
        queryParameters: {if (selectedRoomId != null) 'roomId': selectedRoomId},
      );
      if (!mounted) return;
      setState(() {
        posts = (response.data?['posts'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        rooms = loadedRooms;
        loading = false;
        error = null;
      });
      final targetId = widget.initialPostId ?? _autoOpenPostId;
      _autoOpenPostId = null;
      if (targetId != null) {
        Map<String, dynamic>? target;
        for (final post in posts) {
          if (post['id'].toString() == targetId) {
            target = post;
            break;
          }
        }
        if (target != null && mounted) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => showBoardPostDetail(context, ref, target!),
          );
        }
      }
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        setState(() {
          loading = false;
          error = '게시글을 불러오지 못했습니다.';
        });
      }
    }
  }

  DateTime _createdAt(Map<String, dynamic> post) =>
      DateTime.tryParse(post['createdAt']?.toString() ?? '') ?? DateTime(1970);

  Future<void> _edit([Map<String, dynamic>? post]) => showBoardPostEditor(
    context,
    ref,
    post: post,
    selectedRoomId: selectedRoomId,
    selectedDepartment: selectedDepartment,
    readRooms: () => rooms,
    onSaved: _load,
  );

  Future<void> _selectRoom(Map<String, dynamic> room) async {
    if (room['canAccess'] != true) {
      await showBoardRoomPermissionDialog(
        context,
        room['name']?.toString() ?? '자료공유 방',
      );
      return;
    }
    setState(() {
      selectedRoomId = selectedRoomId == room['id'].toString()
          ? null
          : room['id'].toString();
      selectedDepartment = '';
      onlyMyPosts = false;
    });
    await _load();
  }

  Future<void> _delete(Map<String, dynamic> post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => TheWeConfirmDialog(
        title: '게시글을 삭제할까요?',
        message: '삭제한 게시글은 복구할 수 없습니다.',
        primaryLabel: '삭제',
        secondaryLabel: '취소',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.of(context).pop(true),
        onSecondaryPressed: () => Navigator.of(context).pop(false),
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read<Dio>(dioProvider).delete('/board/posts/${post['id']}');
      await _load();
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) setState(() => error = '게시글을 삭제하지 못했습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalDashboardControllerProvider).asData?.value;
    final currentUserId = state?.currentUser?.id;
    final visible = posts
        .where(
          (post) =>
              (post['department']?.toString() ?? '') == selectedDepartment,
        )
        .where(
          (post) =>
              !onlyMyPosts ||
              post['authorId'] == currentUserId ||
              ((post['userIds'] as List<dynamic>?) ?? const [])
                  .map((id) => id.toString())
                  .contains(currentUserId),
        )
        .toList();
    final mobile = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      backgroundColor: TheWeColor.white,
      appBar: mobile ? const MobileNavigationAppBar() : null,
      drawer: mobile ? const MobileNavigationDrawer() : null,
      body: Row(
        children: [
          if (!mobile && state != null)
            SideBar(
              frequentForms: state.dashboard.frequentForms,
              pendingDocument: state.dashboard.pendingCount,
              receiveDocument: state.dashboard.receivedCount,
              openPendingDocument: state.dashboard.referenceCount,
              scheduledDocument: state.dashboard.scheduledCount,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('자료공유', style: TheWeTextStyle.title),
                      ),
                      FilledButton.icon(
                        onPressed: () => _edit(),
                        icon: const Icon(Icons.edit),
                        label: const Text('글쓰기'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ApprovalBoardFilterBar(
                    rooms: rooms,
                    departments: state?.departments ?? const [],
                    selectedRoomId: selectedRoomId,
                    selectedDepartment: selectedDepartment,
                    onlyMyPosts: onlyMyPosts,
                    onRoomSelected: _selectRoom,
                    onDepartmentSelected: (department) => setState(() {
                      selectedDepartment = department;
                      selectedRoomId = null;
                      onlyMyPosts = false;
                    }),
                    onMyPostsSelected: () => setState(() {
                      onlyMyPosts = true;
                      selectedDepartment = '';
                      selectedRoomId = null;
                    }),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: TheWeTextStyle.body.copyWith(
                          color: TheWeColor.danger,
                        ),
                      ),
                    ),
                  if (loading) const Center(child: CircularProgressIndicator()),
                  if (!loading && visible.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('등록된 게시글이 없습니다.')),
                    ),
                  for (final post in visible)
                    ApprovalBoardPostCard(
                      post: post,
                      canManage:
                          post['authorId'] == state?.currentUser?.id ||
                          (state?.currentUser?.isAdmin == true ||
                              state?.currentUser?.isSystemAdministrator ==
                                  true),
                      onTap: () => showBoardPostDetail(context, ref, post),
                      onEdit: () => _edit(post),
                      onDelete: () => _delete(post),
                      onOpenAttachment: (attachment) =>
                          openBoardAttachment(context, ref, attachment),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
