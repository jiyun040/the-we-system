import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:the_we_system/core/network/api_exception.dart';

const boardAttachmentMaxCount = 10;
const boardAttachmentMaxBytes = 100 * 1024 * 1024;
const _transferTimeout = Duration(minutes: 10);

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
    required this.bytes,
  });

  final String name;
  final String mimeType;
  final Uint8List bytes;
}

DioMediaType? _mediaType(String mimeType) {
  try {
    return DioMediaType.parse(mimeType);
  } on FormatException {
    return null;
  }
}

class BoardAttachmentApi {
  const BoardAttachmentApi(this._dio);
  final Dio _dio;

  Future<BoardAttachmentInfo> upload(
    String postId,
    BoardPendingFile file,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/board/posts/$postId/attachments',
        data: FormData.fromMap({
          'name': file.name,
          'mimeType': file.mimeType,
          'file': MultipartFile.fromBytes(
            file.bytes,
            filename: file.name,
            contentType: _mediaType(file.mimeType),
          ),
        }),
        options: Options(receiveTimeout: _transferTimeout),
      );
      return BoardAttachmentInfo.fromJson(response.data ?? const {});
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
