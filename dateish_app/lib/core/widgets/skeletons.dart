import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Wraps a skeleton layout and sweeps a highlight across it, so every page
/// shows the same loading language instead of a bare spinner.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.05),
              Colors.white.withValues(alpha: 0.13),
              Colors.white.withValues(alpha: 0.05),
            ],
            stops: const [0.15, 0.5, 0.85],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            transform: _SlideGradient(_controller.value),
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress);

  final double progress;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
  }
}

/// Rounded grey block used to stand in for text, images and avatars.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius = 6,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SkeletonBox(width: size, height: size, radius: size / 2);
  }
}

class SkeletonLine extends StatelessWidget {
  const SkeletonLine({
    super.key,
    this.width,
    this.height = 10,
    this.radius = 5,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SkeletonBox(width: width, height: height, radius: radius);
  }
}

/// Header avatar + name + timestamp, shared by the list-style screens.
class _ListRowSkeleton extends StatelessWidget {
  const _ListRowSkeleton({this.avatar = 46});

  final double avatar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonCircle(size: avatar),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    SkeletonLine(width: 118, height: 11),
                    Spacer(),
                    SkeletonLine(width: 32, height: 8),
                  ],
                ),
                const SizedBox(height: 9),
                FractionallySizedBox(
                  widthFactor: 0.72,
                  child: const SkeletonLine(height: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Home / explore deck placeholder.
class ExploreSkeleton extends StatelessWidget {
  const ExploreSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(
          children: [
            Row(
              children: const [
                SkeletonLine(width: 92, height: 14),
                Spacer(),
                SkeletonCircle(size: 30),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: const [
                SkeletonCircle(size: 52),
                SkeletonCircle(size: 62),
                SkeletonCircle(size: 52),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Feed placeholder: header, photo, action bar.
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key, this.items = 2});

  final int items;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8),
        itemCount: items,
        itemBuilder: (_, _) => Container(
          margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border(0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SkeletonCircle(size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonLine(width: 110, height: 11),
                        SizedBox(height: 7),
                        SkeletonLine(width: 70, height: 8),
                      ],
                    ),
                  ),
                  const SkeletonDot(),
                ],
              ),
              const SizedBox(height: 13),
              SkeletonBox(height: 210, radius: 14),
              const SizedBox(height: 13),
              Row(
                children: const [
                  SkeletonBox(width: 52, height: 14, radius: 7),
                  SizedBox(width: 16),
                  SkeletonBox(width: 52, height: 14, radius: 7),
                  SizedBox(width: 16),
                  SkeletonBox(width: 52, height: 14, radius: 7),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SkeletonDot extends StatelessWidget {
  const SkeletonDot({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SkeletonCircle(size: size);
  }
}

/// Conversation list placeholder.
class ChatsSkeleton extends StatelessWidget {
  const ChatsSkeleton({super.key, this.rows = 8});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rows,
        itemBuilder: (_, _) => const _ListRowSkeleton(avatar: 48),
      ),
    );
  }
}

/// Notifications list placeholder.
class NotificationsSkeleton extends StatelessWidget {
  const NotificationsSkeleton({super.key, this.rows = 8});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rows,
        itemBuilder: (_, _) => const _ListRowSkeleton(avatar: 42),
      ),
    );
  }
}

/// Search results placeholder (people rows, no media).
class SearchSkeleton extends StatelessWidget {
  const SearchSkeleton({super.key, this.rows = 6});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rows,
        itemBuilder: (_, _) => const _ListRowSkeleton(avatar: 44),
      ),
    );
  }
}

/// Own profile placeholder: header, stats and a 3-wide post grid.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonCircle(size: 84),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    SkeletonLine(width: 120, height: 13),
                    SizedBox(height: 9),
                    SkeletonLine(width: 90, height: 9),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: SkeletonBox(height: 44, radius: 12)),
                        SizedBox(width: 8),
                        Expanded(child: SkeletonBox(height: 44, radius: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              SkeletonLine(width: 64, height: 10),
              SkeletonLine(width: 64, height: 10),
              SkeletonLine(width: 64, height: 10),
            ],
          ),
          const SizedBox(height: 20),
          _PhotoGridSkeleton(),
        ],
      ),
    );
  }
}

/// Someone else's profile placeholder (header + like/message buttons + grid).
class UserProfileSkeleton extends StatelessWidget {
  const UserProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
        children: [
          Center(child: const SkeletonCircle(size: 92)),
          const SizedBox(height: 14),
          Center(child: const SkeletonLine(width: 130, height: 13)),
          const SizedBox(height: 8),
          Center(child: const SkeletonLine(width: 80, height: 9)),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(child: SkeletonBox(height: 42, radius: 12)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 42, radius: 12)),
            ],
          ),
          const SizedBox(height: 22),
          _PhotoGridSkeleton(),
        ],
      ),
    );
  }
}

class _PhotoGridSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 9,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 3,
        mainAxisSpacing: 3,
      ),
      itemBuilder: (_, _) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

/// Single post screen placeholder: big photo first, then caption/actions.
class PostDetailSkeleton extends StatelessWidget {
  const PostDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Column(
        children: [
          const SkeletonBox(height: 320, radius: 0),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    SkeletonCircle(size: 40),
                    SizedBox(width: 10),
                    SkeletonLine(width: 120, height: 11),
                  ],
                ),
                const SizedBox(height: 20),
                const SkeletonLine(height: 10),
                const SizedBox(height: 8),
                const SkeletonLine(width: 210, height: 10),
                const SizedBox(height: 22),
                Row(
                  children: const [
                    SkeletonBox(width: 74, height: 16, radius: 8),
                    SizedBox(width: 16),
                    SkeletonBox(width: 74, height: 16, radius: 8),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chat room placeholder: alternating bubbles.
class ChatSkeleton extends StatelessWidget {
  const ChatSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bubble({required bool mine, double width = 190, double height = 40}) {
      return Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          child: SkeletonBox(width: width, height: height, radius: 16),
        ),
      );
    }

    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 16),
        children: [
          bubble(mine: false, width: 150, height: 36),
          bubble(mine: true, width: 220, height: 46),
          bubble(mine: false, width: 120, height: 30),
          bubble(mine: true, width: 170, height: 40),
          bubble(mine: false, width: 200, height: 44),
          bubble(mine: true, width: 140, height: 34),
        ],
      ),
    );
  }
}
