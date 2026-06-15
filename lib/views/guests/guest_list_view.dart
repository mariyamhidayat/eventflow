import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/guest_model.dart';
import '../../models/event_model.dart';
import '../../services/firestore_service.dart';
import '../../services/preferences_service.dart';
import '../../ utils/event_selection_utils.dart';
import 'add_guest_view.dart';
import '../../ utils/create_form_feedback.dart';
import 'package:provider/provider.dart';
import '../../navigation/nav_controller.dart';

class GuestScreen extends StatefulWidget {
  const GuestScreen({super.key});

  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();

  late final Stream<List<EventModel>> _eventsStream;
  late final Stream<List<GuestModel>> _guestsStream;

  String _selectedFilter = 'All'; // 'All', 'Pending', 'Accepted', 'Declined'
  String _searchQuery = '';
  final Set<String> _processingGuests = {};

  @override
  void initState() {
    super.initState();
    _eventsStream = _firestoreService.getEventsStream();
    _guestsStream = _firestoreService.getGuestsStream();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text;
    if (query == _searchQuery) return;
    setState(() => _searchQuery = query);
  }

  bool _matchesSearch(GuestModel guest) {
    if (_searchQuery.trim().isEmpty) return true;
    final q = _searchQuery.toLowerCase().trim();
    return guest.name.toLowerCase().contains(q) ||
        guest.category.toLowerCase().contains(q) ||
        (guest.dietaryRequirements?.toLowerCase().contains(q) ?? false);
  }

  Future<void> _toggleGuestConfirm(GuestModel guest) async {
    if (_processingGuests.contains(guest.id)) return;
    setState(() => _processingGuests.add(guest.id));
    try {
      if (guest.status.toLowerCase() == 'accepted') {
        await _firestoreService.updateGuestStatus(guest.id, 'pending');
      } else {
        await _firestoreService.acceptGuestById(guest.id);
      }
    } finally {
      if (mounted) setState(() => _processingGuests.remove(guest.id));
    }
  }

