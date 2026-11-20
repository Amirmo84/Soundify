import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_logo.dart';
import 'onboarding_controller.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body);
  final IconData? icon; // null → the app logo
  final String title;
  final String body;
}

const _slides = [
  _Slide(
    null,
    'به ساندیفای خوش آمدید',
    'هزاران آهنگ، همیشه در دسترس. موسیقی دلخواهتان را آنلاین گوش دهید.',
  ),
  _Slide(
    Icons.search_rounded,
    'جست‌وجو و کشف',
    'آهنگ‌ها را بر اساس نام اثر یا خواننده پیدا کنید و منتخب‌های روز را ببینید.',
  ),
  _Slide(
    Icons.queue_music_rounded,
    'پلی‌لیست و علاقه‌مندی‌ها',
    'پلی‌لیست‌های خودتان را بسازید و آهنگ‌های محبوبتان را با یک لمس ذخیره کنید.',
  ),
  _Slide(
    Icons.headphones_rounded,
    'پخش در پس‌زمینه',
    'با خاموش شدن صفحه یا رفتن به برنامه‌ای دیگر، موسیقی قطع نمی‌شود.',
  ),
];

/// Intro slider, shown only on the first launch after install. Finishing
/// or skipping saves the flag; the router then moves on to login.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() => ref.read(onboardingSeenProvider.notifier).markSeen();

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.all(Space.s8),
                child: AnimatedOpacity(
                  opacity: _isLast ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(
                    onPressed: _isLast ? null : _finish,
                    child: const Text('رد شدن'),
                  ),
                ),
              ),
            ),
            Expanded(
              // RTL: the next slide comes in from the left.
              child: PageView.builder(
                controller: _pages,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (slide.icon == null)
                          const AppLogo(size: 160)
                        else
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [
                                  AppPalette.brand.withValues(alpha: 0.9),
                                  AppPalette.accent.withValues(alpha: 0.9),
                                ],
                              ),
                            ),
                            child: Icon(
                              slide.icon,
                              size: 80,
                              color: Colors.white,
                            ),
                          ),
                        const SizedBox(height: Space.s32 + Space.s8),
                        Text(
                          slide.title,
                          style: text.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: Space.s16),
                        Text(
                          slide.body,
                          style: text.bodyLarge
                              ?.copyWith(color: scheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SmoothPageIndicator(
              controller: _pages,
              count: _slides.length,
              effect: ExpandingDotsEffect(
                dotHeight: 8,
                dotWidth: 8,
                activeDotColor: scheme.primary,
                dotColor: scheme.outline,
              ),
              onDotClicked: (i) => _pages.animateToPage(
                i,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s24),
              child: FilledButton(
                onPressed: _next,
                child: Text(_isLast ? 'شروع کنید' : 'بعدی'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
