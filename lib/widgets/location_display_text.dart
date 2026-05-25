import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/MV/settings_controller.dart';
import 'package:eventflow/services/location_geocoding_service.dart';

/// Shows a readable place name; resolves stored lat/lng strings via geocoding.
class LocationDisplayText extends StatefulWidget {
  final String? location;
  final double? latitude;
  final double? longitude;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  const LocationDisplayText({
    super.key,
    required this.location,
    this.latitude,
    this.longitude,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  @override
  State<LocationDisplayText> createState() => _LocationDisplayTextState();
}

class _LocationDisplayTextState extends State<LocationDisplayText> {
  String? _resolvedName;
  String? _resolvedLanguageCode;
  bool _isResolving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveIfNeeded());
  }

  @override
  void didUpdateWidget(LocationDisplayText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location ||
        oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      _resolvedLanguageCode = null;
      _resolvedName = null;
      _resolveIfNeeded();
    }
  }

  String get _raw => widget.location?.trim() ?? '';

  void _resolveIfNeeded() {
    if (!mounted || _isResolving) return;

    final languageCode =
        context.read<SettingsController>().locationGeocodingLanguage;
    if (_resolvedLanguageCode == languageCode && _resolvedName != null) {
      return;
    }

    final geocoder = LocationGeocodingService.instance;
    final needsLookup = widget.latitude != null && widget.longitude != null
        ? _raw.isEmpty || geocoder.looksLikeCoordinates(_raw)
        : geocoder.looksLikeCoordinates(_raw);

    if (!needsLookup) {
      setState(() {
        _resolvedName = _raw;
        _resolvedLanguageCode = languageCode;
      });
      return;
    }

    _resolveInBackground(languageCode);
  }

  Future<void> _resolveInBackground(String languageCode) async {
    if (_isResolving) return;
    _isResolving = true;

    final name = await LocationGeocodingService.instance.displayNameFor(
      widget.location,
      latitude: widget.latitude,
      longitude: widget.longitude,
      languageCode: languageCode,
    );

    if (!mounted) return;
    setState(() {
      _isResolving = false;
      _resolvedLanguageCode = languageCode;
      _resolvedName = name.isNotEmpty
          ? name
          : (_raw.isNotEmpty && !LocationGeocodingService.instance.looksLikeCoordinates(_raw)
              ? _raw
              : 'Location not set'.tr(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final languageCode =
        context.watch<SettingsController>().locationGeocodingLanguage;
    if (_resolvedLanguageCode != languageCode) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _resolveIfNeeded());
    }

    final geocoder = LocationGeocodingService.instance;
    final needsLookup = widget.latitude != null && widget.longitude != null
        ? _raw.isEmpty || geocoder.looksLikeCoordinates(_raw)
        : geocoder.looksLikeCoordinates(_raw);

    // Show address/coords immediately; geocode updates when ready (no blocking spinner).
    final display = _resolvedName ??
        (_raw.isNotEmpty
            ? _raw
            : (needsLookup ? '...' : 'Location not set'.tr(context)));

    return Text(
      display,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      textAlign: widget.textAlign,
    );
  }
}
