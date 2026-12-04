abstract final class PollingTaskIds {
  static const String scadaLatestTree = 'scada.latest-tree';
  static const String facilityLatest = 'facility.latest';
  static const String mapMinuteDashboard = 'map.minute-dashboard';
  static const String mapHourlyDashboard = 'map.hourly-dashboard';
  static const String signalHealthMap = 'map.signal-health';
  static const String signalHealthAlarms = 'alarms.signal-health';
  static const String mapDailyDashboard = 'map.daily-dashboard';
  static const String mapMonthlySummary = 'map.monthly-summary';

  /// MAIN: minute / hourly / energy-daily nhieu key (trend, chip, KPI ?%).
  static const String mapOverviewSeries = 'map.overview-series';

  /// MAIN: nguong nuoc / khi (GET /api/utility/overview-limits).
  static const String mapOverviewLimits = 'map.overview-limits';
  static const String chartsMinuteSeries = 'charts.minute-series';
  static const String chartsHourlySeries = 'charts.hourly-series';
  static const String mapSolarMonthly = 'map.solar-monthly';
  static const String mapWeather = 'map.weather';
  static const String waterCheck = 'water-check.summary';
  static const String electricityPowerUsage = 'electricity.power-usage';
  static const String electricConsumption = 'electricity.consumption';

  /// Chart 1h trong dialog cua WATER CHECK.
  static String waterCheckSignalChart(Object owner) {
    return 'water-check.signal-chart.${identityHashCode(owner)}';
  }

  /// Moi instance mot id: route co the duoc push hai lan (bam dup).
  static String solarDetail(Object owner) {
    return 'solar.detail.${identityHashCode(owner)}';
  }

  /// Chart thiet bi o SCADA TABLE; interval doi theo range.
  static String catalogDeviceChart(Object owner) {
    return 'scada.device-chart.${identityHashCode(owner)}';
  }

  /// Lam moi sparkline cua bang Filter results.
  static String filterSparklines(Object owner) {
    return 'scada.filter-sparklines.${identityHashCode(owner)}';
  }

  /// Lam moi che do Chart cua Filter results.
  static String filterChart(Object owner) {
    return 'scada.filter-chart.${identityHashCode(owner)}';
  }

  /// Theo instance: khi doi kich thuoc man hinh, layout responsive tao widget
  /// moi (dang ky) TRUOC khi widget cu dispose (huy dang ky) o cuoi frame;
  /// KPI row va Solar card cung co the hien cung luc -> id co dinh bi trung
  /// ("already registered").
  static String solarMonthly(Object owner) =>
      '$mapSolarMonthly.${identityHashCode(owner)}';

  static String weather(Object owner) =>
      '$mapWeather.${identityHashCode(owner)}';

  static String facilityLatestOf(Object owner) =>
      '$facilityLatest.${identityHashCode(owner)}';
}
