import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../shared/widgets/app_message.dart';
import '../player/mini_player.dart';
import '../player/player_controller.dart';

/// Main app frame: the current tab, the mini player (while something is
/// playing) and the bottom navigation bar. Each tab keeps its own
/// navigation stack and scroll position (StatefulShellRoute.indexedStack).
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A track that fails while a queue plays (e.g. connection lost).
    ref.listen(playerFailuresProvider, (_, next) {
      if (next case AsyncData(:final value)) {
        showAppMessage(context, value.message, type: MessageType.error);
      }
    });

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MiniPlayer(onOpen: () => context.push(Routes.player)),
          NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            // Tapping the current tab again returns it to its first page.
            onDestinationSelected: (i) => navigationShell.goBranch(
              i,
              initialLocation: i == navigationShell.currentIndex,
            ),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'خانه',
              ),
              NavigationDestination(
                icon: Icon(Icons.search),
                selectedIcon: Icon(Icons.search_rounded),
                label: 'جست‌وجو',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'کتابخانه',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'پروفایل',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
