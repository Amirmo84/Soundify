import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';

void main() {
  testWidgets('app builds with Persian RTL layout', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SoundifyApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Localizations.localeOf(context).languageCode, 'fa');
  });
}
