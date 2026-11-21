import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/theme/app_colors.dart';
import 'package:soundify/core/theme/app_theme.dart';
import 'package:soundify/shared/widgets/app_message.dart';

void main() {
  for (final (type, color, icon) in [
    (MessageType.success, AppPalette.messageSuccess, Icons.check_circle),
    (MessageType.error, AppPalette.messageError, Icons.error),
    (MessageType.info, AppPalette.messageInfo, Icons.info),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('$type message: colour + icon (${dark ? 'dark' : 'light'})', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showAppMessage(context, 'msg', type: type),
                  child: const Text('show'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('show'));
        await tester.pumpAndSettle();

        final bar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(bar.backgroundColor, color);
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.text('msg'), findsOneWidget);
      });
    }
  }
}
