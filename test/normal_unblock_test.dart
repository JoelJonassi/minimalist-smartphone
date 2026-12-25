import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonlauncher/blocker_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('launcher');

  testWidgets('normal unblock waits, then rejects pasted text', (tester) async {
    var remaining = 60000;
    var cancelled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'beginUnblock':
          return 60000;
        case 'unblockWaitRemaining':
          return remaining;
        case 'cancelUnblock':
          cancelled = true;
          return null;
      }
      return null;
    });

    await tester.pumpWidget(const MaterialApp(
      home: NormalUnblockScreen(pkg: 'example.test', appName: 'Test app'),
    ));
    await tester.pump();
    expect(find.text('Keep blocked'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    remaining = 0;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I want to open this app now.');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(cancelled, isTrue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}
