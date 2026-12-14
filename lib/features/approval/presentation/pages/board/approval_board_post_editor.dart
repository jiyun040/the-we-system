import 'package:desktop_drop/desktop_drop.dart';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:the_we_system/common/components/the_we_dropdown.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';

import 'approval_board_attachments.dart';

/// 게시글 작성·수정 창, [post]가 null이면 새 글
Future<void> showBoardPostEditor(
  BuildContext pageContext,
  WidgetRef ref, {
  Map<String, dynamic>? post,
  required String? selectedRoomId,
  required String selectedDepartment,
  required List<Map<String, dynamic>> Function() readRooms,
  required Future<void> Function() onSaved,
}) async {
  final state = ref.read(approvalDashboardControllerProvider).asData?.value;
  final title = TextEditingController(text: post?['title']?.toString() ?? '');
  final content = TextEditingController(
    text: post?['content']?.toString() ?? '',
  );
  // 게시판 선택값: null은 미선택, ''은 전체게시판, 'room:<id>'는 방, 그 외는 부서
  // 새 글은 보고 있던 방·부서가 없으면 비워 두고, 저장 시 글쓴이 부서로 보냄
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
        update(() => message = '첨부파일은 $boardAttachmentMaxCount개까지 등록할 수 있습니다.');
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
    context: pageContext,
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
                        ...readRooms().map((room) => 'room:${room['id']}'),
                      ],
                      labelText: '게시판',
                      hintText: '미선택 시 내 부서 게시판',
                      labelBuilder: (value) {
                        if (value.isEmpty) return '전체게시판';
                        if (value.startsWith('room:')) {
                          final id = value.substring(5);
                          return '방 · ${readRooms().firstWhere((room) => room['id'].toString() == id)['name']}';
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
                                  boardAttachmentChip(
                                    name: file.name,
                                    onPressed: () => openBoardAttachment(
                                      pageContext,
                                      ref,
                                      file,
                                    ),
                                    onDeleted: saving
                                        ? null
                                        : () => update(() {
                                            savedFiles.remove(file);
                                            removedFileIds.add(file.id);
                                          }),
                                  ),
                                for (final file in pendingFiles)
                                  boardAttachmentChip(
                                    name: file.name,
                                    onPressed: () => previewBoardPendingFile(
                                      pageContext,
                                      file,
                                    ),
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
                      // 게시판도 직원도 고르지 않았으면 글쓴이 부서로 보냄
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
                          final created = await dio.post<Map<String, dynamic>>(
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
                                  '$label ${formatBoardUploadPercent(sent, file.size)}',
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
                        await onSaved();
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

/// 창이 닫히는 애니메이션까지 끝난 뒤 입력 컨트롤러를 해제함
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
