import 'package:dateish_app/app_bootstrap.dart';
import 'package:dateish_app/data/models/user_models.dart';
import 'package:dateish_app/main.dart';
import 'package:dateish_app/modules/auth/auth_controller.dart';
import 'package:dateish_app/routes/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _session = SessionUser(
  id: 49,
  username: 'Bikesh',
  fullName: 'Bikesh Thakur',
  email: 'user2@gmail.com',
  gender: 'Male',
  dob: '2000-01-01',
  image: '',
  isProfileViewNotify: true,
  isOnlineStatusVisible: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('settings page renders its rows without GetX errors', (
    tester,
  ) async {
    await bootstrapDependencies();
    Get.find<AuthController>().user.value = _session;

    await tester.pumpWidget(const DateishApp());
    await tester.pumpAndSettle();

    Get.toNamed(AppRoutes.settings);
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Bikesh Thakur'), findsWidgets);
    expect(find.text('user2@gmail.com'), findsWidgets);
    expect(find.text('Profile view notifications'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
