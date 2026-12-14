import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// 화면에는 안내 문구만 보여주고 넘긴 예외의 원인을 남김
///
/// 결재·휴가 내용이 섞일 수 있어 디버그 빌드에서만 기록함
void logSwallowedError(Object cause, StackTrace stackTrace) {
  if (!kDebugMode) return;
  developer.log('처리한 예외', name: 'the_we', error: cause, stackTrace: stackTrace);
}
