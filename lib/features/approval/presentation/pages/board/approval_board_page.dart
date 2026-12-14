import 'dart:typed_data';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/side_bar.dart';
import 'package:the_we_system/common/components/the_we_dropdown.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/core/platform/link_download.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';
import 'package:the_we_system/features/approval/domain/entities/document/approval_attachment.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/widgets/approval_document_sheet_attachments.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _previewMaxBytes = 30 * 1024 * 1024;

bool _canPreview(String name, String mimeType, int size) {
  if (size > _previewMaxBytes) return false;
  final lower = name.toLowerCase();
  return mimeType.startsWith('image/') ||
      mimeType.startsWith('text/') ||
      mimeType == 'application/pdf' ||
      const [
        '.png', '.jpg', '.jpeg', '.gif', '.webp', '.pdf', //
        '.txt', '.csv', '.json', '.md', '.xml',
      ].any(lower.endsWith);
}

String _formatPercent(int sent, int total) =>
    total <= 0 ? '0%' : '${(sent * 100 ~/ total).clamp(0, 100)}%';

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
          if (mounted) _showRoomPermissionDialog(deniedName);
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
            (_) => _openPostDetail(target!),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = '게시글을 불러오지 못했습니다.';
        });
      }
    }
  }

  Future<void> _showRoomPermissionDialog(String roomName) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => TheWeModalSurface(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TheWeModalHeader(title: '자료공유 방 접근 권한'),
            const SizedBox(height: 18),
            const TheWeModalAlertIcon(),
            const SizedBox(height: 14),
            Text('“$roomName” 방을 볼 권한이 없습니다.', style: TheWeTextStyle.subtitle),
            const SizedBox(height: 8),
            Text(
              '소속 부서 방이 아니거나 관리자가 권한을 부여하지 않은 방입니다.',
              style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('확인'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime _createdAt(Map<String, dynamic> post) =>
      DateTime.tryParse(post['createdAt']?.toString() ?? '') ?? DateTime(1970);

  Future<void> _edit([Map<String, dynamic>? post]) async {
    final state = ref.read(approvalDashboardControllerProvider).asData?.value;
    final title = TextEditingController(text: post?['title']?.toString() ?? '');
    final content = TextEditingController(
      text: post?['content']?.toString() ?? '',
    );
    // 게시판 선택값. null은 미선택, ''은 전체게시판, 'room:<id>'는 방, 그 외는 부서.
    // 새 글은 보고 있던 방·부서가 없으면 비워 두고, 저장할 때 글쓴이 부서로 보낸다.
    String? board;
    final initialRoomId = post == null
        ? selectedRoomId
        : post['roomId']?.toString();
    if (initialRoomId != null) {
      board = 'room:$initialRoomId';
    } else if (post != null) {
      board = post['department']?.toString() ?? '';
    } else if (selectedDepartment.isNotEmpty) {
      board = selectedDepartment;
    }
    final authorId = post?['authorId']?.toString() ?? state?.currentUser?.id;
    var authorDepartment = state?.currentUser?.department ?? '';
    for (final account in state?.accounts ?? const []) {
      if (account.id == authorId) authorDepartment = account.department;
    }
    var targetMode = (post?['userIds'] as List<dynamic>?)?.isNotEmpty == true
        ? 'employee'
        : 'department';
    final selectedUserIds = <String>{
      for (final id in (post?['userIds'] as List<dynamic>? ?? const []))
        id.toString(),
    };

    final savedFiles = BoardAttachmentInfo.listFrom(post?['attachments']);
    final removedFileIds = <String>{};
    final pendingFiles = <BoardPendingFile>[];
    var savedPostId = post?['id']?.toString();
    var message = '';
    var progress = '';
    var saving = false;
    var draggingFiles = false;

    int attachedCount() => savedFiles.length + pendingFiles.length;

    Future<void> addFiles(
      Iterable<XFile> selectedFiles,
      StateSetter update,
    ) async {
      for (final file in selectedFiles) {
        if (attachedCount() >= boardAttachmentMaxCount) {
          update(
            () => message = '첨부파일은 $boardAttachmentMaxCount개까지 등록할 수 있습니다.',
          );
          break;
        }
        final length = await file.length();
        if (length <= 0) {
          update(() => message = '빈 파일은 첨부할 수 없습니다.');
          continue;
        }
        pendingFiles.add(
          BoardPendingFile(
            name: file.name,
            mimeType: file.mimeType ?? 'application/octet-stream',
            size: length,
            file: file,
          ),
        );
      }
      update(() {});
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _ControllerDisposer(
        controllers: [title, content],
        child: StatefulBuilder(
          builder: (context, update) => AlertDialog(
            backgroundColor: TheWeColor.surfaceAlt,
            title: Text(post == null ? '게시글 작성' : '게시글 수정'),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('게시 대상'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('부서별'),
                          selected: targetMode == 'department',
                          onSelected: (_) => update(() {
                            targetMode = 'department';
                            selectedUserIds.clear();
                          }),
                        ),
                        ChoiceChip(
                          label: const Text('직원별'),
                          selected: targetMode == 'employee',
                          onSelected: (_) => update(() {
                            targetMode = 'employee';
                            board = null;
                          }),
                        ),
                      ],
                    ),
                    if (targetMode == 'employee') ...[
                      const SizedBox(height: 8),
                      TheWeDropdown<String>(
                        value: null,
                        items: (state?.accounts ?? const [])
                            .where(
                              (a) =>
                                  !a.isRetired &&
                                  !a.isSystemAdministrator &&
                                  !selectedUserIds.contains(a.id),
                            )
                            .map((a) => a.id)
                            .toList(),
                        labelText: '직원 선택',
                        hintText: '직원을 선택하세요',
                        labelBuilder: (id) => (state?.accounts ?? const [])
                            .firstWhere((a) => a.id == id)
                            .name,
                        onChanged: (id) {
                          if (id != null) update(() => selectedUserIds.add(id));
                        },
                      ),
                      if (selectedUserIds.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final account
                                in (state?.accounts ?? const []).where(
                                  (a) => selectedUserIds.contains(a.id),
                                ))
                              InputChip(
                                label: Text(account.name),
                                onDeleted: () => update(
                                  () => selectedUserIds.remove(account.id),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    if (targetMode == 'department') ...[
                      TheWeDropdown<String>(
                        value: board,
                        items: [
                          '',
                          ...?state?.departments,
                          ...rooms.map((room) => 'room:${room['id']}'),
                        ],
                        labelText: '게시판',
                        hintText: '미선택 시 내 부서 게시판',
                        labelBuilder: (value) {
                          if (value.isEmpty) return '전체게시판';
                          if (value.startsWith('room:')) {
                            final id = value.substring(5);
                            return '방 · ${rooms.firstWhere((room) => room['id'].toString() == id)['name']}';
                          }
                          return '$value 게시판';
                        },
                        onChanged: saving
                            ? (_) {}
                            : (value) => update(() => board = value),
                      ),
                    ],
                    const SizedBox(height: 24),
                    TextField(
                      controller: title,
                      maxLength: 200,
                      decoration: const InputDecoration(labelText: '제목'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: content,
                      minLines: 5,
                      maxLines: 12,
                      decoration: const InputDecoration(labelText: '내용'),
                    ),
                    const SizedBox(height: 12),
                    DropTarget(
                      onDragEntered: (_) => update(() => draggingFiles = true),
                      onDragExited: (_) => update(() => draggingFiles = false),
                      onDragDone: (details) async {
                        update(() => draggingFiles = false);
                        await addFiles(details.files, update);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        constraints: const BoxConstraints(minHeight: 152),
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: draggingFiles
                              ? TheWeColor.blueSurface
                              : TheWeColor.white,
                          border: Border.all(
                            color: draggingFiles
                                ? TheWeColor.blue300
                                : TheWeColor.black300.withValues(alpha: .6),
                            width: draggingFiles ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OutlinedButton.icon(
                              onPressed:
                                  saving ||
                                      attachedCount() >= boardAttachmentMaxCount
                                  ? null
                                  : () async {
                                      final picked = await openFiles();
                                      await addFiles(picked, update);
                                    },
                              icon: const Icon(Icons.attach_file),
                              label: const Text(
                                '자료 첨부 (최대 $boardAttachmentMaxCount개)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              draggingFiles
                                  ? '여기에 놓으면 파일이 첨부됩니다.'
                                  : '파일을 이 넓은 영역에 끌어 놓아도 됩니다.',
                              style: TheWeTextStyle.caption.copyWith(
                                color: draggingFiles
                                    ? TheWeColor.blue300
                                    : TheWeColor.black500,
                              ),
                            ),
                            if (attachedCount() > 0) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final file in savedFiles)
                                    _attachmentChip(
                                      name: file.name,
                                      onPressed: () => _openAttachment(file),
                                      onDeleted: saving
                                          ? null
                                          : () => update(() {
                                              savedFiles.remove(file);
                                              removedFileIds.add(file.id);
                                            }),
                                    ),
                                  for (final file in pendingFiles)
                                    _attachmentChip(
                                      name: file.name,
                                      onPressed: () =>
                                          _previewPendingFile(file),
                                      onDeleted: saving
                                          ? null
                                          : () => update(
                                              () => pendingFiles.remove(file),
                                            ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (progress.isNotEmpty)
                      Text(progress, style: TheWeTextStyle.caption),
                    if (message.isNotEmpty)
                      Text(
                        message,
                        style: TheWeTextStyle.caption.copyWith(
                          color: TheWeColor.danger,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (title.text.trim().isEmpty ||
                            content.text.trim().isEmpty) {
                          update(() => message = '제목과 내용을 입력해 주세요.');
                          return;
                        }
                        final roomId = board?.startsWith('room:') == true
                            ? board!.substring(5)
                            : null;
                        // 게시판도 직원도 고르지 않았으면 글쓴이 부서로 보낸다.
                        final department = roomId != null
                            ? ''
                            : board ??
                                  (selectedUserIds.isNotEmpty
                                      ? ''
                                      : authorDepartment);
                        if (board == null &&
                            selectedUserIds.isEmpty &&
                            department.isEmpty) {
                          update(() => message = '게시판을 선택해 주세요.');
                          return;
                        }
                        update(() {
                          saving = true;
                          message = '';
                        });
                        try {
                          final data = {
                            'title': title.text.trim(),
                            'content': content.text.trim(),
                            'department': department,
                            'userIds': targetMode == 'employee'
                                ? selectedUserIds.toList()
                                : <String>[],
                            'roomId': ?roomId,
                          };

                          final dio = ref.read<Dio>(dioProvider);
                          if (savedPostId == null) {
                            final created = await dio
                                .post<Map<String, dynamic>>(
                                  '/board/posts',
                                  data: data,
                                );
                            savedPostId = created.data?['id']?.toString();
                          } else {
                            await dio.patch(
                              '/board/posts/$savedPostId',
                              data: data,
                            );
                          }

                          final postId = savedPostId;
                          if (postId == null) {
                            throw const ApiException('게시글을 저장하지 못했습니다.');
                          }

                          final attachments = BoardAttachmentApi(dio);
                          for (final id in removedFileIds.toList()) {
                            await attachments.delete(id);
                            removedFileIds.remove(id);
                          }
                          final total = pendingFiles.length;
                          var done = 0;
                          while (pendingFiles.isNotEmpty) {
                            final file = pendingFiles.first;
                            final label =
                                '첨부파일 업로드 중 (${done + 1}/$total) ${file.name}';
                            update(() => progress = '$label 0%');
                            final uploaded = await attachments.upload(
                              postId,
                              file,
                              onProgress: (sent) => update(
                                () => progress =
                                    '$label ${_formatPercent(sent, file.size)}',
                              ),
                            );
                            update(() {
                              pendingFiles.removeAt(0);
                              savedFiles.add(uploaded);
                            });
                            done++;
                          }
                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          await _load();
                        } on DioException catch (cause) {
                          update(() {
                            saving = false;
                            progress = '';
                            message = ApiException.fromDio(cause).message;
                          });
                        } on ApiException catch (cause) {
                          update(() {
                            saving = false;
                            progress = '';
                            message = savedPostId == null
                                ? cause.message
                                : '게시글은 저장했지만 첨부파일을 모두 반영하지 못했습니다. '
                                      '다시 저장하면 남은 파일을 이어서 올립니다. (${cause.message})';
                          });
                        }
                      },
                child: const Text('저장'),
              ),
            ],
          ),
        ),
      ),
    );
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
    } catch (_) {
      if (mounted) setState(() => error = '게시글을 삭제하지 못했습니다.');
    }
  }

  Widget _attachmentChip({
    required String name,
    required VoidCallback onPressed,
    required VoidCallback? onDeleted,
  }) => InputChip(
    avatar: const Icon(Icons.attach_file_outlined, size: 18),
    label: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Text(name, overflow: TextOverflow.ellipsis),
    ),
    tooltip: '미리보기',
    onPressed: onPressed,
    onDeleted: onDeleted,
  );

  Future<Uint8List?> _fetchAttachment(BoardAttachmentInfo attachment) async {
    showTheWeSnackBar(
      context,
      message: '${attachment.name} 파일을 불러오는 중입니다.',
      type: TheWeSnackBarType.info,
    );
    try {
      final bytes = await BoardAttachmentApi(
        ref.read<Dio>(dioProvider),
      ).download(attachment.id);
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
      return bytes;
    } on ApiException catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '첨부파일을 불러오지 못했습니다. ${error.message}',
          type: TheWeSnackBarType.error,
        );
      }
      return null;
    }
  }

  Future<void> _previewPendingFile(BoardPendingFile file) async {
    if (!_canPreview(file.name, file.mimeType, file.size)) {
      showTheWeSnackBar(
        context,
        message: '이 파일은 미리보기를 지원하지 않습니다. 올린 뒤 내려받아 확인해 주세요.',
        type: TheWeSnackBarType.info,
      );
      return;
    }
    final bytes = await file.file.readAsBytes();
    if (!mounted) return;
    await showApprovalAttachmentPreview(
      context,
      ApprovalAttachment.fromBytes(
        name: file.name,
        mimeType: file.mimeType,
        bytes: bytes,
      ),
    );
  }

  Future<void> _openAttachment(BoardAttachmentInfo attachment) async {
    if (!_canPreview(attachment.name, attachment.mimeType, attachment.size)) {
      await _downloadAttachment(attachment);
      return;
    }
    final bytes = await _fetchAttachment(attachment);
    if (bytes == null || !mounted) return;
    await showApprovalAttachmentPreview(
      context,
      ApprovalAttachment.fromBytes(
        name: attachment.name,
        mimeType: attachment.mimeType,
        bytes: bytes,
      ),
    );
  }

  Future<void> _downloadAttachment(BoardAttachmentInfo attachment) async {
    showTheWeSnackBar(
      context,
      message: '${attachment.name} 다운로드를 시작합니다.',
      type: TheWeSnackBarType.info,
    );
    try {
      final url = await BoardAttachmentApi(
        ref.read<Dio>(dioProvider),
      ).downloadLink(attachment.id);
      await startLinkDownload(
        url: url,
        name: attachment.name,
        mimeType: attachment.mimeType,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      showTheWeSnackBar(
        context,
        message: '첨부파일을 내려받지 못했습니다. ${error.message}',
        type: TheWeSnackBarType.error,
      );
    } on Object {
      if (!mounted) return;
      showTheWeSnackBar(
        context,
        message: '첨부파일을 내려받지 못했습니다. 잠시 후 다시 시도해 주세요.',
        type: TheWeSnackBarType.error,
      );
    }
  }

  Future<void> _openPostDetail(Map<String, dynamic> post) async {
    final roomId = post['roomId']?.toString();
    if (roomId != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('board-room-$roomId', post['id'].toString());
      if (!mounted) return;
    }
    final attachments = BoardAttachmentInfo.listFrom(post['attachments']);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => TheWeModalSurface(
        maxWidth: 720,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TheWeModalHeader(
                title: post['title']?.toString() ?? '',
                onClose: () => Navigator.pop(dialogContext),
              ),
              Text(
                '${post['authorName'] ?? ''} · ${_formatCreatedAt(post['createdAt'])}',
                style: TheWeTextStyle.caption,
              ),
              const SizedBox(height: 18),
              SelectableText(
                post['content']?.toString() ?? '',
                style: TheWeTextStyle.body,
              ),
              if (attachments.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('첨부파일', style: TheWeTextStyle.subtitle),
                for (final attachment in attachments)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.attach_file),
                    title: Text(
                      attachment.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _openAttachment(attachment),
                    trailing: IconButton(
                      tooltip: '다운로드',
                      icon: const Icon(Icons.download_outlined),
                      onPressed: () => _downloadAttachment(attachment),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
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
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final room in rooms)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('방 · ${room['name']}'),
                              selected: selectedRoomId == room['id'].toString(),
                              onSelected: (_) async {
                                if (room['canAccess'] != true) {
                                  await _showRoomPermissionDialog(
                                    room['name']?.toString() ?? '자료공유 방',
                                  );
                                  return;
                                }
                                setState(() {
                                  selectedRoomId =
                                      selectedRoomId == room['id'].toString()
                                      ? null
                                      : room['id'].toString();
                                  selectedDepartment = '';
                                  onlyMyPosts = false;
                                });
                                await _load();
                              },
                            ),
                          ),
                        for (final department in ['', ...?state?.departments])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                department.isEmpty ? '전체게시판' : department,
                              ),
                              selected:
                                  selectedRoomId == null &&
                                  !onlyMyPosts &&
                                  selectedDepartment == department,
                              onSelected: (_) => setState(() {
                                selectedDepartment = department;
                                selectedRoomId = null;
                                onlyMyPosts = false;
                              }),
                            ),
                          ),
                        ChoiceChip(
                          key: const ValueKey('board-my-posts-filter'),
                          avatar: const Icon(Icons.person_outline, size: 18),
                          label: const Text('내 자료공유'),
                          selected: onlyMyPosts,
                          onSelected: (_) => setState(() {
                            onlyMyPosts = true;
                            selectedDepartment = '';
                            selectedRoomId = null;
                          }),
                        ),
                      ],
                    ),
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
                    Card(
                      color: TheWeColor.surfaceAlt,
                      child: InkWell(
                        onTap: () => _openPostDetail(post),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post['title']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TheWeTextStyle.subtitle,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${post['authorName'] ?? ''} · ${_formatCreatedAt(post['createdAt'])}',
                                style: TheWeTextStyle.caption,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                post['content']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TheWeTextStyle.body,
                              ),
                              const SizedBox(height: 8),
                              for (final attachment
                                  in BoardAttachmentInfo.listFrom(
                                    post['attachments'],
                                  ))
                                TextButton.icon(
                                  onPressed: () => _openAttachment(attachment),
                                  icon: const Icon(Icons.attach_file),
                                  label: Text(attachment.name),
                                ),
                              if (post['authorId'] == state?.currentUser?.id ||
                                  (state?.currentUser?.isAdmin == true ||
                                      state
                                              ?.currentUser
                                              ?.isSystemAdministrator ==
                                          true))
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: () => _edit(post),
                                      style: TextButton.styleFrom(
                                        foregroundColor: TheWeColor.blue300,
                                      ),
                                      child: const Text('수정'),
                                    ),
                                    TextButton(
                                      onPressed: () => _delete(post),
                                      style: TextButton.styleFrom(
                                        foregroundColor: TheWeColor.danger,
                                      ),
                                      child: const Text('삭제'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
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

/// 창이 닫히는 애니메이션까지 끝난 뒤에 입력 컨트롤러를 해제한다.
class _ControllerDisposer extends StatefulWidget {
  const _ControllerDisposer({required this.controllers, required this.child});

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<_ControllerDisposer> createState() => _ControllerDisposerState();
}

class _ControllerDisposerState extends State<_ControllerDisposer> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String _formatCreatedAt(Object? raw) {
  final parsed = DateTime.tryParse(raw?.toString() ?? '');
  if (parsed == null) return raw?.toString() ?? '';
  final value = parsed.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}.${two(value.month)}.${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}
