import 'package:dateish_app/app_bootstrap.dart';
import 'package:dateish_app/core/realtime/socket_service.dart';
import 'package:dateish_app/data/models/chat_models.dart';
import 'package:dateish_app/data/models/user_models.dart';
import 'package:dateish_app/main.dart';
import 'package:dateish_app/modules/auth/auth_controller.dart';
import 'package:dateish_app/modules/chats/chat_window_controller.dart';
import 'package:dateish_app/routes/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _boot(WidgetTester tester) async {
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
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('swiping a bubble replies to that exact message', (tester) async {
    await _boot(tester);

    Get.toNamed(
      AppRoutes.chatRoom,
      arguments: {
        'conversationId': 7,
        'userId': 2,
        'username': 'ana',
        'fullName': 'Ana',
        'image': '',
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final controller = Get.find<ChatWindowController>(tag: 'chat-7');
    controller.messages.assignAll([
      Message(
        id: 11,
        senderId: 2,
        type: 'text',
        content: 'original message body',
        createdAt: DateTime.now().toIso8601String(),
      ),
      Message(
        id: 12,
        senderId: 1,
        type: 'text',
        content: 'my reply body',
        createdAt: DateTime.now().toIso8601String(),
        replyTo: const ReplyPreview(
          id: 11,
          senderId: 2,
          type: 'text',
          content: 'original message body',
          imageUrl: null,
          isDeleted: false,
        ),
      ),
    ]);
    await tester.pump();

    // Swipe the original bubble sideways: that should start a reply to id 11.
    await tester.drag(
      find.text('original message body').first,
      const Offset(80, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(controller.replyTo.value?.id, 11);
  });

  testWidgets('opening the alerts tab clears the badge', (tester) async {
    await _boot(tester);

    Get.offAllNamed(AppRoutes.home);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Home is titled Dateish, not Discover.
    expect(find.text('Dateish'), findsOneWidget);
    expect(find.text('Discover'), findsNothing);

    final socket = Get.find<SocketService>();
    socket.unseenNotifications.value = 3;
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Alerts'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(socket.unseenNotifications.value, 0);
    expect(tester.takeException(), isNull);
  });
}
