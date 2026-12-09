import 'chart_catalog_item.dart';

/// Nhom signal de loc chart (hang SIGNAL canh DEVICE): dien ap, dong, cong
/// suat, song hai... Phan loai theo code (cateId) -> unit -> kind -> ten,
/// cung quy tac voi SignalChartSpecRegistry.
enum SignalGroup {
  voltage('Voltage', 'Voltage'),
  current('Current', 'Current'),
  power('Power', 'Power'),
  powerFactor('Power factor', 'PF'),
  energy('Energy', 'Energy'),
  harmonics('Harmonics', 'THD'),
  frequency('Frequency', 'Hz'),
  environment('Temperature / Humidity', 'Env'),
  pressure('Pressure / Level', 'Pressure'),
  status('Status', 'Status'),
  other('Other', 'Other');

  const SignalGroup(this.label, this.short);

  /// Ten day du (tooltip).
  final String label;

  /// Nhan ngan tren thanh SIGNAL.
  final String short;

  static SignalGroup of(ChartCatalogItem item) {
    final code = (item.cateId ?? '').trim().toLowerCase();
    final unit = (item.unit ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('²', '2')
        .replaceAll(RegExp('[φϕɸ]'), 'phi');
    final name = (item.nameEn ?? '').trim().toLowerCase();
    final kind = (item.kind ?? '').trim().toUpperCase();

    // Song hai truoc: THD dong / ap co unit % hoac A / V.
    if (code.startsWith('e_thd') ||
        name.contains('thd') ||
        name.contains('harmonic')) {
      return harmonics;
    }
    if (unit == 'cosphi' ||
        code == 'e_avgpower' ||
        name.contains('power factor')) {
      return powerFactor;
    }
    if (unit == 'kwh' || unit == 'kvarh' || kind == 'COUNTER') return energy;
    if (code.startsWith('e_vol') || unit == 'v' || name.startsWith('voltage')) {
      return voltage;
    }
    if (code.startsWith('e_cur') || unit == 'a' || name.startsWith('current')) {
      return current;
    }
    if (unit == 'kw' ||
        unit.startsWith('kvar') ||
        unit == 'kva' ||
        code == 'e_ttlpower' ||
        name.contains('power')) {
      return power;
    }
    if (unit == 'hz' || name.contains('frequency')) return frequency;
    if (code == 'e_temp' ||
        code == 'e_humity' ||
        code == 'w_cool' ||
        unit.contains('°c') ||
        unit == 'c' ||
        name.contains('temp') ||
        name.contains('humi')) {
      return environment;
    }
    if (unit == 'kg/cm2' ||
        unit == 'bar' ||
        unit == 'mpa' ||
        unit == 'm' ||
        name.contains('pres') ||
        name.contains('level')) {
      return pressure;
    }
    if (kind == 'STATUS') return status;
    return other;
  }
}
