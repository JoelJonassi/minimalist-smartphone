import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonlauncher/blocker_page.dart';
import 'package:seasonlauncher/design_system.dart';
import 'package:seasonlauncher/time_cost_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Compact phone can edit a quiet window and choose seven days', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final schedule = (await BlockSchedule.loadAll(['com.google.android.youtube'])).first;
    const apps = [
      {'id': 'com.google.android.youtube', 'name': 'YouTube'},
    ];
    Future<void> show(Widget page) async {
      await tester.pumpWidget(MaterialApp(theme: buildMinimalistTheme(), home: page));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }

    await show(const TimeCostPage(dailyMinutes: 420));
    await show(ScheduleEditorPage(schedule: schedule, apps: apps));
    await tester.ensureVisible(find.text('Save'));
    await tester.pump();
    await show(
      BlockerPage(
        apps: apps,
        activeBlocks: const {},
        serviceEnabled: true,
        accent: Colors.white,
        onOpenAccessibility: () {},
        onStartBlock: (_, _, _, _) async => {},
        onUnblock: (_) async => {},
      ),
    );
    await tester.scrollUntilVisible(find.text('7-day detox'), 150, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('7-day detox'));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, 700));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('7 days'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
