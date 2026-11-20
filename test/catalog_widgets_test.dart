import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/theme/app_theme.dart';
import 'package:soundify/data/models/track.dart';
import 'package:soundify/shared/widgets/cover_image.dart';
import 'package:soundify/shared/widgets/status_views.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      // Persian RTL like the real app.
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

const track = Track(
  id: 'MLHI',
  title: 'Khoone Khoobe',
  artist: 'Amir Tataloo',
  album: 'Tatality',
  coverUrl: '',
  duration: Duration(seconds: 301),
  streamUrl: 'https://example.test/stream/',
);

void main() {
  testWidgets('TrackTile: title, "artist · album", Persian duration, tap',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(TrackTile(track: track, onTap: () => taps++)),
    );

    expect(find.text('Khoone Khoobe'), findsOneWidget);
    expect(find.text('Amir Tataloo · Tatality'), findsOneWidget);
    expect(find.text('۵:۰۱'), findsOneWidget);

    await tester.tap(find.byType(TrackTile));
    expect(taps, 1);
  });

  testWidgets('TrackTile: empty album → artist only; trailing shown',
      (tester) async {
    const noAlbum = Track(
      id: 'x',
      title: 't',
      artist: 'Ebi',
      album: '',
      coverUrl: '',
      duration: Duration(seconds: 3725),
      streamUrl: '',
    );
    await tester.pumpWidget(
      host(const TrackTile(track: noAlbum, trailing: Icon(Icons.favorite))),
    );
    expect(find.text('Ebi'), findsOneWidget);
    expect(find.text('۱:۰۲:۰۵'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('CoverImage without URL shows the music-note placeholder',
      (tester) async {
    await tester.pumpWidget(host(const CoverImage(url: '', size: 52)));
    expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
  });

  testWidgets('ErrorView shows the message and retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      host(
        ErrorView(
          message: 'اتصال به اینترنت برقرار نیست.',
          onRetry: () => retries++,
        ),
      ),
    );
    expect(find.text('اتصال به اینترنت برقرار نیست.'), findsOneWidget);
    await tester.tap(find.text('تلاش مجدد'));
    expect(retries, 1);
  });

  testWidgets('EmptyView shows title and message', (tester) async {
    await tester.pumpWidget(
      host(
        const EmptyView(
          icon: Icons.search_off,
          title: 'نتیجه‌ای یافت نشد',
          message: 'عبارت دیگری را امتحان کنید.',
        ),
      ),
    );
    expect(find.text('نتیجه‌ای یافت نشد'), findsOneWidget);
    expect(find.text('عبارت دیگری را امتحان کنید.'), findsOneWidget);
  });

  testWidgets('TrackListSkeleton renders placeholder rows', (tester) async {
    await tester.pumpWidget(host(const TrackListSkeleton(count: 3)));
    expect(find.bySemanticsLabel('در حال بارگذاری'), findsOneWidget);
    // Animated: dispose cleanly.
    await tester.pumpWidget(host(const SizedBox()));
  });

  group('LoadMoreFooter', () {
    testWidgets('loading → spinner', (tester) async {
      await tester.pumpWidget(
        host(LoadMoreFooter(isLoading: true, onRetry: () {})),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error → message + retry', (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        host(
          LoadMoreFooter(
            isLoading: false,
            errorMessage: 'خطای سرور',
            onRetry: () => retries++,
          ),
        ),
      );
      expect(find.text('خطای سرور'), findsOneWidget);
      await tester.tap(find.text('تلاش مجدد'));
      expect(retries, 1);
    });

    testWidgets('idle → nothing', (tester) async {
      await tester.pumpWidget(
        host(LoadMoreFooter(isLoading: false, onRetry: () {})),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('تلاش مجدد'), findsNothing);
    });
  });
}
