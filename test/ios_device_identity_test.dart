import 'package:flutter_test/flutter_test.dart';
import 'package:tvallstream/ios_device_identity.dart';

void main() {
  final seed = List.filled(32, '13').join();
  final otherSeed = List.filled(32, '42').join();
  String? stored;
  bool marked = false;
  bool session = false;
  int writes = 0;
  bool readFailure = false;
  bool ignoreWrite = false;

  IosDeviceIdentity instance({String? newSeed}) => IosDeviceIdentity(
        readSeed: () async {
          if (readFailure) throw StateError('Keychain unavailable');
          return stored;
        },
        writeSeed: (value) async {
          writes++;
          if (!ignoreWrite) stored = value;
        },
        hasPriorIdentity: () async => marked || session,
        markIdentity: () async { marked = true; },
        generateSeed: () => newSeed ?? seed,
      );

  setUp(() {
    stored = null;
    marked = false;
    session = false;
    writes = 0;
    readFailure = false;
    ignoreWrite = false;
  });

  test('first launch persists six pairs; reopening uses same seed', () async {
    final first = await instance().getMac();
    expect(first, matches(r'^[0-9a-f]{2}(:[0-9a-f]{2}){5}$'));
    expect(await instance(newSeed: otherSeed).getMac(), first);
    expect(writes, 1);
    expect(marked, true);
  });

  test('concurrent reads cannot allocate two identities', () async {
    final identity = instance();
    final values = await Future.wait([identity.getMac(), identity.getMac()]);
    expect(values.first, isNotNull);
    expect(values.first, values.last);
    expect(writes, 1);
  });

  test('failed read never creates a new identity', () async {
    readFailure = true;
    expect(await instance().getMac(), isNull);
    expect(writes, 0);
  });

  test('missing seed with prior marker or session requires recovery', () async {
    marked = true;
    expect(await instance().getMac(), isNull);
    marked = false;
    session = true;
    expect(await instance().getMac(), isNull);
    expect(writes, 0);
  });

  test('malformed Keychain value is not replaced', () async {
    stored = '';
    expect(await instance().getMac(), isNull);
    expect(writes, 0);
  });

  test('requires readback before publishing MAC', () async {
    ignoreWrite = true;
    expect(await instance().getMac(), isNull);
    expect(marked, false);
  });

  test('independent seeds produce different IDs in this test vector', () async {
    final first = await instance().getMac();
    stored = null;
    marked = false;
    final second = await instance(newSeed: otherSeed).getMac();
    expect(first, isNotNull);
    expect(second, isNotNull);
    expect(first, isNot(second));
  });
}
