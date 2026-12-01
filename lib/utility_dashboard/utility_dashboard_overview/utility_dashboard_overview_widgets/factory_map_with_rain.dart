import 'package:flutter/material.dart';

import '../../../weather_widgets/rain_effect_image_realtime.dart';
import '../../../weather_widgets/weather/api/weather_api_service.dart';
import '../../../weather_widgets/weather/model/weather_data.dart';
import 'factory_traffic_layer.dart';

class FactoryMapWithRain extends StatelessWidget {
  final bool isActive;
  final String mainImageUrl;
  final String nightImageUrl;

  /// false: an badge dong ho / thoi tiet tren ban do (MAIN hien o header).
  final bool showWeatherInfo;

  final void Function(WeatherData? weather, bool unavailable)?
  onWeatherChanged;

  /// Bo goc + bong (giao dien cu). MAIN moi tu ve khung card.
  final bool decorated;

  const FactoryMapWithRain({
    super.key,
    required this.isActive,
    required this.mainImageUrl,
    required this.nightImageUrl,
    this.showWeatherInfo = true,
    this.onWeatherChanged,
    this.decorated = true,
  });

  @override
  Widget build(BuildContext context) {
    final weatherService = WeatherApiService();

    final image = ApiControlledRainImage(
      isActive: isActive,
      imageUrl: mainImageUrl,
      nightImageUrl: nightImageUrl,
      weatherService: weatherService,
      fit: BoxFit.cover,
      showWeatherInfo: showWeatherInfo,
      onWeatherChanged: onWeatherChanged,
      sceneLayerBuilder: (context, isDay) =>
          FactoryTrafficLayer(isActive: isActive, isDay: isDay, fit: BoxFit.cover),
    );

    if (!decorated) return SizedBox.expand(child: image);

    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.35),
              spreadRadius: 2,
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: image),
      ),
    );
  }
}
