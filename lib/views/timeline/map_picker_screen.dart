import 'dart:async';

import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/services/location_geocoding_service.dart';
import 'package:eventflow/MV/settings_controller.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final MapController _mapController = MapController();
  LatLng _selectedLocation = const LatLng(31.5204, 74.3587);
  String? _addressPreview;
  bool _resolvingAddress = false;
  bool _confirming = false;
  Timer? _geocodeDebounce;
  String? _lastGeocodeLang;

  @override
  void initState() {
    super.initState();
    _resolveAddress(_selectedLocation);
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    super.dispose();
  }

  void _onMapMoved(LatLng center) {
    setState(() => _selectedLocation = center);
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(
      const Duration(milliseconds: 500),
      () => _resolveAddress(center),
    );
  }

  String _geocodingLanguageCode() =>
      context.read<SettingsController>().locationGeocodingLanguage;

  Future<void> _resolveAddress(LatLng point) async {
    if (!mounted) return;
    setState(() => _resolvingAddress = true);
    final name = await LocationGeocodingService.instance.reverseGeocode(
      point.latitude,
      point.longitude,
      languageCode: _geocodingLanguageCode(),
    );
    if (!mounted) return;
    setState(() {
      _addressPreview = name;
      _resolvingAddress = false;
    });
  }

  Future<void> _confirmLocation() async {
    if (_confirming) return;
    setState(() => _confirming = true);
    var name = await LocationGeocodingService.instance.reverseGeocode(
      _selectedLocation.latitude,
      _selectedLocation.longitude,
      languageCode: _geocodingLanguageCode(),
    );
    if (!mounted) return;
    if (name.isEmpty) {
      name = 'Address unavailable'.tr(context);
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final langCode =
        context.watch<SettingsController>().locationGeocodingLanguage;
    if (_lastGeocodeLang != langCode) {
      _lastGeocodeLang = langCode;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _resolveAddress(_selectedLocation);
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pick Location'.tr(context),
          style: const TextStyle(
            color: Color(0xFF3B0764),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: context.cardColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF3B0764)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation,
              initialZoom: 13.0,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) _onMapMoved(camera.center);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.eventflow.app',
              ),
            ],
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 40),
              child: Icon(Icons.location_on, color: Colors.red, size: 50),
            ),
          ),
          Positioned(
            bottom: 24,
            left: 20,
            right: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildAddressPreview(context),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AF5),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _confirming ? null : _confirmLocation,
                    child: _confirming
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.cardColor,
                            ),
                          )
                        : Text(
                            'Confirm Location'.tr(context),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: context.cardColor,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressPreview(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.place, color: Color(0xFF7C3AF5), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: _resolvingAddress
                ? Text(
                    'Finding address...'.tr(context),
                    style: TextStyle(
                      color: context.subtitleColor,
                      fontSize: 14,
                    ),
                  )
                : Text(
                    _addressPreview ?? 'Move map to select location'.tr(context),
                    style: TextStyle(
                      color: context.textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ],
      ),
    );
  }
}
