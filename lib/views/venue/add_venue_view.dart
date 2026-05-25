import 'package:flutter/material.dart';
import '../../models/venue_item_model.dart';
import '../../services/firestore_service.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';

class AddVenueView extends StatefulWidget {
  final VenueItemModel? venue;

  const AddVenueView({super.key, this.venue});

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
  late final TextEditingController _websiteController;
  late final TextEditingController _whatsappController;
  late final TextEditingController _capacityController;
  late final TextEditingController _priceController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _notesController;
  late final TextEditingController _categoryController;

  @override
  void initState() {
    super.initState();
    final v = widget.venue;
    _titleController = TextEditingController(text: v?.title ?? '');
    _locationController = TextEditingController(text: v?.location ?? '');
    _phoneController = TextEditingController(text: v?.phone ?? '');
    _websiteController = TextEditingController(text: v?.website ?? '');
    _whatsappController = TextEditingController(text: v?.whatsapp ?? '');
    _capacityController = TextEditingController(
      text: v != null && v.capacity > 0 ? v.capacity.toString() : '',
    );
    _priceController = TextEditingController(
      text: v != null && v.price > 0 ? v.price.toStringAsFixed(0) : '',
    );
    _imageUrlController = TextEditingController(text: v?.imageUrl ?? '');
    _notesController = TextEditingController(text: v?.notes ?? '');
    _categoryController = TextEditingController(
      text: v?.category ?? 'CONVENTION',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    _websiteController.dispose();
    _whatsappController.dispose();
    _capacityController.dispose();
    _priceController.dispose();
    _imageUrlController.dispose();
    _notesController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final existing = widget.venue;
      final item = VenueItemModel(
        id: existing?.id ?? '',
        title: _titleController.text.trim(),
        location: _locationController.text.trim(),
        status: existing?.status ?? 'pending',
        notes: _notesController.text.trim(),
        category: _categoryController.text.trim().toUpperCase(),
        imageUrl: _imageUrlController.text.trim().isEmpty
            ? null
            : _imageUrlController.text.trim(),
        rating: existing?.rating ?? 0,
        reviewCount: existing?.reviewCount ?? 0,
        openStatus: existing?.openStatus ?? '',
        phone: _phoneController.text.trim(),
        website: _websiteController.text.trim(),
        whatsapp: _whatsappController.text.trim(),
        capacity: int.tryParse(_capacityController.text.trim()) ?? 0,
        price: double.tryParse(_priceController.text.trim()) ?? 0,
        isFavorite: existing?.isFavorite ?? false,
      );

      if (existing == null) {
        await _firestoreService.addVenueItem(item);
      } else {
        await _firestoreService.updateVenueItem(existing.id, item.toJson());
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${'Failed to save venue'.tr(context)}: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.venue != null;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Venue'.tr(context) : 'Add Venue'.tr(context),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF4F46E5),
          ),
        ),
        backgroundColor: context.bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: context.textColor),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
          children: [
            _field('Title'.tr(context), _titleController, required: true),
            _field('Address'.tr(context), _locationController, required: true),
            _field(
              'Category'.tr(context),
              _categoryController,
              hint: 'CONVENTION',
            ),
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
              'Website'.tr(context),
              _websiteController,
              hint: 'https://example.com',
            ),
            _field(
              'Capacity'.tr(context),
              _capacityController,
              keyboard: TextInputType.number,
            ),
            _field(
              'Price'.tr(context),
              _priceController,
              hint: '2500',
              keyboard: TextInputType.number,
            ),
            _field(
              'Image URL'.tr(context),
              _imageUrlController,
              hint: 'https://...',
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
                backgroundColor: const Color(0xFF1E293B),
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
