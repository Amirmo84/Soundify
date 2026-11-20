import 'package:flutter/material.dart';

import '../favorites/favorites_tab.dart';
import '../playlists/playlists_tab.dart';

/// Library tab: playlists + favorites.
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
            PlaylistsTab(),
            FavoritesTab(),
          ],
        ),
      ),
    );
  }
}
