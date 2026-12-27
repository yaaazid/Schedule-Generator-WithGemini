import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myschedule/main.dart';
import 'package:myschedule/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> open(WidgetTester t, Size size, {bool filled = true}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    // huruf aslinya, supaya lebar tulisannya sama dengan di layar
    await t.runAsync(() => (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load());
    SharedPreferences.setMockInitialValues({});
    final s = AppState(await SharedPreferences.getInstance(), clock: () => DateTime(2026, 12, 28, 7, 20));
    if (filled) {
      s.addAll([
        'Revisi laporan magang yang namanya panjang sekali sampai dua baris 3 jam penting sebelum besok',
        'Rapat tim 45 menit besok jam 10',
        'Balas email 15 menit',
        'Lari sore 45 menit',
      ]);
      await s.generate([s.day]);
    }
    await t.pumpWidget(ScheduleApp(state: s));
    await t.pump(const Duration(seconds: 2));
    return s;
  }

  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1024, 700),
    Size(1440, 900),
  ]) {
    testWidgets('semua layar muat di ${size.width.round()}x${size.height.round()}', (t) async {
      final s = await open(t, size);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Minggu').first);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('7 hari ke depan'), findsOneWidget);
      if (size.width < 980) {
        await t.tap(find.text('Tugas').first);
        await t.pump(const Duration(seconds: 1));
      }
      await t.tap(find.byTooltip('Pengaturan'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Jam kerja'), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(s.leftovers, isEmpty);
    });
  }

  testWidgets('belum ada tugas: contoh diisi, disusun, lalu dicentang', (t) async {
    final s = await open(t, const Size(1440, 900), filled: false);
    await t.tap(find.text('Isi dengan contoh'));
    await t.pump(const Duration(seconds: 1));
    expect(s.tasks.length, 6);
    await t.tap(find.text('Susun hari ini'));
    // beberapa bingkai: kartunya masuk bergantian
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(s.blocks(s.day).where((b) => b.isTask), isNotEmpty);
    final first = s.blocks(s.day).first;
    await t.tap(find.text(first.title));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Selesai').last);
    await t.pump(const Duration(seconds: 1));
    expect(s.blocks(s.day).first.done, isTrue);
    expect(s.blocks(s.day).skip(1).any((b) => b.done), isFalse);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 6));
  });
}
