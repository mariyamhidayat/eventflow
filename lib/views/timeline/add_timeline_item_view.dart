import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import '../../models/timeline_item_model.dart';
import '../../services/firestore_service.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/create_form_save.dart';

class AddTimelineItemScreen extends StatefulWidget {
  const AddTimelineItemScreen({super.key});

  @override
  State<AddTimelineItemScreen> createState() => _AddTimelineItemScreenState();
}

class _AddTimelineItemScreenState extends State<AddTimelineItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _timeController = TextEditingController();

  String _amPm = 'AM';
  String _eventDate = '';
  bool _isLoading = false;

  final List<String> _amPmOptions = ['AM', 'PM'];

  @override
  void initState() {
    super.initState();
    _loadEventLocation();
  }

  Future<void> _loadEventLocation() async {
    final event = await _firestoreService.fetchActiveEvent();
    if (event != null && mounted) {
      setState(() {
        _locationController.text = event.location;
        _eventDate = event.date;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        int hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
        String minute = picked.minute.toString().padLeft(2, '0');
        _timeController.text = '${hour.toString().padLeft(2, '0')}:$minute';
        _amPm = picked.period == DayPeriod.am ? 'AM' : 'PM';
      });
    }
  }

  Future<void> _saveTimelineItem() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isLoading = loading),
      successMessage: CreateFormMessages.timelineItemAdded,
      save: () async {
        final item = TimelineItemModel(
          id: '',
          title: _titleController.text.trim(),
          location: _locationController.text.trim(),
          time: _timeController.text.trim(),
          amPm: _amPm,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          isLive: false,
          type: 'general',
          date: _eventDate,
        );

        final eventId = FirestoreService.cachedActiveEventId;
        await _firestoreService.addTimelineItem(item, eventId: eventId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cardColor,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF3B0764)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Add Timeline Event'.tr(context),
          style: TextStyle(
            color: Color(0xFF3B0764),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLabel('Title'),
                _buildTextField(
                  controller: _titleController,
                  hint: 'e.g., Opening Ceremony',
                  validator: (value) =>
                      value!.isEmpty ? 'Title is required'.tr(context) : null,
                ),
                const SizedBox(height: 16),

                _buildLabel('Description (Optional)'),
                _buildTextField(
                  controller: _descriptionController,
                  hint: 'Detailed text for the timeline item.',
                  maxLines: 3,
                ),
                const SizedBox(height: 16),

                _buildLabel('Location'),
                _buildTextField(
                  controller: _locationController,
                  hint: 'Where is it happening?',
                  validator: (value) => value!.isEmpty
                      ? 'Location is required'.tr(context)
                      : null,
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Time'),
                          GestureDetector(
                            onTap: () => _selectTime(context),
                            child: AbsorbPointer(
                              child: _buildTextField(
                                controller: _timeController,
                                hint: 'e.g., 09:30',
                                validator: (value) => value!.isEmpty
                                    ? 'Required'.tr(context)
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('AM/PM'),
                          DropdownButtonFormField<String>(
                            value: _amPm,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFFF1F5F9),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            items: _amPmOptions.map((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(value),
                              );
                            }).toList(),
                            onChanged: (newValue) {
                              setState(() {
                                _amPm = newValue!;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveTimelineItem,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AF5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isLoading
                        ? CircularProgressIndicator(color: context.cardColor)
                        : Text(
                            'Save Event'.tr(context),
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
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF475569),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint.tr(context),
        hintStyle: const TextStyle(color: Color(0xFFA78BFA)),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }
}
