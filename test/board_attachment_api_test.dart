import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/features/approval/data/datasources/board_attachment_api.dart';

void main() {
  late List<RequestOptions> requests;

  Dio fakeDio(void Function(RequestOptions, RequestInterceptorHandler) reply) {
    requests = [];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          reply(options, handler);
        },
      ),
    );
    return dio;
  }

  test('제한은 파일 10개, 각 1GB다', () {
    expect(boardAttachmentMaxCount, 10);
    expect(boardAttachmentMaxBytes, 1024 * 1024 * 1024);
  });

  test('목록의 첨부는 파일 내용 없이 id·이름·크기만 읽고 id 없는 항목은 버린다', () {
    final items = BoardAttachmentInfo.listFrom([
      {'id': 7, 'name': '견적서.pdf', 'mimeType': 'application/pdf', 'size': 9},
      {'name': '이전형식.txt', 'base64Data': 'aGVsbG8='},
      '잘못된 항목',
    ]);

    expect(items, hasLength(1));
    expect(items.single.id, '7');
    expect(items.single.name, '견적서.pdf');
    expect(items.single.size, 9);
  });

  BoardPendingFile pending(List<int> bytes, {String name = '도면.zip'}) =>
      BoardPendingFile(
        name: name,
        mimeType: 'application/zip',
        size: bytes.length,
        file: XFile.fromData(Uint8List.fromList(bytes), name: name),
      );

  // 업로드 세션을 흉내 내는 가짜 서버. 받은 바이트를 순서대로 모은다.
  Dio fakeUploadServer({
    required List<int> received,
    int chunkSize = 4,
    bool Function(RequestOptions options)? dropConnection,
    bool failComplete = false,
  }) => fakeDio((options, handler) {
    Response<dynamic> ok(Object data, [int status = 200]) =>
        Response(requestOptions: options, statusCode: status, data: data);
    if (options.method == 'POST' && options.path == '/board/posts/12/uploads') {
      handler.resolve(
        ok({'uploadId': 'u1', 'received': 0, 'chunkSize': chunkSize}, 201),
      );
    } else if (options.method == 'PUT' && options.path == '/board/uploads/u1') {
      if (dropConnection?.call(options) ?? false) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        );
        return;
      }
      final offset = options.queryParameters['offset'] as int;
      final bytes = options.data as Uint8List;
      if (offset == received.length) received.addAll(bytes);
      handler.resolve(ok({'received': received.length}));
    } else if (options.path == '/board/uploads/u1/complete') {
      if (failComplete) {
        handler.reject(
          DioException(
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: 400,
              data: {
                'error': {
                  'code': 'invalid',
                  'message': '첨부파일은 10개까지 등록할 수 있습니다.',
                },
              },
            ),
          ),
        );
        return;
      }
      handler.resolve(
        ok({
          'id': '3',
          'name': '도면.zip',
          'mimeType': 'application/zip',
          'size': received.length,
        }, 201),
      );
    } else if (options.method == 'DELETE' &&
        options.path == '/board/uploads/u1') {
      handler.resolve(ok({}, 204));
    } else {
      handler.reject(DioException(requestOptions: options));
    }
  });

  test('업로드는 파일을 조각으로 나눠 순서대로 보내고 진행률을 알린다', () async {
    final received = <int>[];
    final progress = <int>[];
    final dio = fakeUploadServer(received: received);

    final uploaded = await BoardAttachmentApi(dio).upload(
      '12',
      pending(List.generate(10, (index) => index)),
      onProgress: progress.add,
    );

    expect(received, List.generate(10, (index) => index));
    expect(progress, [4, 8, 10]);
    expect(uploaded.id, '3');
    expect(uploaded.size, 10);

    final start = requests.first;
    expect(start.data, {
      'name': '도면.zip',
      'mimeType': 'application/zip',
      'size': 10,
    });
    final chunks = requests.where((request) => request.method == 'PUT');
    expect(chunks.map((request) => request.queryParameters['offset']), [
      0,
      4,
      8,
    ]);
    expect(chunks.map((request) => request.contentType).toSet(), {
      'application/octet-stream',
    });
    expect(chunks.first.receiveTimeout, const Duration(minutes: 5));
    expect(requests.last.path, '/board/uploads/u1/complete');
  });

  test('조각 전송 중 연결이 끊기면 같은 조각을 다시 보낸다', () async {
    final received = <int>[];
    var dropped = false;
    final dio = fakeUploadServer(
      received: received,
      dropConnection: (options) {
        if (!dropped && options.queryParameters['offset'] == 4) {
          dropped = true;
          return true;
        }
        return false;
      },
    );

    await BoardAttachmentApi(
      dio,
    ).upload('12', pending(List.generate(10, (index) => index)));

    expect(received, List.generate(10, (index) => index));
    final offsets = requests
        .where((request) => request.method == 'PUT')
        .map((request) => request.queryParameters['offset']);
    expect(offsets, [0, 4, 4, 8]);
  });

  test('업로드가 실패하면 업로드 세션을 지우고 서버 메시지를 알린다', () async {
    final dio = fakeUploadServer(received: <int>[], failComplete: true);

    await expectLater(
      BoardAttachmentApi(dio).upload('12', pending([1, 2, 3])),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          '첨부파일은 10개까지 등록할 수 있습니다.',
        ),
      ),
    );
    expect(requests.last.method, 'DELETE');
    expect(requests.last.path, '/board/uploads/u1');
  });

  test('다운로드 주소는 API 주소를 붙인 절대 주소로 돌려준다', () async {
    final dio = fakeDio((options, handler) {
      handler.resolve(
        Response(
          requestOptions: options,
          data: {
            'url': '/board/attachments/3/file?token=abc',
            'expiresIn': 300,
          },
        ),
      );
    })..options.baseUrl = 'https://erp.example.com/api/v1';

    final url = await BoardAttachmentApi(dio).downloadLink('3');

    expect(requests.single.method, 'POST');
    expect(requests.single.path, '/board/attachments/3/download-link');
    expect(
      url,
      'https://erp.example.com/api/v1/board/attachments/3/file?token=abc',
    );
  });

  test('다운로드는 해당 첨부만 바이트로 받는다', () async {
    final dio = fakeDio((options, handler) {
      handler.resolve(
        Response<List<int>>(requestOptions: options, data: [104, 105]),
      );
    });

    final bytes = await BoardAttachmentApi(dio).download('3');

    expect(requests.single.path, '/board/attachments/3');
    expect(requests.single.responseType, ResponseType.bytes);
    expect(requests.single.receiveTimeout, const Duration(minutes: 10));
    expect(bytes, [104, 105]);
  });

  test('삭제는 첨부 id로 요청한다', () async {
    final dio = fakeDio((options, handler) {
      handler.resolve(Response(requestOptions: options, statusCode: 204));
    });

    await BoardAttachmentApi(dio).delete('5');

    expect(requests.single.method, 'DELETE');
    expect(requests.single.path, '/board/attachments/5');
  });
}
