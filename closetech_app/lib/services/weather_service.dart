import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/config.dart';

class WeatherInfo {
  final double temp;
  final double hi;
  final double lo;
  final int code;
  WeatherInfo(this.temp, this.hi, this.lo, this.code);

  IconData get icon {
    if (code == 0) return Icons.wb_sunny;
    if (code <= 3) return Icons.wb_cloudy;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 95) return Icons.thunderstorm;
    if (code >= 71 && code <= 77) return Icons.ac_unit;
    return Icons.water_drop;
  }

  Color get color => code == 0 ? Colors.orange : Colors.blueGrey;
  String get summary => '${temp.round()}°C, ${code == 0 ? 'despejado' : (code <= 3 ? 'nublado' : 'lluvioso')}';
}

class WeatherService {
  Future<WeatherInfo?> fetch({double? lat, double? lon}) async {
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${lat ?? AppConfig.defaultLat}',
        'longitude': '${lon ?? AppConfig.defaultLon}',
        'current': 'temperature_2m,weather_code',
        'daily': 'temperature_2m_max,temperature_2m_min',
        'timezone': 'auto',
        'forecast_days': '1',
      });
      final r = await http.get(uri).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body);
      return WeatherInfo(
        (j['current']['temperature_2m'] as num).toDouble(),
        (j['daily']['temperature_2m_max'][0] as num).toDouble(),
        (j['daily']['temperature_2m_min'][0] as num).toDouble(),
        (j['current']['weather_code'] as num).toInt(),
      );
    } catch (_) {
      return null;
    }
  }
}
