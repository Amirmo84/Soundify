import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon.dart';

/// Library tab: playlists + favorites (filled in Step 7).
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('کتابخانه'),
          bottom: const TabBar(
            tabs: [Tab(text: 'پلی‌لیست‌ها'), Tab(text: 'علاقه‌مندی‌ها')],
          ),
        ),
        body: const TabBarView(
          children: [
            ComingSoon(
              icon: Icons.queue_music_rounded,
              message: 'پلی‌لیست‌های شما به‌زودی اینجا نمایش داده می‌شوند.',
            ),
            ComingSoon(
              icon: Icons.favorite_border_rounded,
              message: 'آهنگ‌های مورد علاقه شما به‌زودی اینجا نمایش داده می‌شوند.',
            ),
          ],
        ),
      ),
    );
  }
}
