import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/app_colors.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/guest_model.dart';
import '../../services/firestore_service.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/create_form_save.dart';

class AddGuestScreen extends StatefulWidget {
  final String? eventId;

  const AddGuestScreen({super.key, this.eventId});

  @override
  State<AddGuestScreen> createState() => _AddGuestScreenState();
}

class _AddGuestScreenState extends State<AddGuestScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _dietaryController = TextEditingController();

  String _selectedCategory = 'Family'; // 'Family', 'Friend', 'Work'
  String _selectedStatus =
      'going'; // 'going' (accepted), 'maybe' (pending), 'no' (declined)
  bool _plusOne = false;

  bool _isLoading = false;

  Future<void> _saveGuest() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    await completeCreateFormSave(
      context,
      setLoading: (loading) => setState(() => _isLoading = loading),
      successMessage: CreateFormMessages.guestAdded,
      save: () async {
        String dbStatus;
        if (_selectedStatus == 'going') {
          dbStatus = 'accepted';
        } else if (_selectedStatus == 'maybe') {
          dbStatus = 'pending';
        } else {
          dbStatus = 'declined';
        }

        final guest = GuestModel(
          id: '',
          name: _nameController.text.trim(),
          status: dbStatus,
          category: _selectedCategory,
          additionalGuests: _plusOne ? 1 : 0,
          dietaryRequirements: _dietaryController.text.trim().isNotEmpty
              ? _dietaryController.text.trim()
              : null,
        );

        final eventId =
            widget.eventId ?? FirestoreService.cachedActiveEventId;
        await FirestoreService().addGuest(guest, eventId: eventId);
      },
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dietaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor, // Light blue-ish white matching image
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.cardColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: const Icon(
                Icons.arrow_back,
                color: const Color(0xFF3B0764),
                size: 20,
              ),
            ),
          ),
        ),
        title: Text(
          'Add New Guest'.tr(context),
          style: TextStyle(
            color: Color(0xFF4C1D95),
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle('Guest Details'),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: _nameController,
                  hintText: 'Full Name',
                  icon: Icons.person,
                  iconColor: const Color(0xFF8A4DFF),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Please enter name'.tr(context);
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                _buildSectionTitle('Category'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildCategoryChip('Family', Icons.favorite),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _buildCategoryChip('Friend', Icons.people)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildCategoryChip('Work', Icons.work)),
                  ],
                ),
                const SizedBox(height: 32),

                _buildSectionTitle('RSVP Status'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatusCard(
                        'going',
                        'GOING',
                        Icons.check_circle,
                        const Color(0xFF10B981),
                        const Color(0xFFD1FAE5),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatusCard(
                        'maybe',
                        'MAYBE',
                        Icons.help,
                        const Color(0xFFF59E0B),
                        const Color(0xFFFEF3C7),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatusCard(
                        'no',
                        'NO',
                        Icons.cancel,
                        const Color(0xFFEF4444),
                        const Color(0xFFFEE2E2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Plus One Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF7C3AF5).withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E8FF),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_add_alt_1,
                          color: Color(0xFF8A4DFF),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Plus One'.tr(context),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF4C1D95),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Add another person?'.tr(context),
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _plusOne,
                        onChanged: (val) {
                          setState(() {
                            _plusOne = val;
                          });
                        },
                        activeColor: context.cardColor,
                        activeTrackColor: const Color(0xFF8A4DFF),
                        inactiveThumbColor: context.cardColor,
                        inactiveTrackColor: const Color(0xFFE2E8F0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                _buildSectionTitle('Dietary Requirements'),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: _dietaryController,
                  hintText: 'e.g. Vegetarian, Gluten-Free',
                  icon: Icons.restaurant,
                  iconColor: const Color(0xFFF97316), // Orange
                ),
                const SizedBox(height: 48),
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
              onPressed: _isLoading ? null : _saveGuest,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5B42F3), // Bright Purple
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
                _isLoading
                    ? 'Saving...'.tr(context)
                    : 'Save Guest'.tr(context),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.cardColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.tr(context),
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Color(0xFF5B21B6),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required Color iconColor,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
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
        validator: validator,
        decoration: InputDecoration(
          hintText: hintText.tr(context),
          hintStyle: const TextStyle(color: Color(0xFFA78BFA), fontSize: 16),
          prefixIcon: Icon(icon, color: iconColor),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 20,
            horizontal: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String title, IconData icon) {
    bool isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF8A4DFF) : context.cardColor,
          borderRadius: BorderRadius.circular(30),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF8A4DFF).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? context.cardColor : context.subtitleColor,
            ),
            const SizedBox(width: 8),
            Text(
              title.tr(context),
              style: TextStyle(
                color: isSelected ? context.cardColor : context.iconColor,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    String value,
    String title,
    IconData icon,
    Color activeColor,
    Color activeBgColor,
  ) {
    bool isSelected = _selectedStatus == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedStatus = value;
        });
      },
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          color: isSelected
              ? activeBgColor.withOpacity(0.3)
              : context.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFE2E8F0),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? null
              : [
                  BoxShadow(
                    color: Color(0xFF7C3AF5).withOpacity(
                      context.isDarkMode ? 0.2 : 0.02,
                    ),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: activeBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: activeColor, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title.tr(context),
              style: TextStyle(
                color: isSelected ? context.textColor : context.subtitleColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
