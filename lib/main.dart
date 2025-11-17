import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personalized Weather 224181G',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const WeatherHome(),
    );
  }
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});
  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome> {
  final TextEditingController _indexCtrl = TextEditingController(text: '224181G');
  bool _loading = false;
  String? _error;
  double? _lat, _lon;
  String? _requestUrl;
  Map<String, dynamic>? _currentWeather;
  DateTime? _lastUpdated;
  bool _cached = false;

  static const String cacheKey = 'last_success_224181G';

  @override
  void initState() {
    super.initState();
    _loadCachedIfAny();
  }

  void _deriveCoords(String index) {
    final firstTwo = int.tryParse(index.substring(0, 2)) ?? 0;
    final nextTwo = int.tryParse(index.substring(2, 4)) ?? 0;
    final lat = 5 + (firstTwo / 10.0);
    final lon = 79 + (nextTwo / 10.0);
    _lat = double.parse(lat.toStringAsFixed(2));
    _lon = double.parse(lon.toStringAsFixed(2));
    _requestUrl =
        'https://api.open-meteo.com/v1/forecast?latitude=${_lat!}&longitude=${_lon!}&current_weather=true';
  }

  Future<void> _fetchWeather() async {
    setState(() {
      _loading = true;
      _error = null;
      _cached = false;
    });

    final idx = _indexCtrl.text.trim();
    try {
      _deriveCoords(idx);
      final url = Uri.parse(_requestUrl!);

      final resp = await http.get(url).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map<String, dynamic>;
        if (j.containsKey('current_weather')) {
          setState(() {
            _currentWeather = Map<String, dynamic>.from(j['current_weather']);
            _lastUpdated = DateTime.now();
            _cached = false;
          });
          final prefs = await SharedPreferences.getInstance();
          final toCache = jsonEncode({
            'timestamp': _lastUpdated!.toIso8601String(),
            'request_url': _requestUrl,
            'current_weather': _currentWeather,
          });
          await prefs.setString(cacheKey, toCache);
        } else {
          throw Exception('No current_weather in response');
        }
      } else {
        throw Exception('HTTP ${resp.statusCode}');
      }
    } catch (e) {
      final loaded = await _loadCachedIfAny();
      if (!loaded) {
        setState(() {
          _error = 'Failed to fetch weather: ${e.toString()}';
        });
      } else {
        setState(() {
          _error = 'Offline or request failed; showing cached data.';
          _cached = true;
        });
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<bool> _loadCachedIfAny() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(cacheKey)) {
      final s = prefs.getString(cacheKey)!;
      try {
        final parsed = jsonDecode(s) as Map<String, dynamic>;
        setState(() {
          _requestUrl = parsed['request_url'] as String?;
          _currentWeather = Map<String, dynamic>.from(parsed['current_weather'] ?? {});
          _lastUpdated = parsed['timestamp'] != null ? DateTime.parse(parsed['timestamp']) : null;
          _cached = true;
        });
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  Widget _weatherCard() {
    if (_currentWeather == null) {
      return const Text('No weather data yet.');
    }
    final temp = _currentWeather!['temperature']?.toString() ?? '-';
    final wind = _currentWeather!['windspeed']?.toString() ?? '-';
    final code = _currentWeather!['weathercode']?.toString() ?? '-';
    final timeStr = _lastUpdated != null ? _lastUpdated!.toLocal().toString() : '-';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Temperature: $temp °C', style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 12),
            if (_cached) Container(padding: const EdgeInsets.symmetric(horizontal:6, vertical:2), decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(6)), child: const Text('(cached)', style: TextStyle(fontSize: 12)))
          ]),
          const SizedBox(height: 6),
          Text('Wind speed: $wind m/s', style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 6),
          Text('Weather code: $code', style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 10),
          Text('Last updated: $timeStr', style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latStr = _lat != null ? _lat!.toStringAsFixed(2) : '--';
    final lonStr = _lon != null ? _lon!.toStringAsFixed(2) : '--';
    return Scaffold(
      appBar: AppBar(title: const Text('Personalized Weather (224181G)')),
      body: Padding(
        padding: const EdgeInsets.all(14.0),
        child: ListView(children: [
          const Text('Student Index', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextField(controller: _indexCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Enter index (e.g. 224181G)')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text('Latitude: $latStr', style: const TextStyle(fontSize: 16))),
            Expanded(child: Text('Longitude: $lonStr', style: const TextStyle(fontSize: 16))),
          ]),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _loading ? null : _fetchWeather,
            icon: const Icon(Icons.cloud_download),
            label: const Text('Fetch Weather'),
          ),
          const SizedBox(height: 8),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null) Padding(
            padding: const EdgeInsets.symmetric(vertical:8.0),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
          const SizedBox(height: 8),
          _weatherCard(),
          const SizedBox(height: 8),
          if (_requestUrl != null) Text('Request URL:', style: const TextStyle(fontWeight: FontWeight.bold)),
          if (_requestUrl != null) Text(_requestUrl!, style: const TextStyle(fontSize: 11)),
          const SizedBox(height: 20),
          const Text('Notes:', style: TextStyle(fontWeight: FontWeight.bold)),
          const Text('- Shows cached data if offline.'),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }
}