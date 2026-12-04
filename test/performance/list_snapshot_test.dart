import 'package:factory_utility_visualization/utility_dashboard/shared/state/list_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Store gia: 2 key, moi key mot object data (thay object khi "tai xong").
class _FakeStore extends ChangeNotifier {
  final Map<String, Object?> data = {'a': Object(), 'b': Object()};

  ListSnapshot snapshotOf(Iterable<String> keys) =>
      ListSnapshot([for (final k in keys) data[k]]);

  void replace(String key) {
    data[key] = Object();
    notifyListeners();
  }

  void touch() => notifyListeners();
}

class _Reader extends StatelessWidget {
  final List<String> keys;
  final ValueChanged<int> onBuild;
  static int builds = 0;

  const _Reader({required this.keys, required this.onBuild});

  @override
  Widget build(BuildContext context) {
    context.select<_FakeStore, ListSnapshot>((s) => s.snapshotOf(keys));
    onBuild(++builds);
    return const SizedBox();
  }
}

void main() {
  test('ListSnapshot: bang khi tung phan tu bang, khac khi co phan tu doi', () {
    final a = Object();
    final b = Object();
    expect(ListSnapshot([a, b, false]), ListSnapshot([a, b, false]));
    expect(ListSnapshot([a, b, false]).hashCode, ListSnapshot([a, b, false]).hashCode);
    expect(ListSnapshot([a, b, false]), isNot(ListSnapshot([a, b, true])));
    expect(ListSnapshot([a, b]), isNot(ListSnapshot([a, Object()])));
  });

  testWidgets('select theo snapshot: chi rebuild khi key cua widget doi', (tester) async {
    final store = _FakeStore();
    var builds = 0;
    _Reader.builds = 0;

    await tester.pumpWidget(
      ChangeNotifierProvider<_FakeStore>.value(
        value: store,
        child: _Reader(keys: const ['a'], onBuild: (n) => builds = n),
      ),
    );
    expect(builds, 1);

    // notify khong doi gi / doi key khac -> khong rebuild
    store.touch();
    await tester.pump();
    store.replace('b');
    await tester.pump();
    expect(builds, 1);

    // doi chinh key 'a' -> rebuild
    store.replace('a');
    await tester.pump();
    expect(builds, 2);
  });
}
