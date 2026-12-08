import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/core/platform/foreground_refresh_timer.dart';

const _interval = Duration(seconds: 30);

Future<ForegroundRefreshTimer> _start(
  WidgetTester tester,
  void Function() onRefresh,
) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(const SizedBox.shrink());
  final timer = ForegroundRefreshTimer(
    interval: _interval,
    onRefresh: onRefresh,
  );
  return timer;
}

void _setState(WidgetTester tester, AppLifecycleState state) {
  tester.binding.handleAppLifecycleStateChanged(state);
}

void main() {
  testWidgets('화면이 보이는 동안 30초마다 갱신한다', (tester) async {
    var refreshes = 0;
    final timer = await _start(tester, () => refreshes++);

    await tester.pump(const Duration(seconds: 29));
    expect(refreshes, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(refreshes, 1);
    await tester.pump(_interval);
    expect(refreshes, 2);
    timer.dispose();
  });

  testWidgets('탭이 숨겨지면 갱신을 멈추고 돌아오면 즉시 한 번 갱신한다', (tester) async {
    var refreshes = 0;
    final timer = await _start(tester, () => refreshes++);

    _setState(tester, AppLifecycleState.inactive);
    _setState(tester, AppLifecycleState.hidden);
    await tester.pump(const Duration(minutes: 5));
    expect(refreshes, 0);

    _setState(tester, AppLifecycleState.inactive);
    expect(refreshes, 1);
    _setState(tester, AppLifecycleState.resumed);
    expect(refreshes, 1);

    await tester.pump(_interval);
    expect(refreshes, 2);
    timer.dispose();
  });

  testWidgets('잠깐 숨겼다 돌아오면 바로 갱신하지 않는다', (tester) async {
    var refreshes = 0;
    final timer = await _start(tester, () => refreshes++);

    _setState(tester, AppLifecycleState.inactive);
    _setState(tester, AppLifecycleState.hidden);
    await tester.pump(const Duration(seconds: 5));
    _setState(tester, AppLifecycleState.inactive);
    _setState(tester, AppLifecycleState.resumed);
    expect(refreshes, 0);

    await tester.pump(_interval);
    expect(refreshes, 1);
    timer.dispose();
  });

  testWidgets('창 포커스만 잃은 상태에서는 계속 갱신한다', (tester) async {
    var refreshes = 0;
    final timer = await _start(tester, () => refreshes++);

    _setState(tester, AppLifecycleState.inactive);
    await tester.pump(_interval);
    expect(refreshes, 1);
    timer.dispose();
  });
}
