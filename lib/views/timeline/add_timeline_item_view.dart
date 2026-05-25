import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/timeline_item_model.dart';
import '../../services/firestore_service.dart';
import 'map_picker_screen.dart';

class AddTimelineItemScreen extends StatefulWidget {
  const AddTimelineItemScreen({super.key});

  @override
  State<AddTimelineItemScreen> createState() => _AddTimelineItemScreenState();
}

class _AddTimelineItemScreenState extends State<AddTimelineItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();

  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _timeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagController = TextEditingController();
  final _dateController = TextEditingController();

  String _amPm = 'AM';
  String _type = 'general';
  bool _isLive = false;
  bool _isLoading = false;

  final List<String> _amPmOptions = ['AM', 'PM'];
  final List<String> _types = [
    'general',
    'registration',
    'ceremony',
    'workshop',
    'break',
    'keynote',
    'networking',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _timeController.dispose();
    _descriptionController.dispose();
    _tagController.dispose();
    _dateController.dispose();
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

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        final months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        _dateController.text =
            '${months[picked.month - 1]} ${picked.day}, ${picked.year}';
      });
    }
  }

  void _saveTimelineItem() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final item = TimelineItemModel(
          id: '',
          title: _titleController.text.trim(),
          location: _locationController.text.trim(),
          time: _timeController.text.trim(),
          amPm: _amPm,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          isLive: _isLive,
          type: _type,
          tag: _tagController.text.trim().isEmpty
              ? null
              : _tagController.text.trim(),
          date: _dateController.text.trim(),
        );

        await _firestoreService.addTimelineItem(item);

        if (mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error adding item: $e'.tr(context))),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cardColor,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Add Timeline Event'.tr(context),
          style: TextStyle(
            color: Color(0xFF0F172A),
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
                      value!.isEmpty ? 'Title is required' : null,
                ),
                const SizedBox(height: 16),

                _buildLabel('Location / Subtitle'),
                GestureDetector(
                  onTap: () async {
                    final pickedLocation = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MapPickerScreen(),
                      ),
                    );
                    if (pickedLocation != null) {
                      setState(() {
                        _locationController.text = pickedLocation;
                      });
                    }
                  },
                  child: AbsorbPointer(
                    child: _buildTextField(
                      controller: _locationController,
                      hint: 'e.g., Tap to pick on map',
                      validator: (value) =>
                          value!.isEmpty ? 'Location is required' : null,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // _buildLabel('Date'),
                // GestureDetector(
                //   onTap: () => _selectDate(context),
                //   child: AbsorbPointer(
                //     child: _buildTextField(
                //       controller: _dateController,
                //       hint: 'e.g., Oct 24, 2023',
                //       validator: (value) =>
                //           value!.isEmpty ? 'Date is required' : null,
                //     ),
                //   ),
                // ),
                // const SizedBox(height: 16),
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
                                validator: (value) =>
                                    value!.isEmpty ? 'Required' : null,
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
                const SizedBox(height: 16),

                _buildLabel('Type (Determines Color)'),
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: _types.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _type = newValue!;
                    });
                  },
                ),
                const SizedBox(height: 16),

                _buildLabel('Tag (Optional)'),
                _buildTextField(
                  controller: _tagController,
                  hint: 'e.g., MUST SEE',
                ),
                const SizedBox(height: 16),

                _buildLabel('Description (Optional)'),
                _buildTextField(
                  controller: _descriptionController,
                  hint: 'Detailed text for the timeline item.',
                  maxLines: 3,
                ),
                const SizedBox(height: 16),

                SwitchListTile(
                  title: Text(
                    'Is Live Now?'.tr(context),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  value: _isLive,
                  activeColor: const Color(0xFF7C3AF5),
                  contentPadding: EdgeInsets.zero,
                  onChanged: (bool value) {
                    setState(() {
                      _isLive = value;
                    });
                  },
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
        text,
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
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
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
