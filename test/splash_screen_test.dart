import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncleaf/screens/splash_screen.dart';
import 'package:syncleaf/widgets/leaf_icon.dart';

void main() {
  testWidgets('splash shows the leaf mark and wordmark', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.byType(LeafIcon), findsOneWidget);
    expect(tester.getSize(find.byType(LeafIcon)), const Size(44, 44));

    final wordmark = tester.widget<Text>(find.byType(Text).first);
    expect(wordmark.textSpan?.toPlainText(), 'SyncLeaf');
    expect(wordmark.textSpan?.style?.fontFamily, 'Inter');
    expect(wordmark.textSpan?.style?.fontSize, 32);
    expect(wordmark.textSpan?.style?.fontWeight, FontWeight.w700);
    expect(wordmark.textSpan?.style?.letterSpacing, -1);
  });

  testWidgets('splash shows an error with a working Retry button', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          error: 'SyncLeaf could not finish starting.',
          onRetry: () => retries++,
        ),
      ),
    );

    expect(find.text('SyncLeaf could not finish starting.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
