import 'package:dateish_app/app_bootstrap.dart';
import 'package:dateish_app/data/models/user_models.dart';
import 'package:dateish_app/main.dart';
import 'package:dateish_app/modules/auth/auth_controller.dart';
import 'package:dateish_app/modules/chats/chat_window_page.dart';
import 'package:dateish_app/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('chat room renders its composer and message list', (tester) async {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
    await bootstrapDependencies();

    Get.find<AuthController>().user.value = const SessionUser(
      id: 1,
      username: 'me',
      fullName: 'Me Myself',
      email: 'me@example.com',
      gender: 'male',
      dob: null,
      image: '',
      isProfileViewNotify: true,
      isOnlineStatusVisible: true,
    );

    await tester.pumpWidget(const DateishApp());
    await tester.pump();

    Get.toNamed(
      AppRoutes.chatRoom,
      arguments: {
        'conversationId': 5,
        'userId': 2,
        'username': 'ana',
        'fullName': 'Ana',
        'image': '',
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(ChatWindowPage), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Ana'), findsWidgets);
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });
}
