import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/event_model.dart';
import '../../models/venue_item_model.dart';
import '../../services/firestore_service.dart';
import '../../services/preferences_service.dart';
import '../../navigation/nav_controller.dart';
import 'add_venue_view.dart';
import '../../widgets/location_display_text.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/create_form_feedback.dart';
import 'package:eventflow/ utils/event_selection_utils.dart';

class VenueScreen extends StatefulWidget {
  const VenueScreen({super.key});

  @override
  State<VenueScreen> createState() => _VenueScreenState();
}

class _VenueScreenState extends State<VenueScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String? _selectedVenueId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firestoreService.ensureNotificationRecordsExist();
    });
  }

  Future<void> _makeCall(String phone) async {
    if (phone.trim().isEmpty) {
      _showMissing('Phone number not set'.tr(context));
      return;
    }
    final clean = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$clean');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) _showMissing('Could not initiate call'.tr(context));
    }
  }

  Future<void> _openWebsite(String website) async {
    if (website.trim().isEmpty) {
      _showMissing('Website not set'.tr(context));
      return;
    }
    var url = website.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) _showMissing('Could not open website'.tr(context));
    }
  }

  Future<void> _openChat(VenueItemModel venue) async {
    final number = venue.chatNumber.replaceAll(RegExp(r'[^\d+]'), '');
    if (number.isEmpty) {
      _showMissing('Chat number not set'.tr(context));
      return;
    }
    final message = Uri.encodeComponent(
      'Hi, I am interested in booking ${venue.title} for our event.',
    );
    final candidates = [
      Uri.parse('whatsapp://send?phone=$number&text=$message'),
      Uri.parse('https://wa.me/$number?text=$message'),
    ];
    for (final uri in candidates) {
      if (await canLaunchUrl(uri) &&
          await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    }
    if (mounted) _showMissing('Could not open WhatsApp chat'.tr(context));
  }

  Future<void> _openGoogleMaps(VenueItemModel venue) async {
    late Uri uri;
    if (venue.latitude != null && venue.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${venue.latitude},${venue.longitude}',
      );
    } else if (venue.location.trim().isNotEmpty) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(venue.location)}',
      );
    } else {
      _showMissing('Location not set'.tr(context));
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) _showMissing('Could not open Google Maps'.tr(context));
    }
  }

  Future<void> _shareVenue(VenueItemModel venue) async {
    final text =
        '${venue.title}\n${venue.location}\n${venue.phone.isNotEmpty ? venue.phone : ''}';
    final uri = Uri.parse(
      'mailto:?subject=${Uri.encodeComponent(venue.title)}&body=${Uri.encodeComponent(text)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showMissing(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddVenue({VenueItemModel? venue, String? eventId}) async {
    var resolvedEventId = eventId ?? FirestoreService.cachedActiveEventId;
    if (resolvedEventId == null || resolvedEventId.isEmpty) {
      try {
        resolvedEventId = await _firestoreService.requireActiveEventId();
      } catch (_) {
        resolvedEventId = null;
      }
    }

    if (venue == null && resolvedEventId != null && resolvedEventId.isNotEmpty) {
      final event = await _firestoreService.getEventById(resolvedEventId);
      if (event != null) {
        venue = _firestoreService.venueFallbackFromEvent(event);
        final fromDb =
            await _firestoreService.fetchVenueForEvent(resolvedEventId);
        if (venue != null && fromDb != null) {
          venue = fromDb.combineWith(venue);
        } else if (fromDb != null) {
          venue = fromDb;
        }
      }
    }

    if (!mounted) return;

    await openCreateFormAndShowSuccess(
      context,
      AddVenueView(
        venue: venue,
        eventId: resolvedEventId,
        isEditMode: venue != null,
      ),
    );
  }

  void _goBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      context.read<NavController>().changeTab(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: StreamBuilder<List<EventModel>>(
        stream: _firestoreService.getEventsStream(),
        builder: (context, eventSnapshot) {
          final events = eventSnapshot.data ?? [];
          final prefs = PreferencesService.instance;
          final activeEvent = resolveActiveEvent(events, prefs);
          if (activeEvent != null) {
            syncSelectedEventId(activeEvent, prefs);
          }
          final eventDate = activeEvent?.date ?? 'TBD';
          final activeEventId = activeEvent?.id;

          return StreamBuilder<List<VenueItemModel>>(
            stream: _firestoreService.getVenueItemsStream(
              eventId: activeEventId,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final venues = snapshot.data ?? [];
              VenueItemModel? venue;
              if (venues.isNotEmpty) {
                _selectedVenueId ??= venues.first.id;
                venue = venues.firstWhere(
                  (v) => v.id == _selectedVenueId,
                  orElse: () => venues.first,
                );
              } else if (activeEvent != null) {
                final fallback =
                    _firestoreService.venueFallbackFromEvent(activeEvent);
                if (fallback != null) {
                  venue = fallback;
                  _selectedVenueId ??= fallback.id;
                }
              }

              if (venue == null) {
                return _buildEmptyState(eventId: activeEventId);
              }

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  _buildHeroSliver(venue, eventDate: eventDate),
                  SliverToBoxAdapter(
                    child: _buildContent(
                      venue,
                      venues.isNotEmpty ? venues : [venue],
                      eventDate: eventDate,
                      eventId: activeEventId,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({String? eventId}) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [_circleIconButton(Icons.arrow_back, _goBack)],
            ),
          ),
          const Spacer(),
          Icon(Icons.domain_outlined, size: 72, color: Color(0xFF7C3AF5)),
          const SizedBox(height: 16),
          Text(
            'No venue items yet'.tr(context),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your event venue with contact and booking details.'.tr(
              context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.subtitleColor),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _openAddVenue(eventId: eventId),
            icon: const Icon(Icons.add),
            label: Text('Add Venue'.tr(context)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AF5),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            ),
          ),
          const Spacer(flex: 2),
        ],
      ),
    );
  }

  Widget _buildHeroSliver(VenueItemModel venue, {required String eventDate}) {
    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      stretch: true,
      backgroundColor: const Color(0xFF4C1D95),
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: _circleIconButton(Icons.arrow_back, _goBack),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _circleIconButton(
            Icons.share_outlined,
            () => _shareVenue(venue),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (venue.imageUrl != null && venue.imageUrl!.isNotEmpty)
              Image.network(
                venue.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _heroPlaceholder(),
              )
            else
              _heroPlaceholder(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _badge(venue.category.toUpperCase(), const Color(0x66FFFFFF)),
                  const SizedBox(height: 12),
                  Text(
                    venue.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  if (eventDate.trim().isNotEmpty &&
                      eventDate.trim().toUpperCase() != 'TBD') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.event,
                          color: Colors.white.withValues(alpha: 0.9),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            eventDate,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF5B21B6), Color(0xFF4C1D95)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.domain, color: Colors.white24, size: 80),
      ),
    );
  }

  Widget _badge(String text, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildContent(
    VenueItemModel venue,
    List<VenueItemModel> venues, {
    required String eventDate,
    String? eventId,
  }) {
    return Transform.translate(
      offset: const Offset(0, -20),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF8FAFC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (venues.length > 1) ...[
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: venues.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final v = venues[index];
                      final selected = v.id == venue.id;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedVenueId = v.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF4C1D95)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            v.title,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF7C3AED),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
              _buildActionRow(venue),
              const SizedBox(height: 28),
              Text(
                'Venue Info'.tr(context),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF3B0764),
                ),
              ),
              const SizedBox(height: 16),
              if (eventDate.trim().isNotEmpty &&
                  eventDate.trim().toUpperCase() != 'TBD')
                _infoCard(
                  icon: Icons.event_outlined,
                  iconBg: const Color(0xFFFDF2F8),
                  iconColor: const Color(0xFFEC4899),
                  label: 'EVENT DATE & TIME'.tr(context),
                  value: eventDate,
                ),
              if (venue.location.isNotEmpty ||
                  (venue.latitude != null && venue.longitude != null))
                _infoCard(
                  icon: Icons.location_on_outlined,
                  iconBg: const Color(0xFFF3E8FF),
                  iconColor: const Color(0xFF7C3AF5),
                  label: 'ADDRESS'.tr(context),
                  valueWidget: LocationDisplayText(
                    location: venue.location,
                    latitude: venue.latitude,
                    longitude: venue.longitude,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF3B0764),
                    ),
                    maxLines: 3,
                  ),
                ),
              if (venue.capacity > 0)
                _infoCard(
                  icon: Icons.groups_outlined,
                  iconBg: const Color(0xFFF5F3FF),
                  iconColor: const Color(0xFF8B5CF6),
                  label: 'CAPACITY'.tr(context),
                  value: 'Max ${venue.capacity} ${'Guests'.tr(context)}',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      venue.displayCapacityTier,
                      style: const TextStyle(
                        color: Color(0xFF7C3AF5),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              if (venue.phone.isNotEmpty)
                _infoCard(
                  icon: Icons.phone_outlined,
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: const Color(0xFF10B981),
                  label: 'CONTACT NUMBER'.tr(context),
                  value: venue.phone,
                ),
              const SizedBox(height: 28),
              Text(
                'Location'.tr(context),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF3B0764),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Explore the neighborhood'.tr(context),
                style: TextStyle(color: context.subtitleColor, fontSize: 14),
              ),
              const SizedBox(height: 16),
              _buildMapSection(venue),
              const SizedBox(height: 12),
              _buildGoogleMapsCard(venue),
              IconButton(
                onPressed: () => _openAddVenue(
                  venue: venue,
                  eventId: eventId,
                ),
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit Venue'.tr(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionRow(VenueItemModel venue) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _actionButton(
          icon: Icons.phone,
          label: 'CALL'.tr(context),
          bg: const Color(0xFFF3E8FF),
          color: const Color(0xFF7C3AF5),
          onTap: () => _makeCall(venue.phone),
        ),
        _actionButton(
          icon: Icons.language,
          label: 'WEB'.tr(context),
          bg: const Color(0xFFFDF2F8),
          color: const Color(0xFFEC4899),
          onTap: () => _openWebsite(venue.website),
        ),
        _actionButton(
          icon: Icons.chat_bubble_outline,
          label: 'CHAT'.tr(context),
          bg: const Color(0xFFFFF7ED),
          color: const Color(0xFFF97316),
          onTap: () => _openChat(venue),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: Color(0xFF7C3AED),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    String? value,
    Widget? valueWidget,
    Widget? trailing,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Color(0xFFA78BFA),
                  ),
                ),
                const SizedBox(height: 4),
                valueWidget ??
                    Text(
                      value ?? '',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF3B0764),
                        height: 1.35,
                      ),
                    ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildMapSection(VenueItemModel venue) {
    if (venue.latitude != null && venue.longitude != null) {
      final point = LatLng(venue.latitude!, venue.longitude!);
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 180,
          child: FlutterMap(
            options: MapOptions(
              initialCenter: point,
              initialZoom: 14,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.location_pin,
                      color: Color(0xFF7C3AF5),
                      size: 40,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.map_outlined, size: 48, color: Color(0xFFA78BFA)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: venue.location.isNotEmpty
                ? LocationDisplayText(
                    location: venue.location,
                    latitude: venue.latitude,
                    longitude: venue.longitude,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF7C3AED)),
                    maxLines: 3,
                  )
                : Text(
                    'Add address to see map'.tr(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF7C3AED)),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleMapsCard(VenueItemModel venue) {
    return GestureDetector(
      onTap: () => _openGoogleMaps(venue),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.map, color: Color(0xFF4285F4), size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Open in Google Maps'.tr(context),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Color(0xFF3B0764),
                    ),
                  ),
                  Text(
                    'Get directions, traffic & more'.tr(context),
                    style: TextStyle(
                      fontSize: 13,
                      color: context.subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: context.subtitleColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleIconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withValues(alpha: 0.12),
              blurRadius: 8,
            ),
          ],
        ),
        child: Icon(icon, color: const Color(0xFF3B0764), size: 20),
      ),
    );
  }
}
