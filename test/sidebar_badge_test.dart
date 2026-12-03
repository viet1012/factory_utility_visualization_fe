import 'dart:io';

import 'package:factory_utility_visualization/utility_dashboard/shared/navigation/utility_sidebar_button.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nap font that (icon + chu) de anh golden doc duoc; khong co SDK font thi
/// test van chay (chi kiem tra hinh hoc).
Future<void> _loadFonts() async {
  // flutter_tester nam trong <flutter>/bin/cache/artifacts/engine/...
  final exe = Platform.resolvedExecutable.replaceAll('\\', '/');
  final cut = exe.indexOf('/bin/cache/');
  final root = Platform.environment['FLUTTER_ROOT'] ?? (cut < 0 ? null : exe.substring(0, cut));
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';

  Future<void> load(String family, String file) async {
    final f = File('$dir/$file');
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }

  await load('MaterialIcons', 'materialicons-regular.otf');
  await load('Roboto', 'roboto-bold.ttf');
  // Ucs dung 'Inter' (fallback Roboto); trong test thieu Inter -> font
  // FlutterTest (moi ky tu 1em) lam badge rong sai. Nap Roboto duoi ten Inter.
  await load(Ucs.fontFamily, 'roboto-bold.ttf');
}

Widget _sidebar(List<UtilitySidebarItem> items, int selected) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: Scaffold(
    backgroundColor: Ucs.bg,
    body: Align(
      alignment: Alignment.topLeft,
      // Giong UtilityIconSidebar: rong 64, Column canh giua (rang buoc long).
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++)
              UtilitySidebarButton(item: items[i], selected: i == selected, onTap: () {}),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  setUpAll(_loadFonts);

  testWidgets('badge khong de len icon, o rong ~44px', (tester) async {
    tester.view.physicalSize = const Size(192, 600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_sidebar(const [
      UtilitySidebarItem(icon: Icons.table_view_outlined, tooltip: 'SCADA table'),
      UtilitySidebarItem(icon: Icons.notifications_none_rounded, tooltip: 'Alarms', badgeCount: 5),
      UtilitySidebarItem(icon: Icons.settings_outlined, tooltip: 'Setting', badgeCount: 128),
    ], 0));

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/sidebar_badge.png'));

    final buttons = find.byType(InkWell);
    expect(tester.getSize(buttons.at(1)).width, closeTo(44, .5));

    final icon = tester.getRect(find.byIcon(Icons.notifications_none_rounded));
    final badge = tester.getRect(
      find.ancestor(of: find.text('5'), matching: find.byType(Container)).first,
    );
    // Badge nam ben phai icon, trong be rong sidebar.
    expect(badge.left, greaterThanOrEqualTo(icon.right));
    expect(badge.right, lessThanOrEqualTo(64));
  });
}
