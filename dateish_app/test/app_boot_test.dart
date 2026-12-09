import 'package:dateish_app/app_bootstrap.dart';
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

  testWidgets('boots the app and lands on the login screen', (tester) async {
    await bootstrapDependencies();

    await tester.pumpWidget(const DateishApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsWidgets);
    expect(find.text('Email address'), findsWidgets);
    expect(find.text('Continue with Google'), findsWidgets);

    // Signup is reachable and its shared controller is registered.
    Get.toNamed(AppRoutes.signup);
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsWidgets);
    expect(find.text('Continue with Google'), findsWidgets);
  });
}
