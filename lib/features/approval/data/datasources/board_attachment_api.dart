import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:the_we_system/core/network/api_exception.dart';

const boardAttachmentMaxCount = 10;
const boardAttachmentMaxBytes = 1024 * 1024 * 1024;
const _transferTimeout = Duration(minutes: 10);
const _chunkTimeout = Duration(minutes: 5);
const _chunkRetries = 3;

class BoardAttachmentInfo {
  const BoardAttachmentInfo({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.size,
  });

  factory BoardAttachmentInfo.fromJson(Map<String, dynamic> json) =>
      BoardAttachmentInfo(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '첨부파일',
        mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
        size: (json['size'] as num?)?.toInt() ?? 0,
      );

  static List<BoardAttachmentInfo> listFrom(Object? raw) =>
      (raw as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                BoardAttachmentInfo.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.id.isNotEmpty)
          .toList();

  final String id;
  final String name;
  final String mimeType;
  final int size;
}

class BoardPendingFile {
  const BoardPendingFile({
    required this.name,
    required this.mimeType,
    required this.size,
    required this.file,
  });

  final String name;
  final String mimeType;
  final int size;
  final XFile file;

  Future<Uint8List> readRange(int start, int end) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(start, end)) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}

class BoardAttachmentApi {
  const BoardAttachmentApi(this._dio);
  final Dio _dio;

  Future<BoardAttachmentInfo> upload(
    String postId,
    BoardPendingFile file, {
    void Function(int sent)? onProgress,
  }) async {
    String? uploadId;
    try {
      final started = await _dio.post<Map<String, dynamic>>(
        '/board/posts/$postId/uploads',
        data: {'name': file.name, 'mimeType': file.mimeType, 'size': file.size},
      );
      uploadId = started.data?['uploadId']?.toString();
      final chunkSize = (started.data?['chunkSize'] as num?)?.toInt() ?? 0;
      if (uploadId == null || chunkSize <= 0) {
        throw const ApiException('첨부파일 업로드를 시작하지 못했습니다.');
      }
      var offset = 0;
      while (offset < file.size) {
        final end = offset + chunkSize < file.size
            ? offset + chunkSize
            : file.size;
        offset = await _sendChunk(
          uploadId,
          offset,
          await file.readRange(offset, end),
        );
        onProgress?.call(offset);
      }
      final completed = await _dio.post<Map<String, dynamic>>(
        '/board/uploads/$uploadId/complete',
      );
      return BoardAttachmentInfo.fromJson(completed.data ?? const {});
    } on DioException catch (error) {
      await _cancel(uploadId);
      throw ApiException.fromDio(error);
    } on ApiException {
      await _cancel(uploadId);
      rethrow;
    }
  }

  Future<int> _sendChunk(String uploadId, int offset, Uint8List bytes) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await _dio.put<Map<String, dynamic>>(
          '/board/uploads/$uploadId',
          queryParameters: {'offset': offset},
          data: bytes,
          options: Options(
            contentType: 'application/octet-stream',
            headers: {Headers.contentLengthHeader: bytes.length},
            receiveTimeout: _chunkTimeout,
          ),
        );
        final received = response.data?['received'];
        if (received is! num) {
          throw const ApiException('첨부파일 업로드 상태를 확인하지 못했습니다.');
        }
        return received.toInt();
      } on DioException catch (error) {
        final data = error.response?.data;
        // 서버가 받은 위치가 다르면 그 위치부터 이어서 보낸다.
        if (error.response?.statusCode == 409 &&
            data is Map &&
            data['received'] is num) {
          return (data['received'] as num).toInt();
        }
        if (error.response != null || attempt >= _chunkRetries) rethrow;
      }
    }
  }

  Future<void> _cancel(String? uploadId) async {
    if (uploadId == null) return;
    try {
      await _dio.delete<void>('/board/uploads/$uploadId');
    } on DioException {
      // 정리하지 못한 조각은 서버가 하루 뒤 지운다.
    }
  }

  Future<String> downloadLink(String attachmentId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/board/attachments/$attachmentId/download-link',
      );
      final path = response.data?['url']?.toString();
      if (path == null || path.isEmpty) {
        throw const ApiException('다운로드 주소를 받지 못했습니다.');
      }
      return '${_dio.options.baseUrl}$path';
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Uint8List> download(String attachmentId) async {
    try {
      final response = await _dio.get<List<int>>(
        '/board/attachments/$attachmentId',
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: _transferTimeout,
        ),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> delete(String attachmentId) async {
    try {
      await _dio.delete<void>('/board/attachments/$attachmentId');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
