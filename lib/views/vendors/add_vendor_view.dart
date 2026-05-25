import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import '../../models/vendor_model.dart';
import '../../services/firestore_service.dart';

class AddVendorScreen extends StatefulWidget {
  final VendorModel? vendor;

  const AddVendorScreen({super.key, this.vendor});

  @override
  State<AddVendorScreen> createState() => _AddVendorScreenState();
}

class _AddVendorScreenState extends State<AddVendorScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _costController = TextEditingController();

  // Extra fields for mockup specifications
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  bool isExpanded = false;
  String _selectedCategory = 'Catering';
  String _selectedStatus = 'Inquiry';
  String _selectedPaymentStatus = 'Unpaid';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Pre-populate if editing
    if (widget.vendor != null) {
      _nameController.text = widget.vendor!.name;
      _contactController.text = widget.vendor!.contactName ?? '';
      _emailController.text = widget.vendor!.email ?? '';
      _phoneController.text = widget.vendor!.phone ?? '';
      _costController.text = widget.vendor!.detailText
          .replaceAll(r'$', '')
          .replaceAll(r',', '');
      _selectedCategory = widget.vendor!.category;

      if (widget.vendor!.isBooked) {
        _selectedStatus = 'Booked';
      } else if (widget.vendor!.isContacted) {
        _selectedStatus = 'Contacted';
      } else {
        _selectedStatus = 'Inquiry';
      }

      // Prepopulate extra fields
      _budgetController.text = widget.vendor!.estimatedBudget?.toString() ?? '';
      _dateController.text = widget.vendor!.eventDate ?? '';
      _notesController.text = widget.vendor!.notes ?? '';
      _selectedPaymentStatus = widget.vendor!.paymentStatus ?? 'Unpaid';
    }
  }

  void _resetForm() {
    setState(() {
      _nameController.clear();
      _contactController.clear();
      _emailController.clear();
      _phoneController.clear();
      _costController.clear();
      _budgetController.clear();
      _dateController.clear();
      _notesController.clear();
      _selectedCategory = 'Catering';
      _selectedStatus = 'Inquiry';
      _selectedPaymentStatus = 'Unpaid';
    });
  }

  Future<void> _pickEventDate() async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF7C3AF5),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (date != null && mounted) {
      setState(() {
        _dateController.text = DateFormat('MMM d, yyyy').format(date);
      });
    }
  }

  void _saveVendor() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final String dbStatus;
      if (_selectedStatus == 'Contacted') {
        dbStatus = 'contacted';
      } else if (_selectedStatus == 'Booked') {
        dbStatus = 'confirmed';
      } else {
        dbStatus = 'inquiry';
      }

      String costText = _costController.text.trim();
      if (costText.isNotEmpty && !costText.startsWith('\$')) {
        // Try parsing to format with commas
        final double? amt = double.tryParse(costText);
        if (amt != null) {
          costText =
              '\$${amt.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
        } else {
          costText = '\$$costText';
        }
      }

      final vendor = VendorModel(
        id: widget.vendor?.id ?? '',
        name: _nameController.text.trim(),
        category: _selectedCategory,
        status: dbStatus,
        detailText: costText.isNotEmpty ? costText : 'Awaiting Quote',
        contactName: _contactController.text.trim().isNotEmpty
            ? _contactController.text.trim()
            : null,
        email: _emailController.text.trim().isNotEmpty
            ? _emailController.text.trim()
            : null,
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        estimatedBudget: double.tryParse(_budgetController.text.trim()),
        eventDate: _dateController.text.trim().isNotEmpty
            ? _dateController.text.trim()
            : null,
        paymentStatus: _selectedPaymentStatus,
        notes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
      );

      if (widget.vendor != null) {
        await FirestoreService().updateVendor(
          widget.vendor!.id,
          vendor.toJson(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Vendor Updated Successfully!'.tr(context)),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        await FirestoreService().addVendor(vendor);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Vendor Added Successfully!'.tr(context)),
              backgroundColor: Colors.green,
            ),
          );
        }
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save vendor: $e'.tr(context)),
            backgroundColor: Colors.red,
          ),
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

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _costController.dispose();
    _budgetController.dispose();
    _dateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = widget.vendor != null;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Color(0xFF475569),
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          (isEditing ? 'Edit Vendor' : 'Add New Vendor').tr(context),
          style: const TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          if (!isEditing)
            TextButton(
              onPressed: _resetForm,
              child: Text(
                'Reset'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF6366F1),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(
                  'OVERVIEW'.tr(context),
                  const Color(0xFF8B5CF6),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(
                          context.isDarkMode ? 0.2 : 0.02,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VENDOR NAME'.tr(context),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: _nameController,
                        hintText: 'e.g. Acme Catering Co.',
                        icon: Icons.storefront,
                        iconColor: const Color(0xFF6366F1),
                        iconBgColor: const Color(0xFFEEF2FF),
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Please enter vendor name'.tr(context);
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'CATEGORY'.tr(context),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Column(
                        children: [
                          GridView.count(
                            crossAxisCount: 3,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.1,
                            children: [
                              _buildCategoryCard('Catering', Icons.restaurant),
                              _buildCategoryCard('Photo', Icons.camera_alt),
                              _buildCategoryCard('Music', Icons.music_note),
                              _buildCategoryCard(
                                'Florist',
                                Icons.local_florist,
                              ),
                              _buildCategoryCard('Venue', Icons.location_on),
                              _buildCategoryCard(
                                'More',
                                isExpanded ? Icons.close : Icons.add,
                                onTap: () {
                                  setState(() {
                                    isExpanded = !isExpanded;
                                  });
                                },
                              ),
                            ],
                          ),
                          if (isExpanded) ...[
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                _buildCategoryItem('Decor', Icons.chair),
                                _buildCategoryItem(
                                  'Accessories',
                                  Icons.diamond,
                                ),
                                _buildCategoryItem(
                                  'Health & Beauty',
                                  Icons.spa,
                                ),
                                _buildCategoryItem(
                                  'Transportation',
                                  Icons.directions_car,
                                ),
                                _buildCategoryItem(
                                  'Accommodations',
                                  Icons.hotel,
                                ),
                                _buildCategoryItem('Other', Icons.more_horiz),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                _buildSectionHeader(
                  'CONTACT DETAILS'.tr(context),
                  const Color(0xFFEF4444),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(
                          context.isDarkMode ? 0.2 : 0.02,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildTextField(
                        controller: _contactController,
                        hintText: 'Contact Person Name',
                        icon: Icons.person,
                        iconColor: const Color(0xFFEF4444),
                        iconBgColor: const Color(0xFFFEF2F2),
                        fillColor: context.bgColor,
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        controller: _emailController,
                        hintText: 'email@address.com',
                        icon: Icons.mail,
                        iconColor: const Color(0xFFF97316),
                        iconBgColor: const Color(0xFFFFF7ED),
                        fillColor: context.bgColor,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        controller: _phoneController,
                        hintText: '(555) 000-0000',
                        icon: Icons.phone,
                        iconColor: const Color(0xFF10B981),
                        iconBgColor: const Color(0xFFECFDF5),
                        fillColor: context.bgColor,
                        keyboardType: TextInputType.phone,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                _buildSectionHeader(
                  'LOGISTICS'.tr(context),
                  const Color(0xFF3B82F6),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(
                          context.isDarkMode ? 0.2 : 0.02,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Estimated Cost Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD1FAE5),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.attach_money,
                              color: Color(0xFF059669),
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ESTIMATED COST'.tr(context),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF64748B),
                                    letterSpacing: 1.0,
                                  ),
                                ),
                                TextField(
                                  controller: _costController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: context.textColor,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: '0.00',
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFFF1F5F9), thickness: 1),
                      const SizedBox(height: 16),

                      // Estimated Budget Row
                      // Row(
                      //   crossAxisAlignment: CrossAxisAlignment.center,
                      //   children: [
                      //     Container(
                      //       width: 56,
                      //       height: 56,
                      //       decoration: const BoxDecoration(
                      //         color: Color(0xFFEFF6FF),
                      //         shape: BoxShape.circle,
                      //       ),
                      //       child: const Icon(
                      //         Icons.account_balance_wallet_outlined,
                      //         color: Color(0xFF3B82F6),
                      //         size: 28,
                      //       ),
                      //     ),
                      //     const SizedBox(width: 16),
                      //     Expanded(
                      //       child: Column(
                      //         crossAxisAlignment: CrossAxisAlignment.start,
                      //         children: [
                      //           Text(
                      //             'ESTIMATED BUDGET'.tr(context),
                      //             style: const TextStyle(
                      //               fontSize: 10,
                      //               fontWeight: FontWeight.bold,
                      //               color: Color(0xFF64748B),
                      //               letterSpacing: 1.0,
                      //             ),
                      //           ),
                      //           TextField(
                      //             controller: _budgetController,
                      //             keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      //             style: TextStyle(
                      //               fontSize: 24,
                      //               fontWeight: FontWeight.bold,
                      //               color: context.textColor,
                      //             ),
                      //             decoration: const InputDecoration(
                      //               hintText: '0.00',
                      //               border: InputBorder.none,
                      //               isDense: true,
                      //               contentPadding: EdgeInsets.zero,
                      //             ),
                      //           ),
                      //         ],
                      //       ),
                      //     ),
                      //   ],
                      // ),
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFFF1F5F9), thickness: 1),
                      const SizedBox(height: 16),

                      // Event Date Row
                      GestureDetector(
                        onTap: _pickEventDate,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFDF2F8),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.calendar_today_outlined,
                                color: Color(0xFFEC4899),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'EVENT DATE'.tr(context),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF64748B),
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  AbsorbPointer(
                                    child: TextField(
                                      controller: _dateController,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: context.textColor,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: 'Tap to Select Date',
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFFF1F5F9), thickness: 1),
                      const SizedBox(height: 16),

                      // Status Section
                      Text(
                        'STATUS'.tr(context),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatusChip(
                              'Inquiry',
                              const Color(0xFFF59E0B),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildStatusChip(
                              'Contacted',
                              const Color(0xFF3B82F6),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildStatusChip(
                              'Booked',
                              const Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Payment Status Section
                      Text(
                        'PAYMENT STATUS'.tr(context),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildPaymentStatusChip(
                              'Unpaid',
                              const Color(0xFFEF4444),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildPaymentStatusChip(
                              'Partial',
                              const Color(0xFFF59E0B),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildPaymentStatusChip(
                              'Paid',
                              const Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                _buildSectionHeader(
                  'NOTES'.tr(context),
                  const Color(0xFF7C3AF5),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(
                          context.isDarkMode ? 0.2 : 0.02,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextFormField(
                    controller: _notesController,
                    maxLines: 4,
                    style: TextStyle(fontSize: 14, color: context.textColor),
                    decoration: InputDecoration(
                      hintText: 'Enter notes, e.g. "Need vegan menu options"'
                          .tr(context),
                      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                      border: InputBorder.none,
                    ),
                  ),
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
              onPressed: _isLoading ? null : _saveVendor,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6D28D9), // Vibrant Purple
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
                  : Icon(Icons.check_circle, color: context.cardColor),
              label: Text(
                _isLoading
                    ? 'Saving...'.tr(context)
                    : (isEditing ? 'Update Vendor' : 'Save Vendor').tr(context),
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

  Widget _buildSectionHeader(String title, Color color) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Color(0xFF64748B),
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryItem(String title, IconData icon) {
    final bool isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = title;
        });
      },
      child: Container(
        width: 100,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEEF2FF) : context.bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF6366F1) : Colors.transparent,
            width: 1.5,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? const Color(0xFF6366F1)
                  : context.subtitleColor,
              size: 24,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected
                    ? const Color(0xFF6366F1)
                    : context.subtitleColor,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    Color? fillColor,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
  }) {
    fillColor ??= context.bgColor;
    return Container(
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 14, color: context.textColor),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
          prefixIcon: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 16),
            ),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(
    String title,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    final bool isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () {
        if (onTap != null) {
          onTap();
        } else {
          setState(() {
            _selectedCategory = title;
          });
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEEF2FF) : context.bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF6366F1) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? const Color(0xFF6366F1)
                  : context.subtitleColor,
              size: 24,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected
                    ? const Color(0xFF6366F1)
                    : context.subtitleColor,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String title, Color activeColor) {
    final bool isSelected = _selectedStatus == title;
    final Color displayBgColor = isSelected
        ? activeColor
        : const Color(0xFFF1F5F9);
    final Color displayTextColor = isSelected
        ? Colors.white
        : const Color(0xFF475569);

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedStatus = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: displayBgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: displayTextColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentStatusChip(String title, Color activeColor) {
    final bool isSelected = _selectedPaymentStatus == title;
    final Color displayBgColor = isSelected
        ? activeColor
        : const Color(0xFFF1F5F9);
    final Color displayTextColor = isSelected
        ? Colors.white
        : const Color(0xFF475569);

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentStatus = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: displayBgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: displayTextColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
