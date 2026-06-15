import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/app_colors.dart';
import 'package:intl/intl.dart';
import '../../models/event_model.dart';
import '../../models/venue_item_model.dart';
import '../../services/firestore_service.dart';
import '../../MV/settings_controller.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/create_form_save.dart';
import '../venue/add_venue_view.dart';

class CreateEventScreen extends StatefulWidget {
  final EventModel? event;

  const CreateEventScreen({super.key, this.event});

  bool get isEditingExisting => event != null;

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _guestsController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();

  VenueItemModel? _selectedVenue;

  String _selectedEventType = 'Wedding';

  static const _eventTypeLabels = ['Wedding', 'Party', 'Conference'];

  void _selectEventType(String label) {
    setState(() {
      _selectedEventType = label;
      final currentTitle = _titleController.text.trim();
      if (currentTitle.isEmpty || _eventTypeLabels.contains(currentTitle)) {
        _titleController.text = label;
      }
    });
  }
  bool _isLoading = false;
  bool _isFormEditable = true;
  bool _isLoadingEvent = false;
  EventModel? _existingEvent;
  String _baselineVenueLocation = '';

  bool get _hasExistingEvent => _existingEvent != null;

  VenueItemModel? _venueFallbackFromEvent() {
    final event = _existingEvent;
    if (event == null) return null;
    if (event.venueId.isEmpty &&
        event.venueName.isEmpty &&
        event.location.isEmpty) {
      return null;
    }
    return VenueItemModel(
      id: event.venueId,
      title: event.venueName.isNotEmpty ? event.venueName : 'Venue',
      location: event.location,
      status: 'pending',
    );
  }

  VenueItemModel? get _displayVenue => _selectedVenue ?? _venueFallbackFromEvent();

  String get _venueLocationLabel {
    final venue = _displayVenue;
    if (venue != null && venue.location.trim().isNotEmpty) {
      return venue.location.trim();
    }
    return _existingEvent?.location.trim() ?? '';
  }

  VenueItemModel? _venueSeedForEdit() {
    final venue = _displayVenue;
    final fallback = _venueFallbackFromEvent();
    if (venue == null) return fallback;
    if (fallback == null) return venue;
    return venue.combineWith(fallback);
  }

  bool get _isEditingVenue =>
      _displayVenue != null ||
      (_existingEvent != null &&
          (_existingEvent!.venueId.isNotEmpty ||
              _existingEvent!.venueName.isNotEmpty ||
              _existingEvent!.location.isNotEmpty));

  @override
  void initState() {
    super.initState();
    if (widget.event != null) {
      _existingEvent = widget.event;
      _applyEventToForm(widget.event!);
      _isFormEditable = false;
      _loadVenueForEvent(widget.event!);
    } else {
      _loadExistingEvent();
    }
  }

  Future<void> _loadVenueForEvent(EventModel event) async {
    VenueItemModel? byId;
    VenueItemModel? byEvent;

    if (event.venueId.isNotEmpty) {
      byId = await _firestoreService.getVenueById(
        event.venueId,
        preferServer: true,
      );
    }
    byEvent = await _firestoreService.fetchVenueForEvent(event.id);

    VenueItemModel? venue;
    if (byId != null && byEvent != null) {
      venue = byId.combineWith(byEvent);
    } else {
      venue = byId ?? byEvent;
    }

    if (venue != null) {
      final fallback = VenueItemModel(
        id: event.venueId,
        title: event.venueName.isNotEmpty ? event.venueName : 'Venue',
        location: event.location,
        status: 'pending',
      );
      venue = venue.combineWith(fallback);
    }

    if (!mounted) return;
    if (venue != null) {
      setState(() => _selectedVenue = venue);
      _syncBaselineVenueLocation();
    } else if (event.venueName.isNotEmpty || event.location.isNotEmpty) {
      setState(() {
        _selectedVenue = VenueItemModel(
          id: event.venueId,
          title: event.venueName.isNotEmpty ? event.venueName : 'Venue',
          location: event.location,
          status: 'pending',
        );
      });
      _syncBaselineVenueLocation();
    }
  }

