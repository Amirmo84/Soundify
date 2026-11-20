import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon.dart';

/// Search tab — live search with debounce arrives in Step 6.
class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('جست‌وجو')),
      body: const ComingSoon(
        icon: Icons.manage_search_rounded,
        message: 'جست‌وجوی آهنگ بر اساس نام اثر یا خواننده به‌زودی.',
      ),
    );
  }
}
