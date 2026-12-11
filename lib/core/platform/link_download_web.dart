import 'package:file_saver/file_saver.dart';

/// 브라우저에 주소를 넘겨 앱 메모리를 거치지 않고 내려받게
Future<void> startLinkDownload({
  required String url,
  required String name,
  required String mimeType,
}) async {
  await FileSaver.instance.downloadLink(
    link: LinkDetails(link: url),
    name: name,
  );
}
