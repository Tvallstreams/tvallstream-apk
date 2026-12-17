import 'package:flutter_test/flutter_test.dart';
import '../lib/playback/recovery_policy.dart';

void main() {
  test('Recovery keeps retrying with capped delay', () {
    final delays = List.generate(
      8,
      (i) => RecoveryPolicy.retryDelay(i).inSeconds,
    );

    expect(delays, [1, 3, 5, 15, 30, 60, 60, 60]);
    expect(RecoveryPolicy.retryDelay(10000).inSeconds, 60);
  });
}