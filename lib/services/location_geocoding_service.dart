import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/picked_location.dart';

/// Resolves coordinates to human-readable place names (OpenStreetMap Nominatim).
class LocationGeocodingService {
  LocationGeocodingService._();
  static final LocationGeocodingService instance = LocationGeocodingService._();

  final Map<String, String> _cache = {};

  void clearCache() => _cache.clear();

  static String languageCodeForApp({required bool isDarkMode, required String appLanguage}) {
    if (isDarkMode || appLanguage == 'Urdu') return 'ur';
    return 'en';
  }
  static final RegExp _coordsRegex = RegExp(
    r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$',
  );

  bool looksLikeCoordinates(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    return _coordsRegex.hasMatch(value.trim());
  }

  ({double lat, double lng})? parseCoordinates(String value) {
    final match = _coordsRegex.firstMatch(value.trim());
    if (match == null) return null;
    return (
      lat: double.parse(match.group(1)!),
      lng: double.parse(match.group(2)!),
    );
  }

  Future<String> reverseGeocode(
    double lat,
    double lng, {
    String languageCode = 'en',
  }) async {
    final cacheKey =
        '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)},$languageCode';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': lat.toString(),
        'lon': lng.toString(),
        'format': 'json',
        'addressdetails': '1',
        'accept-language': languageCode,
      });
      final response = await http.get(
        uri,
        headers: {
          'User-Agent': 'EventFlow/1.0 (event-planning-app)',
          'Accept-Language': languageCode,
        },
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final name = _formatAddress(data);
        if (name.isNotEmpty) {
          _cache[cacheKey] = name;
          return name;
        }
      }
    } catch (_) {
      // Fall through to short coordinate label.
    }

    return '';
  }

  Future<String> displayNameFor(
    String? location, {
    double? latitude,
    double? longitude,
    String languageCode = 'en',
  }) async {
    final trimmed = location?.trim() ?? '';
    if (latitude != null && longitude != null) {
      if (trimmed.isNotEmpty && !looksLikeCoordinates(trimmed)) {
        return trimmed;
      }
      return reverseGeocode(latitude, longitude, languageCode: languageCode);
    }
    if (trimmed.isEmpty) return '';
    if (!looksLikeCoordinates(trimmed)) return trimmed;
    final coords = parseCoordinates(trimmed);
    if (coords == null) return trimmed;
    return reverseGeocode(coords.lat, coords.lng, languageCode: languageCode);
  }

  String _formatAddress(Map<String, dynamic> data) {
    final display = data['display_name'] as String?;
    if (display != null && display.trim().isNotEmpty) {
      return display.trim();
    }

    final addr = data['address'] as Map<String, dynamic>?;
    if (addr == null) return '';

    final parts = <String>[];
    for (final key in [
      'house_number',
      'road',
      'neighbourhood',
      'suburb',
      'city',
      'town',
      'village',
      'county',
      'state',
      'country',
    ]) {
      final value = addr[key]?.toString().trim();
      if (value != null && value.isNotEmpty && !parts.contains(value)) {
        parts.add(value);
      }
    }
    return parts.join(', ');
  }

  Future<List<GeocodingPlace>> searchPlaces(
    String query, {
    String languageCode = 'en',
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return [];

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': trimmed,
        'format': 'json',
        'limit': '6',
        'accept-language': languageCode,
      });
      final response = await http.get(
        uri,
        headers: {
          'User-Agent': 'EventFlow/1.0 (event-planning-app)',
          'Accept-Language': languageCode,
        },
      );
      if (response.statusCode != 200) return [];

      final list = json.decode(response.body) as List<dynamic>;
      return list.map((raw) {
        final item = raw as Map<String, dynamic>;
        return GeocodingPlace(
          displayName: (item['display_name'] as String? ?? '').trim(),
          latitude: double.tryParse(item['lat']?.toString() ?? '') ?? 0,
          longitude: double.tryParse(item['lon']?.toString() ?? '') ?? 0,
        );
      }).where((p) => p.displayName.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }
}
