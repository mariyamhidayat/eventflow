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
  LatLng? _selectedLocation;
  final MapController _mapController = MapController();
  String? _addressPreview;
  bool _resolvingAddress = false;
  bool _confirming = false;
  String? _lastGeocodeLang;

  void _handleTap(TapPosition tapPosition, LatLng latlng) {
    setState(() => _selectedLocation = latlng);
    _resolveAddress(latlng);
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
    final point = _selectedLocation;
    if (point == null || _confirming) return;
    setState(() => _confirming = true);
    var name = await LocationGeocodingService.instance.reverseGeocode(
      point.latitude,
      point.longitude,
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
      final point = _selectedLocation;
      if (point != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _resolveAddress(point);
        });
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Select Location'.tr(context),
          style: const TextStyle(color: Colors.black),
        ),
        backgroundColor: context.cardColor,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        actions: [
          if (_selectedLocation != null)
            TextButton(
              onPressed: _confirming ? null : _confirmLocation,
              child: _confirming
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'Confirm'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF7C3AF5),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
            ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(31.5204, 74.3587),
              initialZoom: 13.0,
              onTap: _handleTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.eventflow.app',
              ),
              if (_selectedLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selectedLocation!,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: Color(0xFFE3319D),
                        size: 40,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (_selectedLocation != null)
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: _buildAddressPreview(context),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: context.cardColor,
        child: const Icon(Icons.my_location, color: Color(0xFF7C3AF5)),
        onPressed: () {
          _mapController.move(const LatLng(31.5204, 74.3587), 13.0);
        },
      ),
    );
  }

  Widget _buildAddressPreview(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.place, color: Color(0xFF7C3AF5), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: _resolvingAddress
                  ? Text(
                      'Finding address...'.tr(context),
                      style: TextStyle(
                        color: context.subtitleColor,
                        fontSize: 13,
                      ),
                    )
                  : Text(
                      _addressPreview ?? '',
                      style: TextStyle(
                        color: context.textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
