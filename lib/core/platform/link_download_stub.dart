import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

/// Android는 시스템 다운로드 관리자에 맡기고, 그 밖의 기기는 임시 파일로 스트리밍한 뒤 저장
Future<void> startLinkDownload({
  required String url,
  required String name,
  required String mimeType,
}) async {
  if (Platform.isAndroid) {
    await FileSaver.instance.downloadLink(
      link: LinkDetails(link: url),
      name: name,
    );
    return;
  }
  final directory = await Directory.systemTemp.createTemp('the-we-download');
  final path = '${directory.path}/download';
  try {
    await Dio().download(url, path);
    final dot = name.lastIndexOf('.');
    await FileSaver.instance.saveFile(
      name: dot > 0 ? name.substring(0, dot) : name,
      filePath: path,
      fileExtension: dot > 0 ? name.substring(dot + 1) : 'bin',
      mimeType: MimeType.custom,
      customMimeType: mimeType,
    );
  } finally {
    await directory.delete(recursive: true);
  }
}
