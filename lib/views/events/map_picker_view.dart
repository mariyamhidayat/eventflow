import 'dart:async';

import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/services/location_geocoding_service.dart';
import 'package:eventflow/MV/settings_controller.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../models/picked_location.dart';

class MapPickerScreen extends StatefulWidget {
  final PickedLocation? initialLocation;

  const MapPickerScreen({super.key, this.initialLocation});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  LatLng? _selectedLocation;
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  String? _addressPreview;
  bool _resolvingAddress = false;
  bool _confirming = false;
  bool _searching = false;
  String? _lastGeocodeLang;
  List<GeocodingPlace> _searchResults = [];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLocation;
    if (initial != null) {
      _selectedLocation = LatLng(initial.latitude, initial.longitude);
      _addressPreview = initial.address;
      _searchController.text = initial.address;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _handleTap(TapPosition tapPosition, LatLng latlng) {
    setState(() {
      _selectedLocation = latlng;
      _searchResults = [];
    });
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
      if (name.isNotEmpty) {
        _searchController.text = name;
      }
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      setState(() => _searching = true);
      final results = await LocationGeocodingService.instance.searchPlaces(
        query,
        languageCode: _geocodingLanguageCode(),
      );
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searching = false;
      });
    });
  }

  void _selectSearchResult(GeocodingPlace place) {
    final point = LatLng(place.latitude, place.longitude);
    setState(() {
      _selectedLocation = point;
      _addressPreview = place.displayName;
      _searchController.text = place.displayName;
      _searchResults = [];
    });
    _mapController.move(point, 15);
  }

  Future<void> _confirmLocation() async {
    final point = _selectedLocation;
    if (point == null || _confirming) return;
    setState(() => _confirming = true);
    var name = _addressPreview?.trim() ?? '';
    if (name.isEmpty) {
      name = await LocationGeocodingService.instance.reverseGeocode(
        point.latitude,
        point.longitude,
        languageCode: _geocodingLanguageCode(),
      );
    }
    if (!mounted) return;
    if (name.isEmpty) {
      name = 'Address unavailable'.tr(context);
    }
    Navigator.pop(
      context,
      PickedLocation(
        address: name,
        latitude: point.latitude,
        longitude: point.longitude,
      ),
    );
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
          style: const TextStyle(color: Color(0xFF3B0764)),
        ),
        backgroundColor: context.cardColor,
        iconTheme: const IconThemeData(color: Color(0xFF3B0764)),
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
              initialCenter: _selectedLocation ?? const LatLng(31.5204, 74.3587),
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
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(14),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Search location...'.tr(context),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF7C3AF5)),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                      filled: true,
                      fillColor: context.cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (_searchResults.isNotEmpty)
                  Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(14),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final place = _searchResults[index];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place, color: Color(0xFF7C3AF5)),
                          title: Text(
                            place.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onTap: () => _selectSearchResult(place),
                        );
                      },
                    ),
                  ),
                if (_selectedLocation != null) ...[
                  const SizedBox(height: 8),
                  _buildAddressPreview(context),
                ],
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-map-picker',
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