  Future<void> _loadExistingEvent() async {
    setState(() => _isLoadingEvent = true);
    try {
      final event = await _firestoreService.fetchActiveEvent();
      if (!mounted || event == null) return;

      _applyEventToForm(event);
      setState(() {
        _existingEvent = event;
        _isFormEditable = false;
      });
      await _loadVenueForEvent(event);
    } catch (e, stack) {
      debugPrint('_loadExistingEvent failed: $e\n$stack');
    } finally {
      if (mounted) setState(() => _isLoadingEvent = false);
    }
  }

  void _syncBaselineVenueLocation() {
    _baselineVenueLocation =
        _displayVenue?.location.trim() ?? _existingEvent?.location.trim() ?? '';
  }

  void _applyEventToForm(EventModel event) {
    _titleController.text = event.title;
    _dateController.text = event.date;
    _guestsController.text =
        event.totalGuests > 0 ? event.totalGuests.toString() : '';
    _budgetController.text =
        event.budget > 0 ? event.budget.toStringAsFixed(0) : '';
    if (_eventTypeLabels.contains(event.title)) {
      _selectedEventType = event.title;
    }
    _syncBaselineVenueLocation();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _dateController.dispose();
    _guestsController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Color(0xFFA855F7), // header background color
              onPrimary: context.cardColor, // header text color
              onSurface: AppColors.textPrimary, // body text color
            ),
          ),
          child: child!,
        );
      },
    );

    if (date != null && mounted) {
      final TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: Color(0xFFA855F7),
                onPrimary: context.cardColor,
                onSurface: AppColors.textPrimary,
              ),
            ),
            child: child!,
          );
        },
      );

      if (time != null) {
        final DateTime fullDateTime = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
        setState(() {
          _dateController.text = DateFormat(
            'MMM d, yyyy - h:mm a',
          ).format(fullDateTime);
        });
      }
    }
  }

  Future<void> _openAddVenue() async {
    if (_hasExistingEvent && !_isFormEditable) {
      if (_displayVenue != null) {
        _showVenueDetails();
      }
      return;
    }

    final seed = _venueSeedForEdit();

    if (!mounted) return;

    final result = await Navigator.push<VenueItemModel>(
      context,
      MaterialPageRoute(
        builder: (context) => AddVenueView(
          venue: seed,
          returnOnSave: true,
          eventId: _existingEvent?.id ?? FirestoreService.cachedActiveEventId,
          isEditMode: seed != null || _hasExistingEvent,
        ),
      ),
    );

    if (result != null && mounted) {
      var venue = result;
      if (venue.id.isNotEmpty) {
        final fresh = await _firestoreService.getVenueById(
          venue.id,
          preferServer: true,
        );
        if (fresh != null) {
          venue = fresh.combineWith(venue);
        }
      }
      if (_existingEvent != null && venue.location.isNotEmpty) {
        FirestoreService.rememberActiveEvent(
          _existingEvent!.id,
          title: _existingEvent!.title,
          location: venue.location,
        );
      }
      setState(() {
        _selectedVenue = venue;
        if (_existingEvent != null) {
          _existingEvent = EventModel(
            id: _existingEvent!.id,
            title: _titleController.text.trim(),
            date: _dateController.text.trim(),
            location: venue.location.isNotEmpty
                ? venue.location
                : _existingEvent!.location,
            totalGuests: int.tryParse(_guestsController.text.trim()) ??
                _existingEvent!.totalGuests,
            budget: double.tryParse(_budgetController.text.trim()) ??
                _existingEvent!.budget,
            invitationMessage: _existingEvent!.invitationMessage,
            venueId: venue.id.isNotEmpty
                ? venue.id
                : _existingEvent!.venueId,
            venueName: venue.title,
          );
        }
      });
      _syncBaselineVenueLocation();
    }
  }

  void _showVenueDetails() {
    final venue = _displayVenue;
    if (venue == null) return;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Venue Details'.tr(context)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _venueDetailRow('Title'.tr(context), venue.title),
              _venueDetailRow(
                'Location'.tr(context),
                _venueLocationLabel.isNotEmpty
                    ? _venueLocationLabel
                    : venue.location,
              ),
              if (venue.category.isNotEmpty)
                _venueDetailRow('Category'.tr(context), venue.category),
              if (venue.phone.isNotEmpty)
                _venueDetailRow('Phone'.tr(context), venue.phone),
              if (venue.whatsapp.isNotEmpty)
                _venueDetailRow('WhatsApp'.tr(context), venue.whatsapp),
              if (venue.capacity > 0)
                _venueDetailRow('Capacity'.tr(context), '${venue.capacity}'),
              if (venue.notes.isNotEmpty)
                _venueDetailRow('Notes'.tr(context), venue.notes),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Close'.tr(context)),
          ),
        ],
      ),
    );
  }

  Widget _venueDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF7C3AED),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF3B0764),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVenueSection() {
    final venue = _displayVenue;
    if (venue == null) {
      return GestureDetector(
        onTap: _openAddVenue,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9D5FF), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Color(0xFF7C3AF5).withOpacity(
                  context.isDarkMode ? 0.2 : 0.05,
                ),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E8FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.domain_add,
                  color: Color(0xFF7C3AF5),
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Add Venue'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF3B0764),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap to add venue details'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF7C3AED),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9D5FF)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withOpacity(
              context.isDarkMode ? 0.2 : 0.05,
            ),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.domain,
              color: Color(0xFF7C3AF5),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  venue.title,
                  style: const TextStyle(
                    color: Color(0xFF3B0764),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFF7C3AED),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _venueLocationLabel.isNotEmpty
                            ? _venueLocationLabel
                            : 'No location set'.tr(context),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _venueLocationLabel.isNotEmpty
                              ? const Color(0xFF7C3AED)
                              : const Color(0xFFA78BFA),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ),
                    if (_isFormEditable) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: _openAddVenue,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: const Icon(
                          Icons.edit,
                          color: Color(0xFF7C3AF5),
                          size: 20,
                        ),
                        tooltip: 'Edit Venue'.tr(context),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (!_isFormEditable)
            IconButton(
              onPressed: _showVenueDetails,
              icon: const Icon(
                Icons.info_outline,
                color: Color(0xFF7C3AF5),
                size: 22,
              ),
              tooltip: 'Venue Details'.tr(context),
            ),
        ],
      ),
    );
  }

  Future<void> _saveEvent() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    var venue = _selectedVenue ?? _venueFallbackFromEvent();
    if (venue == null) {
      showCreateFormErrorSnackBar(
        context,
        'Please add a venue'.tr(context),
      );
      return;
    }

    if (_hasExistingEvent) {
      if (_existingEvent!.id.isEmpty) {
        showCreateFormErrorSnackBar(
          context,
          StateError('Could not save event. Please reopen this screen.'),
        );
        return;
      }
    }

    if (!mounted) return;

    var venueToSave = venue;
    var eventToUpdate = _existingEvent;
    var isUpdate = _hasExistingEvent;

    if (!isUpdate) {
      final existing = await _firestoreService.fetchActiveEvent();
      if (existing != null) {
        eventToUpdate = existing;
        isUpdate = true;
      }
    }

    if (isUpdate &&
        venueToSave.id.isEmpty &&
        eventToUpdate != null &&
        eventToUpdate.venueId.isNotEmpty) {
      venueToSave = venueToSave.copyWith(id: eventToUpdate.venueId);
    }

    if (isUpdate) {
      if (eventToUpdate == null || eventToUpdate.id.isEmpty) {
        showCreateFormErrorSnackBar(
          context,
          StateError('Could not save event. Please reopen this screen.'),
        );
        return;
      }

      EventModel? freshEvent;
      try {
        freshEvent = await _firestoreService
            .getEventById(eventToUpdate.id)
            .timeout(const Duration(seconds: 8));
      } on TimeoutException {
        freshEvent = eventToUpdate;
      }
      if (freshEvent == null) {
        showCreateFormErrorSnackBar(
          context,
          StateError('Event not found in Firebase. Please try again.'),
        );
        return;
      }
      eventToUpdate = freshEvent;

      if (venueToSave.id.isEmpty && eventToUpdate.venueId.isNotEmpty) {
        venueToSave = venueToSave.copyWith(id: eventToUpdate.venueId);
      }

      await completeCreateFormSave(
        context,
        setLoading: (loading) => setState(() => _isLoading = loading),
        successMessage: CreateFormMessages.eventUpdated,
        save: () async {
          await _firestoreService.saveEventWithVenue(
            existingEvent: eventToUpdate,
            venue: venueToSave,
            title: _titleController.text.trim(),
            date: _dateController.text.trim(),
            totalGuests: int.tryParse(_guestsController.text.trim()) ?? 0,
            budget: double.tryParse(_budgetController.text.trim()) ?? 0.0,
            baselineVenueLocation: _baselineVenueLocation,
          );
        },
      );
      return;
    }

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isLoading = loading),
      successMessage: CreateFormMessages.eventCreated,
      save: () async {
        await _firestoreService.saveEventWithVenue(
          existingEvent: null,
          venue: venueToSave,
          title: _titleController.text.trim(),
          date: _dateController.text.trim(),
          totalGuests: int.tryParse(_guestsController.text.trim()) ?? 0,
          budget: double.tryParse(_budgetController.text.trim()) ?? 0.0,
        );
      },
    );
  }

  Future<void> _confirmDeleteEvent() async {
    if (!_hasExistingEvent || _isLoading) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Are you sure?'.tr(context)),
        content: Text(
          'This event will be permanently deleted.'.tr(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel'.tr(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Delete'.tr(context),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      await _firestoreService
          .deleteEvent(_existingEvent!.id)
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      // Delete may have succeeded even if ack timed out.
    } catch (e) {
      if (!mounted) return;
      showCreateFormErrorSnackBar(context, e);
      setState(() => _isLoading = false);
      return;
    }

    if (!mounted) return;
    Navigator.pop(context, CreateFormMessages.eventDeleted);
  }

  void _enableEditing() {
    setState(() {
      _isFormEditable = true;
      _syncBaselineVenueLocation();
    });
  }

  Widget _buildEventOptionsMenu() {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      offset: const Offset(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: context.cardColor,
      onSelected: (value) {
        if (value == 'edit') {
          _enableEditing();
        } else if (value == 'delete') {
          _confirmDeleteEvent();
        }
      },
      itemBuilder: (menuContext) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit, color: Color(0xFF7C3AF5), size: 20),
              const SizedBox(width: 12),
              Text('Edit Event'.tr(context)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Icons.delete_outline, color: Colors.red, size: 20),
              const SizedBox(width: 12),
              Text(
                'Delete Event'.tr(context),
                style: const TextStyle(color: Colors.red),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.cardColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withOpacity(
                context.isDarkMode ? 0.2 : 0.05,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.more_vert,
          size: 20,
          color: Color(0xFF475569),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = context.watch<SettingsController>().currencySymbol;

    if (_isLoadingEvent) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF7C3AF5)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Custom AppBar
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(
                                  0xFF7C3AF5,
                                ).withOpacity(context.isDarkMode ? 0.2 : 0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 18,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _hasExistingEvent
                              ? 'Edit Event Details'.tr(context)
                              : 'New Event'.tr(context),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF3B0764),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (_hasExistingEvent)
                        _buildEventOptionsMenu()
                      else
                        const SizedBox(width: 44),
                    ],
                  ),
                  const SizedBox(height: 32),

                  if (!_hasExistingEvent) ...[
                  Text(
                    "Let's create an".tr(context),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3B0764),
                      height: 1.1,
                    ),
                  ),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ).createShader(bounds),
                    child: Text(
                      "unforgettable\nexperience".tr(context),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: context.cardColor,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Fill in the details below'.tr(context),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF7C3AED),
                    ),
                  ),
                  ] else
                    Text(
                      'Fill in the details below'.tr(context),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  const SizedBox(height: 32),

                  AbsorbPointer(
                    absorbing: !_isFormEditable,
                    child: Opacity(
                      opacity: _isFormEditable ? 1 : 0.65,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                  // Event Name
                  _buildLabel('EVENT NAME'),
                  _buildTextField(
                    controller: _titleController,
                    hint: 'e.g., Summer Music Festival',
                    validator: (value) =>
                        value!.isEmpty ? 'Title is required'.tr(context) : null,
                  ),
                  const SizedBox(height: 24),

                  // Event Type
                  _buildLabel('EVENT TYPE'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildTypeChip('Wedding', Icons.celebration),
                        const SizedBox(width: 12),
                        _buildTypeChip('Party', Icons.cake),
                        const SizedBox(width: 12),
                        _buildTypeChip('Conference', Icons.mic),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Date & Time
                  _buildLabel('DATE & TIME'),
                  GestureDetector(
                    onTap: _pickDateTime,
                    child: AbsorbPointer(
                      child: _buildTextField(
                        controller: _dateController,
                        hint: 'Select date and time',
                        icon: Icons.calendar_today,
                        iconColor: const Color(0xFFA855F7),
                        validator: (value) => value!.isEmpty
                            ? 'Date is required'.tr(context)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),

                  // Venue (tap opens edit when event is in edit mode)
                  _buildLabel('VENUE'),
                  _buildVenueSection(),
                  const SizedBox(height: 24),

                  AbsorbPointer(
                    absorbing: !_isFormEditable,
                    child: Opacity(
                      opacity: _isFormEditable ? 1 : 0.65,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                  // Additional Dashboard Requirements (Guests & Budget)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('TOTAL GUESTS'),
                            _buildTextField(
                              controller: _guestsController,
                              hint: 'e.g., 200',
                              keyboardType: TextInputType.number,
                              validator: (value) => value!.isEmpty
                                  ? 'Required'.tr(context)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('BUDGET ($currencySymbol)'),
                            _buildTextField(
                              controller: _budgetController,
                              hint: 'e.g., 5000',
                              keyboardType: TextInputType.number,
                              validator: (value) => value!.isEmpty
                                  ? 'Required'.tr(context)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),

                  if (_isFormEditable)
                  // Create / Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFA855F7),
                            Color(0xFFC084FC),
                          ], // Purple Gradient
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFA855F7).withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveEvent,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: _isLoading
                            ? CircularProgressIndicator(
                                color: context.cardColor,
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _hasExistingEvent
                                        ? 'Save Changes'.tr(context)
                                        : 'Create Event'.tr(context),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: context.cardColor,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_forward,
                                    color: context.cardColor,
                                    size: 20,
                                  ),
                                ],
                              ),
                      ),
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
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4.0),
      child: Text(
        text.tr(context),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFF4C1D95),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildTypeChip(String label, IconData icon) {
    final isSelected = _selectedEventType == label;
    return GestureDetector(
      onTap: () => _selectEventType(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFA855F7) : context.cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (!isSelected)
              BoxShadow(
                color: Color(0xFF7C3AF5).withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? context.cardColor : context.subtitleColor,
            ),
            const SizedBox(width: 8),
            Text(
              label.tr(context),
              style: TextStyle(
                color: isSelected ? context.cardColor : context.textColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    Color? iconColor,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        style: const TextStyle(
          color: Color(0xFF3B0764),
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint.tr(context),
          hintStyle: const TextStyle(
            color: Color(0xFFA78BFA),
            fontWeight: FontWeight.normal,
          ),
          prefixIcon: icon != null
              ? Container(
                  padding: const EdgeInsets.all(14),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: iconColor?.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: iconColor, size: 16),
                  ),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 20,
          ),
        ),
      ),
    );
  }
}
