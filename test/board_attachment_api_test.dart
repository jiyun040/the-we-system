import 'dart:typed_data';

import 'package:dio/dio.dart';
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

  test('제한은 파일 10개, 각 100MB다', () {
    expect(boardAttachmentMaxCount, 10);
    expect(boardAttachmentMaxBytes, 100 * 1024 * 1024);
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

  test('업로드는 파일을 multipart로 한 개씩 보내고 긴 대기 시간을 쓴다', () async {
    final dio = fakeDio((options, handler) {
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 201,
          data: {
            'id': '3',
            'name': '도면.png',
            'mimeType': 'image/png',
            'size': 4,
          },
        ),
      );
    });

    final uploaded = await BoardAttachmentApi(dio).upload(
      '12',
      BoardPendingFile(
        name: '도면.png',
        mimeType: 'image/png',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      ),
    );

    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/board/posts/12/attachments');
    expect(request.receiveTimeout, const Duration(minutes: 10));
    final form = request.data as FormData;
    expect(form.files.single.key, 'file');
    expect(form.files.single.value.filename, '도면.png');
    expect(form.files.single.value.length, 4);
    expect(Map.fromEntries(form.fields), {
      'name': '도면.png',
      'mimeType': 'image/png',
    });
    expect(uploaded.id, '3');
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

  test('서버 오류는 한국어 메시지를 가진 ApiException으로 바꾼다', () async {
    final dio = fakeDio((options, handler) {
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
    });

    await expectLater(
      BoardAttachmentApi(dio).upload(
        '12',
        BoardPendingFile(
          name: 'a.txt',
          mimeType: 'text/plain',
          bytes: Uint8List.fromList([1]),
        ),
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          '첨부파일은 10개까지 등록할 수 있습니다.',
        ),
      ),
    );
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
