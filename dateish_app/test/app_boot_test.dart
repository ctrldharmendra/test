import 'package:dateish_app/app_bootstrap.dart';
import 'package:dateish_app/core/preferences/app_preferences.dart';
import 'package:dateish_app/main.dart';
import 'package:dateish_app/routes/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the first-launch intro, then lands on the login screen', (
    tester,
  ) async {
    await bootstrapDependencies();

    await tester.pumpWidget(const DateishApp());
    await tester.pumpAndSettle();

    // First launch: the two intro screens come before anything else.
    expect(find.text('What is Dateish about?'), findsWidgets);
    expect(find.text('Next'), findsWidgets);

    // Skipping is enough to remember that the intro was seen.
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsWidgets);
    expect(find.text('Continue with Google'), findsWidgets);
    expect(Get.find<AppPreferences>().onboardingSeen.value, isTrue);

    // Signup is reachable and its shared controller is registered.
    Get.toNamed(AppRoutes.signup);
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsWidgets);
    expect(find.text('Continue with Google'), findsWidgets);
  });
}
