import 'dart:io';
import 'package:flutter/material.dart';
import '../../ utils/theme_utils.dart';
import '../../ utils/app_translations.dart';
import '../../ utils/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/budget_item_model.dart';
import '../../services/firestore_service.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/create_form_save.dart';

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String _selectedCategory = 'Catering';
  String _selectedStatus = 'Paid';
  bool _isLoading = false;
  bool _showAllCategories = false;
  File? _receiptImage;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _receiptImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _saveExpense() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isLoading = loading),
      successMessage: CreateFormMessages.budgetEntryAdded,
      save: () async {
        final amount =
            double.tryParse(_amountController.text.replaceAll(',', '')) ?? 0.0;

        String dbCategory = 'MISC';
        if (_selectedCategory == 'Catering') {
          dbCategory = 'CATERING';
        } else if (_selectedCategory == 'Venue') {
          dbCategory = 'VENUE';
        } else if (_selectedCategory == 'Decor') {
          dbCategory = 'DECORATION';
        }

        final expense = BudgetItemModel(
          id: '',
          category: dbCategory,
          title: _nameController.text.trim(),
          subtitle: _notesController.text.trim(),
          amount: amount,
          status: _selectedStatus,
        );

        final eventId = FirestoreService.cachedActiveEventId;
        await FirestoreService().addBudgetItem(expense, eventId: eventId);
      },
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Center(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF2FF), // Light indigo bg
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: Color(0xFF9333EA),
                  size: 20,
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Add Expense'.tr(context),
          style: TextStyle(
            color: Color(0xFF3B0764),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Total Amount Section
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 24,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF9333EA),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        'TOTAL AMOUNT'.tr(context),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: context.cardColor,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '\$'.tr(context),
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF9333EA), // Indigo/Purple
                            ),
                          ),
                          const SizedBox(width: 8),
                          IntrinsicWidth(
                            child: TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFE2E8F0),
                              ),
                              decoration: const InputDecoration(
                                hintText: '0.00',
                                hintStyle: TextStyle(color: Color(0xFFE2E8F0)),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              validator: (val) {
                                if (val == null || val.isEmpty)
                                  return 'Required';
                                if (double.tryParse(val.replaceAll(',', '')) ==
                                    null)
                                  return 'Invalid';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Expense Name
                Text(
                  'Expense Name'.tr(context),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B0764),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    hintText: 'e.g., Wedding Cake',
                    hintStyle: const TextStyle(color: Color(0xFFA78BFA)),
                    filled: true,
                    fillColor: context.cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: const Color(0xFFF1F5F9)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: const Color(0xFFF1F5F9)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFF9333EA)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.isEmpty)
                      return 'Please enter an expense name';
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Category
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Category'.tr(context),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3B0764),
                      ),
                    ),
                    if (!_showAllCategories)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _showAllCategories = true;
                          });
                        },
                        child: Text(
                          'View All'.tr(context),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF9333EA),
                          ),
                        ),
                      ),
                    if (_showAllCategories)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _showAllCategories = false;
                          });
                        },
                        child: Text(
                          'Show Less'.tr(context),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF9333EA),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!_showAllCategories)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildCategoryItem('Catering', Icons.restaurant),
                      _buildCategoryItem('Venue', Icons.apartment),
                      _buildCategoryItem('Decor', Icons.local_florist),
                      _buildCategoryItem('Other', Icons.more_horiz),
                    ],
                  )
                else
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildCategoryItem('Catering', Icons.restaurant),
                      _buildCategoryItem('Venue', Icons.apartment),
                      _buildCategoryItem('Decor', Icons.local_florist),
                      _buildCategoryItem('Photographer', Icons.camera_alt),
                      _buildCategoryItem('Music', Icons.music_note),
                      _buildCategoryItem('Accessories', Icons.diamond),
                      _buildCategoryItem('Health & Beauty', Icons.spa),
                      _buildCategoryItem(
                        'Transportation',
                        Icons.directions_car,
                      ),
                      _buildCategoryItem('Accommodations', Icons.hotel),
                      _buildCategoryItem('Other', Icons.more_horiz),
                    ],
                  ),
                const SizedBox(height: 24),

                // Payment Status
                Text(
                  'Payment Status'.tr(context),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B0764),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFF1F5F9)),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _buildStatusSegment('Paid')),
                      Expanded(child: _buildStatusSegment('Pending')),
                      Expanded(child: _buildStatusSegment('Unpaid')),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Notes (Optional)
                Text(
                  'Notes (Optional)'.tr(context),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B0764),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Add additional details about this expense...',
                    hintStyle: const TextStyle(color: Color(0xFFA78BFA)),
                    filled: true,
                    fillColor: context.cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: const Color(0xFFF1F5F9)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: const Color(0xFFF1F5F9)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFF9333EA)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Attach Receipt Image
                GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF), // Very light indigo
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFC7D2FE), // Indigo border
                        width: 1.5,
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: Column(
                      children: [
                        if (_receiptImage != null) ...[
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF10B981),
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Image Attached'.tr(context),
                            style: TextStyle(
                              color: const Color(0xFF9333EA),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ] else ...[
                          const Icon(
                            Icons.upload_file,
                            color: Color(0xFF9333EA),
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Attach Receipt Image'.tr(context),
                            style: TextStyle(
                              color: Color(0xFF9333EA),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _saveExpense,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(
                  0xFF7C3AF5,
                ), // Budget Screen Purple
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              icon: _isLoading
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: context.cardColor,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(Icons.save, color: context.cardColor),
              label: Text(
                _isLoading ? 'Saving...' : 'Save Expense',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.cardColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryItem(String title, IconData icon) {
    bool isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = title;
        });
      },
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF9333EA)
                  : context.cardColor, // Indigo if selected
              borderRadius: BorderRadius.circular(20),
              border: isSelected
                  ? null
                  : Border.all(color: const Color(0xFFF1F5F9)),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF9333EA).withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [],
            ),
            child: Icon(
              icon,
              color: isSelected ? context.cardColor : const Color(0xFF8B5CF6),
              size: 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? context.textColor : context.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusSegment(String title) {
    bool isSelected = _selectedStatus == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedStatus = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF9333EA)
              : Colors.transparent, // Indigo if selected
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? context.cardColor : const Color(0xFF8B5CF6),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
