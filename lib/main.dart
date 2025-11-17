import 'dart:convert';
import 'dart:ui';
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
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        fontFamily: 'SF Pro Display',
        useMaterial3: true,
      ),
      home: const WeatherHome(),
    );
  }
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});
  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome> with SingleTickerProviderStateMixin {
  final TextEditingController _indexCtrl = TextEditingController(text: '224181G');
  bool _loading = false;
  String? _error;
  double? _lat, _lon;
  String? _requestUrl;
  Map<String, dynamic>? _currentWeather;
  DateTime? _lastUpdated;
  bool _cached = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  static const String cacheKey = 'last_success_224181G';

  @override
  void initState() {
    super.initState();
    _loadCachedIfAny();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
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

  Widget _buildGlassCard({required Widget child, double blur = 10}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.2),
                Colors.white.withOpacity(0.1),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
              width: 1.5,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _weatherCard() {
    if (_currentWeather == null) {
      return _buildGlassCard(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.cloud_off_outlined, size: 64, color: Colors.white.withOpacity(0.5)),
                const SizedBox(height: 16),
                Text(
                  'No weather data yet',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withOpacity(0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final temp = _currentWeather!['temperature']?.toString() ?? '-';
    final wind = _currentWeather!['windspeed']?.toString() ?? '-';
    final code = _currentWeather!['weathercode']?.toString() ?? '-';
    final timeStr = _lastUpdated != null 
        ? '${_lastUpdated!.toLocal().hour.toString().padLeft(2, '0')}:${_lastUpdated!.toLocal().minute.toString().padLeft(2, '0')}'
        : '-';

    return _buildGlassCard(
      blur: 15,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$temp°',
                      style: const TextStyle(
                        fontSize: 72,
                        fontWeight: FontWeight.w200,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Feels like $temp°C',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Icon(_getWeatherIcon(int.tryParse(code) ?? 0), 
                         size: 80, color: Colors.white),
                    if (_cached)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange.withOpacity(0.5)),
                        ),
                        child: const Text(
                          'CACHED',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),
            Divider(color: Colors.white.withOpacity(0.2), thickness: 1),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildWeatherDetail(Icons.air, 'Wind', '$wind m/s'),
                Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                _buildWeatherDetail(Icons.wb_sunny_outlined, 'Code', code),
                Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                _buildWeatherDetail(Icons.access_time, 'Updated', timeStr),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeatherDetail(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: Colors.white.withOpacity(0.7), size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  IconData _getWeatherIcon(int code) {
    if (code == 0) return Icons.wb_sunny;
    if (code <= 3) return Icons.wb_cloudy;
    if (code <= 67) return Icons.grain;
    if (code <= 77) return Icons.ac_unit;
    if (code <= 99) return Icons.thunderstorm;
    return Icons.wb_sunny;
  }

  @override
  Widget build(BuildContext context) {
    final latStr = _lat != null ? _lat!.toStringAsFixed(2) : '--';
    final lonStr = _lon != null ? _lon!.toStringAsFixed(2) : '--';
    
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF4A90E2),
              const Color(0xFF357ABD),
              const Color(0xFF2E5C8A),
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ListView(
              padding: const EdgeInsets.all(20.0),
              children: [
                const SizedBox(height: 20),
                Text(
                  'Weather',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'Index: 224181G',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withOpacity(0.7),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 30),
                _buildGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Student Index',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _indexCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 16),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.1),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white, width: 2),
                            ),
                            hintText: 'Enter index (e.g. 224181G)',
                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: _buildCoordBox('Latitude', latStr, Icons.location_on),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildCoordBox('Longitude', lonStr, Icons.explore),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _loading ? null : _fetchWeather,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _loading
                              ? [Colors.grey.shade400, Colors.grey.shade500]
                              : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_loading)
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          else
                            const Icon(Icons.cloud_download, color: Colors.white, size: 24),
                          const SizedBox(width: 12),
                          Text(
                            _loading ? 'Fetching...' : 'Fetch Weather',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  _buildGlassCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.orange.shade300),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _weatherCard(),
                const SizedBox(height: 20),
                if (_requestUrl != null)
                  _buildGlassCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.link, color: Colors.white.withOpacity(0.7), size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Request URL',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withOpacity(0.9),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _requestUrl!,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withOpacity(0.6),
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoordBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white.withOpacity(0.7), size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }
}