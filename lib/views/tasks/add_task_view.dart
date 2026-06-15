import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/task_model.dart';
import '../../services/firestore_service.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/create_form_save.dart';

class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _dueDateController = TextEditingController();

  String _priority = 'Normal';
  String _category = 'Catering';
  bool _isLoading = false;

  final List<String> _priorities = ['High', 'Normal', 'Low'];
  final List<String> _categories = [
    'Catering',
    'Vendors',
    'Venue',
    'Photographer',
    'Transportation',
    'Invitation',
    'General',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dueDateController.dispose();
    super.dispose();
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
        _dueDateController.text = '${months[picked.month - 1]} ${picked.day}';
      });
    }
  }

  Future<void> _saveTask() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isLoading = loading),
      successMessage: CreateFormMessages.taskAdded,
      save: () async {
        final task = TaskModel(
          id: '',
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          dueDate: _dueDateController.text.trim(),
          status: 'Pending',
          priority: _priority,
          isCompleted: false,
          category: _category.toUpperCase(),
        );

        final eventId = FirestoreService.cachedActiveEventId;
        await _firestoreService.addTask(task, eventId: eventId);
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
          'Add Task'.tr(context),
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
                _buildLabel('Task Title'),
                _buildTextField(
                  controller: _titleController,
                  hint: 'e.g., Confirm final guest count',
                  validator: (value) =>
                      value!.isEmpty
                          ? 'Title is required'.tr(context)
                          : null,
                ),
                const SizedBox(height: 20),

                _buildLabel('Description'),
                _buildTextField(
                  controller: _descriptionController,
                  hint: 'e.g., Need exact numbers for seating chart.',
                  maxLines: 3,
                ),
                const SizedBox(height: 20),

                _buildLabel('Due Date'),
                GestureDetector(
                  onTap: () => _selectDate(context),
                  child: AbsorbPointer(
                    child: _buildTextField(
                      controller: _dueDateController,
                      hint: 'Select Date',
                      validator: (value) =>
                          value!.isEmpty
                              ? 'Due date is required'.tr(context)
                              : null,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                _buildLabel('Priority'),
                _buildDropdown(
                  value: _priority,
                  items: _priorities,
                  onChanged: (v) => setState(() => _priority = v!),
                ),
                const SizedBox(height: 20),
                _buildLabel('Category'),
                _buildDropdown(
                  value: _category,
                  items: _categories,
                  onChanged: (v) => setState(() => _category = v!),
                ),
                const SizedBox(height: 40),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveTask,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AF5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isLoading
                        ? CircularProgressIndicator(color: context.cardColor)
                        : Text(
                            'Save Task'.tr(context),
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

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(
            item.tr(context),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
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
