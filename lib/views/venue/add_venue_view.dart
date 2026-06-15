import 'package:flutter/material.dart';
import '../../models/venue_item_model.dart';
import '../../models/picked_location.dart';
import '../../services/firestore_service.dart';
import '../../exceptions/event_required_exception.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/create_form_feedback.dart';
import 'package:eventflow/ utils/create_form_save.dart';
import '../events/map_picker_view.dart';

class AddVenueView extends StatefulWidget {
  final VenueItemModel? venue;
  final bool returnOnSave;
  final String? eventId;
  final bool isEditMode;

  const AddVenueView({
    super.key,
    this.venue,
    this.returnOnSave = false,
    this.eventId,
    this.isEditMode = false,
  });

  @override
  State<AddVenueView> createState() => _AddVenueViewState();
}

class _AddVenueViewState extends State<AddVenueView> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();
  bool _isSaving = false;

  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _phoneController;
  late final TextEditingController _whatsappController;
  late final TextEditingController _capacityController;
  late final TextEditingController _notesController;

  String _selectedCategory = 'Wedding Hall';
  double? _latitude;
  double? _longitude;
  String? _resolvedVenueId;
  String _resolvedStatus = 'pending';
  bool _isHydrating = true;

  bool get _isEditing =>
      widget.isEditMode ||
      widget.venue != null ||
      (_resolvedVenueId != null && _resolvedVenueId!.isNotEmpty);

  static const _categories = [
    'Wedding Hall',
    'Banquet Hall',
    'Conference Room',
    'Hotel',
  ];

  @override
  void initState() {
    super.initState();
    _applyVenue(widget.venue);
    _hydrateVenueFromFirestore();
  }

  void _applyVenue(VenueItemModel? v) {
    if (v == null) {
      _titleController = TextEditingController();
      _locationController = TextEditingController();
      _phoneController = TextEditingController();
      _whatsappController = TextEditingController();
      _capacityController = TextEditingController();
      _notesController = TextEditingController();
      return;
    }
    _titleController = TextEditingController(text: v.title);
    _locationController = TextEditingController(text: v.location);
    _phoneController = TextEditingController(text: v.phone);
    _whatsappController = TextEditingController(text: v.whatsapp);
    _capacityController = TextEditingController(
      text: v.capacity > 0 ? v.capacity.toString() : '',
    );
    _notesController = TextEditingController(text: v.notes);
    _latitude = v.latitude;
    _longitude = v.longitude;
    if (v.category.isNotEmpty) {
      final normalized = _normalizeCategory(v.category);
      if (_categories.contains(normalized)) {
        _selectedCategory = normalized;
      }
    }
    if (v.id.isNotEmpty) {
      _resolvedVenueId = v.id;
    }
    if (v.status.isNotEmpty) {
      _resolvedStatus = v.status;
    }
  }

  void _applyVenueToControllers(VenueItemModel v) {
    _titleController.text = v.title;
    _locationController.text = v.location;
    _phoneController.text = v.phone;
    _whatsappController.text = v.whatsapp;
    _capacityController.text = v.capacity > 0 ? v.capacity.toString() : '';
    _notesController.text = v.notes;
    _latitude = v.latitude;
    _longitude = v.longitude;
    _resolvedVenueId = v.id.isNotEmpty ? v.id : _resolvedVenueId;
    if (v.status.isNotEmpty) {
      _resolvedStatus = v.status;
    }
    if (v.category.isNotEmpty) {
      final normalized = _normalizeCategory(v.category);
      if (_categories.contains(normalized)) {
        _selectedCategory = normalized;
      }
    }
  }

  Future<void> _hydrateVenueFromFirestore() async {
    try {
      final seed = widget.venue;
      VenueItemModel? fromDb;

      final id = seed?.id ?? _resolvedVenueId;
      if (id != null && id.isNotEmpty) {
        fromDb = await _firestoreService.getVenueById(id);
      }

      final eventId = await _resolveEventId();
      if (eventId != null && eventId.isNotEmpty) {
        final event = await _firestoreService.getEventById(eventId);
        final eventVenue = event != null
            ? _firestoreService.venueFallbackFromEvent(event)
            : null;
        if (eventVenue != null) {
          fromDb = fromDb != null
              ? fromDb.combineWith(eventVenue)
              : eventVenue;
        }

        final byEvent = await _firestoreService.fetchVenueForEvent(eventId);
        if (byEvent != null) {
          fromDb = fromDb != null
              ? fromDb.combineWith(byEvent)
              : byEvent;
        }
      }

      final VenueItemModel? merged;
      if (fromDb != null && seed != null) {
        merged = fromDb.combineWith(seed);
      } else {
        merged = fromDb ?? seed;
      }

      if (merged != null && mounted) {
        final resolved = merged;
        setState(() {
          _applyVenueToControllers(resolved);
          if (resolved.id.isNotEmpty) {
            _resolvedVenueId = resolved.id;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _isHydrating = false);
    }
  }

  Future<String?> _resolveEventId() async {
    if (widget.eventId != null && widget.eventId!.isNotEmpty) {
      return widget.eventId;
    }
    final cached = FirestoreService.cachedActiveEventId;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      return await _firestoreService.requireActiveEventId();
    } on EventRequiredException {
      return null;
    } catch (_) {
      return FirestoreService.cachedActiveEventId;
    }
  }

  String _normalizeCategory(String value) {
    final lower = value.toLowerCase().replaceAll('_', ' ');
    for (final option in _categories) {
      if (option.toLowerCase() == lower) return option;
    }
    return _categories.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _capacityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  VenueItemModel _buildVenueModel({required String id}) {
    return VenueItemModel(
      id: id,
      title: _titleController.text.trim(),
      location: _locationController.text.trim(),
      status: _resolvedStatus,
      notes: _notesController.text.trim(),
      category: _selectedCategory.toUpperCase(),
      phone: _phoneController.text.trim(),
      whatsapp: _whatsappController.text.trim(),
      capacity: int.tryParse(_capacityController.text.trim()) ?? 0,
      latitude: _latitude,
      longitude: _longitude,
      isFavorite: widget.venue?.isFavorite ?? false,
    );
  }

  Future<void> _pickLocationOnMap() async {
    PickedLocation? initial;
    if (_latitude != null && _longitude != null) {
      initial = PickedLocation(
        address: _locationController.text.trim(),
        latitude: _latitude!,
        longitude: _longitude!,
      );
    }
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (context) => MapPickerScreen(initialLocation: initial),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _locationController.text = result.address;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    }
  }

  String get _existingVenueId => _resolvedVenueId ?? widget.venue?.id ?? '';

  Future<VenueItemModel> _persistVenue({
    required VenueItemModel item,
    required String? eventId,
  }) async {
    if (eventId == null || eventId.isEmpty) {
      throw StateError('Could not save venue. Please create an event first.');
    }

    final venueId = _existingVenueId;
    final seed = venueId.isNotEmpty ? item.copyWith(id: venueId) : item;
    final saved = await _firestoreService.saveVenueLinkedToEvent(
      venue: seed,
      eventId: eventId,
    );
    _resolvedVenueId = saved.id;
    return saved;
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    VenueItemModel? savedVenue;

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isSaving = loading),
      successMessage: _isEditing
          ? CreateFormMessages.venueUpdated
          : CreateFormMessages.venueAdded,
      popResult: widget.returnOnSave ? () => savedVenue : null,
      save: () async {
        var item = _buildVenueModel(id: _existingVenueId);
        final eventId = await _resolveEventId();

        if (widget.returnOnSave) {
          final resolvedEventId = await _resolveEventId();
          if (resolvedEventId == null || resolvedEventId.isEmpty) {
            savedVenue = item;
            return;
          }
          savedVenue = await _persistVenue(
            item: item,
            eventId: resolvedEventId,
          );
          return;
        }

        if (eventId == null || eventId.isEmpty) {
          throw StateError('Could not save venue. Please create an event first.');
        }

        savedVenue = await _persistVenue(item: item, eventId: eventId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit Venue'.tr(context) : 'Add Venue'.tr(context),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF7C3AF5),
          ),
        ),
        backgroundColor: context.bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: context.textColor),
      ),
      body: _isHydrating
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF7C3AF5)),
            )
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
          children: [
            _field('Title'.tr(context), _titleController, required: true),
            _buildLocationField(),
            _buildCategoryDropdown(),
            _field(
              'Phone'.tr(context),
              _phoneController,
              keyboard: TextInputType.phone,
            ),
            _field(
              'WhatsApp'.tr(context),
              _whatsappController,
              hint: 'For chat',
              keyboard: TextInputType.phone,
            ),
            _field(
              'Capacity'.tr(context),
              _capacityController,
              keyboard: TextInputType.number,
            ),
            _field('Notes'.tr(context), _notesController, maxLines: 3),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4C1D95),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSaving
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      'Save'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedCategory,
        decoration: InputDecoration(
          labelText: 'Category'.tr(context),
          filled: true,
          fillColor: context.cardColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        items: _categories
            .map(
              (c) => DropdownMenuItem(
                value: c,
                child: Text(c.tr(context)),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _selectedCategory = value);
        },
      ),
    );
  }

  Widget _buildLocationField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: _locationController,
        readOnly: true,
        validator: (v) => (v == null || v.trim().isEmpty)
            ? 'Required'.tr(context)
            : null,
        decoration: InputDecoration(
          labelText: 'Location'.tr(context),
          hintText: 'Tap to pick on map'.tr(context),
          filled: true,
          fillColor: context.cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          suffixIcon: IconButton(
            icon: const Icon(Icons.map, color: Color(0xFF7C3AF5)),
            onPressed: _pickLocationOnMap,
          ),
        ),
        onTap: _pickLocationOnMap,
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = false,
    String? hint,
    TextInputType? keyboard,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        validator: required
            ? (v) => (v == null || v.trim().isEmpty)
                  ? 'Required'.tr(context)
                  : null
            : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: context.cardColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}
