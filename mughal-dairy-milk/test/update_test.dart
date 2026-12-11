import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/update.dart';

void main() {
  test('manifest parse + newer version', () {
    final info = UpdateInfo.fromJson({
      'versionCode': kAppVersionCode + 1,
      'versionName': 'next',
      'url': 'https://example.com/app.apk',
      'notes': 'Naya version',
    });
    expect(info, isNotNull);
    expect(info!.isNewer, isTrue);
    expect(info.isForced, isFalse);
  });

  test('same version newer nahi, ghalat url reject', () {
    final same = UpdateInfo.fromJson({
      'versionCode': kAppVersionCode,
      'versionName': kAppVersionName,
      'url': 'https://example.com/app.apk',
    });
    expect(same!.isNewer, isFalse);
    expect(
      UpdateInfo.fromJson({'versionCode': 9, 'url': 'http://x.com/a.apk'}),
      isNull,
    );
    expect(UpdateInfo.fromJson('junk'), isNull);
  });

  test('minVersionCode se force', () {
    final info = UpdateInfo.fromJson({
      'versionCode': kAppVersionCode,
      'versionName': '1.0.0',
      'url': 'https://example.com/app.apk',
      'minVersionCode': kAppVersionCode + 1,
    });
    expect(info!.isForced, isTrue);
    expect(info.isNewer, isTrue);
  });
}
