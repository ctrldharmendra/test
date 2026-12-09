import 'package:flutter_test/flutter_test.dart';

import 'package:dateish_app/core/config/app_config.dart';

void main() {
  test('app config exposes the Dateish defaults', () {
    expect(AppConfig.appName, 'Dateish');
    expect(AppConfig.baseUrl, isNotEmpty);
    expect(AppConfig.socketPath, '/api/socket_io');
  });
}
