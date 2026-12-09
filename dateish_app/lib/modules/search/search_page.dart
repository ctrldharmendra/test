import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../routes/app_routes.dart';
import 'search_controller.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ensurePut<PeopleSearchController>(
      () => PeopleSearchController(
        Get.find<DiscoverRepository>(),
        Get.find<SearchHistoryRepository>(),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Text(
                    'Search',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  Obx(
                    () => controller.historyEntries.isEmpty
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: controller.clearHistory,
                            child: const Text(
                              'Clear history',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: controller.queryController,
                onChanged: controller.onQueryChanged,
                onSubmitted: controller.commit,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Search people by name or @username',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.32),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  suffixIcon: Obx(
                    () => controller.query.value.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: controller.clearQuery,
                          ),
                  ),
                  filled: true,
                  fillColor: AppColors.card,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Obx(() {
                if (controller.query.value.trim().length < 2) {
                  return _HistoryView(controller: controller);
                }
                if (controller.searching.value) {
                  return const SearchSkeleton();
                }
                if (controller.error.value.isNotEmpty) {
                  return ErrorState(message: controller.error.value);
                }
                if (controller.results.isEmpty) {
                  return const EmptyState(
                    icon: Icons.person_search,
                    title: 'No people found',
                    description: 'Try a different name or username.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: controller.results.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border(0.05),
                    indent: 74,
                  ),
                  itemBuilder: (_, index) {
                    final user = controller.results[index];
                    return _PersonTile(user: user);
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView({required this.controller});

  final PeopleSearchController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.historyEntries.isEmpty) {
        return const EmptyState(
          icon: Icons.search,
          title: 'Find people',
          description: 'Search by full name or username to find matches.',
        );
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          Text(
            'RECENT SEARCHES',
            style: TextStyle(
              fontSize: 9,
              letterSpacing: 1.3,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ),
          const SizedBox(height: 8),
          ...controller.historyEntries.map(
            (entry) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                Icons.history,
                size: 18,
                color: Colors.white.withValues(alpha: 0.35),
              ),
              title: Text(
                entry.data,
                style: const TextStyle(fontSize: 12.5),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 15),
                onPressed: () => controller.removeHistory(entry.id),
              ),
              onTap: () => controller.useHistory(entry),
            ),
          ),
        ],
      );
    });
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.user});

  final SearchUser user;

  @override
  Widget build(BuildContext context) {
    final online =
        Get.find<SocketService>().onlineUserIds.contains(user.id) || user.isOnline;

    return InkWell(
      onTap: () => Get.toNamed(
        AppRoutes.userProfile,
        arguments: {'username': user.username, 'source': 'search'},
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Avatar(
              imageUrl: user.image,
              size: 44,
              name: user.fullName.isEmpty ? user.username : user.fullName,
              online: online,
              showOnlineDot: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName.isEmpty ? user.username : user.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${user.username}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: Colors.white.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }
}