  Future<void> _declineGuest(GuestModel guest) async {
    if (_processingGuests.contains(guest.id)) return;
    setState(() => _processingGuests.add(guest.id));
    try {
      await _firestoreService.declineGuestById(guest.id);
    } finally {
      if (mounted) setState(() => _processingGuests.remove(guest.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      floatingActionButton: Container(
        height: 64,
        width: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF8A4DFF), Color(0xFF6B21FF)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6B21FF).withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FloatingActionButton(
          heroTag: 'fab-guests',
          onPressed: () {
            final eventId =
                FirestoreService.cachedActiveEventId ??
                PreferencesService.instance.getSelectedEventId();
            openCreateFormAndShowSuccess(
              context,
              AddGuestScreen(eventId: eventId),
            );
          },
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Icon(Icons.add, color: context.cardColor, size: 32),
        ),
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventsStream,
        builder: (context, eventSnapshot) {
          final events = eventSnapshot.data ?? [];
          final activeEvent = resolveActiveEvent(
            events,
            PreferencesService.instance,
          );
          final int targetGuests = activeEvent?.totalGuests ?? 0;
          final showEventLoading =
              eventSnapshot.connectionState == ConnectionState.waiting &&
              !eventSnapshot.hasData;

          return StreamBuilder<List<GuestModel>>(
            stream: _guestsStream,
            builder: (context, snapshot) {
              final showGuestLoading =
                  snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData;

              if (showEventLoading || showGuestLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text('Error: ${snapshot.error}'.tr(context)),
                );
              }

              final allGuests = snapshot.data ?? [];

              final displayGuests = allGuests.where((guest) {
                if (!_matchesSearch(guest)) return false;
                if (_selectedFilter == 'All') return true;
                return guest.status.toLowerCase() ==
                    _selectedFilter.toLowerCase();
              }).toList();

              final pendingGuests = displayGuests
                  .where((g) => g.status.toLowerCase() == 'pending')
                  .toList();
              final acceptedGuests = displayGuests
                  .where((g) => g.status.toLowerCase() == 'accepted')
                  .toList();
              final declinedGuests = displayGuests
                  .where((g) => g.status.toLowerCase() == 'declined')
                  .toList();

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildHeader(allGuests.length, targetGuests),
                  ),
                  SliverToBoxAdapter(child: _buildSearchBar()),
                  SliverToBoxAdapter(child: _buildFilterChips()),
                  if (displayGuests.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            _searchQuery.trim().isNotEmpty
                                ? 'No guests match your search'.tr(context)
                                : 'No guests yet'.tr(context),
                            style: TextStyle(color: context.subtitleColor),
                          ),
                        ),
                      ),
                    ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Pending')
                    if (pendingGuests.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          'WAITING FOR REPLY',
                          const Color(0xFFFBBF24),
                        ),
                      ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Pending')
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            _buildGuestCard(
                              pendingGuests[index],
                              showCircleToggle: _selectedFilter == 'All',
                            ),
                        childCount: pendingGuests.length,
                      ),
                    ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Accepted')
                    if (acceptedGuests.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          'CONFIRMED GUESTS',
                          const Color(0xFF10B981),
                        ),
                      ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Accepted')
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            _buildGuestCard(
                              acceptedGuests[index],
                              showCircleToggle: _selectedFilter == 'All',
                            ),
                        childCount: acceptedGuests.length,
                      ),
                    ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Declined')
                    if (declinedGuests.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          'CANNOT ATTEND',
                          const Color(0xFFEF4444),
                        ),
                      ),
                  if (_selectedFilter == 'All' || _selectedFilter == 'Declined')
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            _buildGuestCard(
                              declinedGuests[index],
                              showCircleToggle: _selectedFilter == 'All',
                            ),
                        childCount: declinedGuests.length,
                      ),
                    ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 100), // Bottom padding for FAB
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeader(int totalGuests, int targetGuests) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFEBE6FC), // Light purple background top
            Color(0xFFFAFAFC), // Fades to white background
          ],
          stops: [0.0, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row (Back button & Add Guest)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        context.read<NavController>().changeTab(0);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back,
                        color: Color(0xFF4C1D95),
                        size: 20,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      final eventId =
                          FirestoreService.cachedActiveEventId ??
                          PreferencesService.instance.getSelectedEventId();
                      openCreateFormAndShowSuccess(
                        context,
                        AddGuestScreen(eventId: eventId),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.add, color: Color(0xFF6B21FF), size: 18),
                          SizedBox(width: 4),
                          Text(
                            'Add Guest'.tr(context),
                            style: TextStyle(
                              color: Color(0xFF6B21FF),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              // Title and Count
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Guest'.tr(context),
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF3B0764),
                          height: 1.0,
                        ),
                      ),
                      Text(
                        'List'.tr(context),
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF6B21FF),
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$totalGuests / $targetGuests',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF4C1D95),
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'INVITED / TARGET'.tr(context),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Find a guest...'.tr(context),
            hintStyle: const TextStyle(color: Color(0xFFA78BFA), fontSize: 15),
            prefixIcon: const Icon(Icons.search, color: Color(0xFFA78BFA)),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Color(0xFFA78BFA)),
                    onPressed: () {
                      _searchController.clear();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = ['All', 'Pending', 'Accepted', 'Declined'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: filters.map((filter) {
            bool isSelected = _selectedFilter == filter;
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? context.textColor : context.cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isSelected
                          ? context.textColor
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Text(
                    filter.tr(context),
                    style: TextStyle(
                      color: isSelected ? context.cardColor : context.iconColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color dotColor) {
    return Padding(
      padding: const EdgeInsets.only(left: 24, right: 24, bottom: 16, top: 8),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              border: Border.all(color: dotColor.withOpacity(0.2), width: 3),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title.tr(context),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
              color: Color(0xFF7C3AED),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestCard(
    GuestModel guest, {
    bool showCircleToggle = true,
  }) {
    final status = guest.status.toLowerCase();
    final isPending = status == 'pending';
    final isAccepted = status == 'accepted';
    final isDeclined = status == 'declined';
    final isProcessing = _processingGuests.contains(guest.id);

    Color borderColor;
    if (isAccepted) {
      borderColor = const Color(0xFF10B981);
    } else if (isDeclined) {
      borderColor = const Color(0xFFEF4444);
    } else {
      borderColor = const Color(0xFFFBBF24);
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: BoxDecoration(
        color: isDeclined ? const Color(0xFFFAFAFC) : context.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withOpacity(context.isDarkMode ? 0.2 : 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showCircleToggle)
                      GestureDetector(
                        onTap: isProcessing ? null : () => _toggleGuestConfirm(guest),
                        child: Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(right: 16, top: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isAccepted
                                ? const Color(0xFF10B981)
                                : Colors.transparent,
                            border: Border.all(
                              color: isAccepted
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFCBD5E1),
                              width: 2,
                            ),
                          ),
                          child: isAccepted
                              ? const Icon(Icons.check, color: Colors.white, size: 16)
                              : isProcessing
                                  ? const Padding(
                                      padding: EdgeInsets.all(3),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : null,
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            guest.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isDeclined
                                  ? const Color(0xFFA78BFA)
                                  : const Color(0xFF3B0764),
                              decoration: isDeclined
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (guest.dietaryRequirements != null &&
                              guest.dietaryRequirements!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              guest.dietaryRequirements!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _buildTag(guest.category, isDeclined: isDeclined),
                              if (guest.additionalGuests > 0) ...[
                                const SizedBox(width: 6),
                                _buildTag(
                                  '+${guest.additionalGuests} GUEST',
                                  isDeclined: isDeclined,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isAccepted
                                  ? const Color(0xFFECFDF5)
                                  : isDeclined
                                      ? const Color(0xFFFEF2F2)
                                      : const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAccepted
                                  ? 'Confirmed'.tr(context)
                                  : isDeclined
                                      ? 'Declined'.tr(context)
                                      : 'Pending'.tr(context),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isAccepted
                                    ? const Color(0xFF10B981)
                                    : isDeclined
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isPending)
                      IconButton(
                        onPressed: isProcessing
                            ? null
                            : () => _declineGuest(guest),
                        icon: const Icon(
                          Icons.close,
                          color: Color(0xFFA78BFA),
                          size: 20,
                        ),
                        tooltip: 'Decline'.tr(context),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, {required bool isDeclined}) {
    Color bgColor;
    Color textColor;

    String label = text.toUpperCase();

    if (isDeclined) {
      bgColor = const Color(0xFFF1F5F9);
      textColor = context.subtitleColor;
    } else {
      if (label == 'FRIENDS') {
        bgColor = const Color(0xFFEEF2FF);
        textColor = const Color(0xFF7C3AF5);
      } else if (label == 'COLLEAGUE') {
        bgColor = const Color(0xFFFDF2F8);
        textColor = const Color(0xFFDB2777);
      } else if (label == 'FAMILY') {
        bgColor = const Color(0xFFECFEFF);
        textColor = const Color(0xFF9333EA);
      } else if (label == 'VIP') {
        bgColor = const Color(0xFFFFFBEB);
        textColor = const Color(0xFFD97706);
      } else {
        bgColor = const Color(0xFFF1F5F9);
        textColor = context.subtitleColor;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
