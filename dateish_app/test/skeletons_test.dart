import 'package:dateish_app/core/widgets/skeletons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final views = <String, Widget>{
    'explore': const ExploreSkeleton(),
    'feed': const FeedSkeleton(),
    'chats': const ChatsSkeleton(),
    'notifications': const NotificationsSkeleton(),
    'search': const SearchSkeleton(),
    'profile': const ProfileSkeleton(),
    'userProfile': const UserProfileSkeleton(),
    'postDetail': const PostDetailSkeleton(),
    'chat': const ChatSkeleton(),
  };

  for (final entry in views.entries) {
    testWidgets('${entry.key} skeleton lays out', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: entry.value),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(Shimmer), findsWidgets);
    });
  }
}
