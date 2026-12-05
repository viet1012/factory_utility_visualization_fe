import 'package:factory_utility_visualization/utility_dashboard/shared/holiday/vn_holiday.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/holiday/vn_lunar_calendar.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/holiday_decor.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/holiday_props.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/utility_dashboard_overview_widgets/monitoring_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => VnHolidayCalendar.debugOverride = null);

  group('VnLunarCalendar', () {
    test('mung 1 Tet cac nam', () {
      expect(VnLunarCalendar.fromSolar(DateTime(2024, 2, 10)), const LunarDate(1, 1, 2024));
      expect(VnLunarCalendar.fromSolar(DateTime(2025, 1, 29)), const LunarDate(1, 1, 2025));
      expect(VnLunarCalendar.fromSolar(DateTime(2026, 2, 17)), const LunarDate(1, 1, 2026));
      expect(VnLunarCalendar.fromSolar(DateTime(2027, 2, 6)), const LunarDate(1, 1, 2027));
    });

    test('Trung thu, Gio To, thang nhuan', () {
      expect(VnLunarCalendar.fromSolar(DateTime(2024, 9, 17)), const LunarDate(15, 8, 2024));
      expect(VnLunarCalendar.fromSolar(DateTime(2025, 10, 6)), const LunarDate(15, 8, 2025));
      expect(VnLunarCalendar.fromSolar(DateTime(2025, 4, 7)), const LunarDate(10, 3, 2025));
      // 2025 co thang 6 nhuan: 25/7/2025 = 1/6 nhuan
      expect(
        VnLunarCalendar.fromSolar(DateTime(2025, 7, 25)),
        const LunarDate(1, 6, 2025, leap: true),
      );
    });

    test('can chi', () {
      expect(LunarDate.canChi(2025), 'Ất Tỵ');
      expect(LunarDate.canChi(2026), 'Bính Ngọ');
      expect(LunarDate.canChi(2027), 'Đinh Mùi');
    });
  });

  group('VnHolidayCalendar', () {
    VnHoliday? on(int y, int m, int d) => VnHolidayCalendar.holidayOn(DateTime(y, m, d));

    test('Noel / Tet duong lich', () {
      expect(on(2026, 12, 1), VnHoliday.christmas);
      expect(on(2026, 12, 4), VnHoliday.christmas);
      expect(on(2026, 12, 27), VnHoliday.christmas);
      expect(on(2026, 12, 28), VnHoliday.newYear);
      expect(on(2027, 1, 3), VnHoliday.newYear);
      expect(on(2027, 1, 4), isNull);
      expect(on(2026, 11, 30), isNull);
    });

    test('Tet Nguyen Dan: 23 thang Chap -> mung 10', () {
      // 23/12 AL nam At Ty = 10/2/2026; mung 10 Binh Ngo = 26/2/2026
      expect(on(2026, 2, 9), isNull);
      expect(on(2026, 2, 10), VnHoliday.tet);
      expect(on(2026, 2, 17), VnHoliday.tet);
      expect(on(2026, 2, 26), VnHoliday.tet);
      expect(on(2026, 2, 27), isNull);
      expect(VnHolidayCalendar.tetLunarYear(DateTime(2026, 2, 12)), 2026);
      expect(holidayChipLabel(VnHoliday.tet, DateTime(2026, 2, 12)), 'Tết Bính Ngọ');
    });

    test('Trung thu, Gio To, le co dinh', () {
      expect(on(2026, 9, 25), VnHoliday.midAutumn); // 15/8 AL 2026
      expect(on(2026, 4, 26), VnHoliday.hungKings); // 10/3 AL 2026
      expect(on(2026, 4, 30), VnHoliday.reunification);
      expect(on(2026, 9, 2), VnHoliday.nationalDay);
      expect(on(2026, 3, 8), VnHoliday.womensDay);
      expect(on(2026, 10, 20), VnHoliday.vnWomensDay);
      expect(on(2026, 6, 15), isNull);
    });

    test('override', () {
      VnHolidayCalendar.debugOverride = VnHoliday.tet;
      expect(VnHolidayCalendar.current(DateTime(2026, 6, 15)), VnHoliday.tet);
      VnHolidayCalendar.debugOverride = VnHolidayCalendar.off;
      expect(VnHolidayCalendar.current(DateTime(2026, 12, 24)), isNull);
      expect(VnHoliday.parse('midautumn'), VnHoliday.midAutumn);
      expect(VnHoliday.parse('off'), same(VnHolidayCalendar.off));
      expect(VnHoliday.parse('xyz'), isNull);
    });
  });

  test('moi hieu ung roi theo dot ngau nhien: co luc tanh, co luc day, doi muc em', () {
    double at(double t, HolidayParticles k) => HolidayDecorPainter.showerIntensityAt(t, k);
    for (final kind in HolidayParticles.values) {
      final levels = [for (var slot = 0; slot < 200; slot++) at(slot * 40.0 + 1, kind)];
      expect(levels.where((v) => v == 0).length, greaterThan(20), reason: kind.name);
      expect(levels.where((v) => v >= .65).length, greaterThan(20), reason: kind.name);
      expect(levels.contains(1.0), isTrue, reason: kind.name);
      // chuyen muc khong giat: buoc 0.5 s chi doi it
      for (var t = 0.0; t < 2000; t += .5) {
        expect((at(t + .5, kind) - at(t, kind)).abs(), lessThan(.1), reason: kind.name);
      }
    }
    // on dinh: cung thoi diem -> cung cuong do
    expect(at(12345.6, HolidayParticles.snow), at(12345.6, HolidayParticles.snow));
    // moi ngay le co lich dot rieng (khong trung y het tuyet)
    final snow = [for (var s = 0; s < 50; s++) at(s * 40.0 + 1, HolidayParticles.snow)];
    final mai = [for (var s = 0; s < 50; s++) at(s * 40.0 + 1, HolidayParticles.blossoms)];
    expect(snow, isNot(equals(mai)));
  });

  testWidgets('mascot mac moi trang phuc + lop trang tri ve khong loi', (tester) async {
    for (final h in VnHoliday.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 400,
              child: Stack(
                children: [
                  Positioned.fill(child: HolidayDecorLayer(holiday: h, isActive: true)),
                  MovingMascot(
                    size: 150,
                    idleAlignment: const Alignment(.5, 1),
                    outfit: mascotOutfitFor(h),
                  ),
                  Align(alignment: Alignment.topLeft, child: HolidayBadge(holiday: h)),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    width: 140,
                    height: 140,
                    child: HolidayGroundProp(holiday: h, isActive: true),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 3));
      }
      expect(tester.takeException(), isNull, reason: h.name);
    }
  });
}
