import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon.dart';

/// Home tab — featured tracks and the full catalog arrive in Step 6.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ساندیفای')),
      body: const ComingSoon(
        icon: Icons.album_outlined,
        message: 'آهنگ‌های منتخب و همه آهنگ‌ها به‌زودی اینجا نمایش داده می‌شوند.',
      ),
    );
  }
}
