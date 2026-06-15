import 'package:flutter/material.dart';
import 'package:eventflow/ utils/app_colors.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/currency_utils.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/vendor_model.dart';
import '../../services/firestore_service.dart';
import 'add_vendor_view.dart';
import 'vendor_details_view.dart';
import '../../ utils/create_form_feedback.dart';
import '../notifications/notification_bell_button.dart';
import 'package:provider/provider.dart';
import '../../navigation/nav_controller.dart';

class VendorScreen extends StatefulWidget {
  const VendorScreen({super.key});

  @override
  State<VendorScreen> createState() => _VendorScreenState();
}

class _VendorScreenState extends State<VendorScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();

  late final Stream<List<VendorModel>> _vendorsStream;

  String _searchQuery = '';
  String _selectedFilter = 'All'; // 'All', 'Pending', 'Confirmed'
  final Set<String> _processingVendors = {};

  @override
  void initState() {
    super.initState();
    _vendorsStream = _firestoreService.getVendorsStream();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firestoreService.ensureNotificationRecordsExist();
    });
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

  bool _isVendorBooked(VendorModel vendor) => vendor.isBooked;

  String _emptyListMessage() {
    if (_searchQuery.trim().isNotEmpty) {
      return 'No vendors match your search'.tr(context);
    }
    if (_selectedFilter == 'Confirmed') {
      return 'No booked vendors yet'.tr(context);
    }
    if (_selectedFilter == 'Pending') {
      return 'No inquiry or contacted vendors'.tr(context);
    }
    return 'No vendors yet'.tr(context);
  }

  Future<void> _toggleVendorConfirm(VendorModel vendor) async {
    if (_processingVendors.contains(vendor.id)) return;
    setState(() => _processingVendors.add(vendor.id));
    try {
      if (_isVendorBooked(vendor)) {
        await _firestoreService.updateVendor(vendor.id, {'status': 'contacted'});
      } else {
        await _firestoreService.confirmVendor(vendor.id);
      }
    } finally {
      if (mounted) setState(() => _processingVendors.remove(vendor.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-vendors',
        onPressed: () => openCreateFormAndShowSuccess(
          context,
          const AddVendorScreen(),
        ),
        backgroundColor: Color(0xFF7C3AF5),
        child: Icon(Icons.add, color: context.cardColor, size: 28),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildSearchBar(),
            _buildFilterChips(),
            Expanded(
              child: StreamBuilder<List<VendorModel>>(
                stream: _vendorsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Error: ${snapshot.error}'.tr(context)),
                    );
                  }

                  final allVendors = snapshot.data ?? [];

                  final displayVendors = allVendors.where((vendor) {
                    final matchesSearch = vendor.name
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase()) ||
                        vendor.category
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase());
                    if (!matchesSearch) return false;
                    if (_selectedFilter == 'Pending') {
                      return vendor.isPending;
                    }
                    if (_selectedFilter == 'Confirmed') {
                      return vendor.isBooked;
                    }
                    return true;
                  }).toList();

                  if (displayVendors.isEmpty) {
                    return Center(
                      child: Text(
                        _emptyListMessage(),
                        style: TextStyle(color: context.subtitleColor),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 100),
                    itemCount: displayVendors.length,
                    itemBuilder: (context, index) {
                      return _buildVendorCard(
                        displayVendors[index],
                        showCircleToggle: _selectedFilter == 'All',
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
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
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Icon(
                    Icons.arrow_back,
                    color: Color(0xFF7C3AF5),
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vendors'.tr(context),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF7C3AF5),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage your event partners'.tr(context),
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF7C3AED),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const NotificationBellButton(
            iconColor: Color(0xFF7C3AF5),
            backgroundColor: Color(0xFFF1F5F9),
            size: 24,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
        ),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Find a vendor...'.tr(context),
            hintStyle: const TextStyle(color: Color(0xFFA78BFA), fontSize: 16),
            prefixIcon: const Icon(Icons.search, color: Color(0xFFA78BFA)),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Color(0xFFA78BFA)),
                    onPressed: _searchController.clear,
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
    final filters = ['All', 'Pending', 'Confirmed'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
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
                    horizontal: 24,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? Color(0xFF7C3AF5) : context.cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isSelected
                          ? Color(0xFF7C3AF5)
                          : const Color(0xFFF1F5F9),
                      width: 1.5,
                    ),
                    boxShadow: isSelected
                        ? null
                        : [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.02),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Text(
                    filter,
                    style: TextStyle(
                      color: isSelected
                          ? context.cardColor
                          : const Color(0xFF9333EA),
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

  Widget _buildVendorCard(
    VendorModel vendor, {
    bool showCircleToggle = true,
  }) {
    final isBooked = _isVendorBooked(vendor);
    final isProcessing = _processingVendors.contains(vendor.id);
    Color iconBgColor;
    Color iconColor;
    IconData iconData;
    Color statusColor;
    Color statusBgColor;
    Color leftBorderColor;
    String statusIcon = 'dot'; // 'dot', 'check'

    // Determine category styling
    String cat = vendor.category.toUpperCase();
    if (cat.contains('FOOD') ||
        cat.contains('BEVERAGE') ||
        cat.contains('CATERING')) {
      iconBgColor = const Color(0xFFFFF7ED);
      iconColor = const Color(0xFFF97316);
      iconData = Icons.restaurant;
    } else if (cat.contains('MUSIC') || cat.contains('DJ')) {
      iconBgColor = const Color(0xFFFAF5FF);
      iconColor = const Color(0xFFA855F7);
      iconData = Icons.music_note;
    } else if (cat.contains('FLORIST') || cat.contains('FLOWER')) {
      iconBgColor = const Color(0xFFFDF2F8);
      iconColor = const Color(0xFFEC4899);
      iconData = Icons.local_florist;
    } else if (cat.contains('PHOTO') || cat.contains('VIDEO')) {
      iconBgColor = const Color(0xFFF3E8FF);
      iconColor = const Color(0xFF7C3AF5);
      iconData = Icons.camera_alt;
    } else if (cat.contains('FURNITURE') || cat.contains('RENTAL')) {
      iconBgColor = const Color(0xFFECFDF5);
      iconColor = const Color(0xFF10B981);
      iconData = Icons.chair;
    } else {
      iconBgColor = const Color(0xFFF1F5F9);
      iconColor = context.subtitleColor;
      iconData = Icons.business;
    }

    if (vendor.isBooked) {
      statusColor = const Color(0xFF10B981);
      statusBgColor = const Color(0xFFD1FAE5);
      leftBorderColor = const Color(0xFF10B981);
      statusIcon = 'check';
    } else if (vendor.isContacted) {
      statusColor = const Color(0xFF7C3AF5);
      statusBgColor = const Color(0xFFF3E8FF);
      leftBorderColor = const Color(0xFF7C3AF5);
      statusIcon = 'dot';
    } else {
      // inquiry (and legacy draft)
      statusColor = const Color(0xFFF59E0B);
      statusBgColor = const Color(0xFFFEF3C7);
      leftBorderColor = const Color(0xFFFBBF24);
      statusIcon = 'dot';
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VendorDetailsScreen(vendorId: vendor.id),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withValues(alpha: 0.04),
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
                  color: leftBorderColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showCircleToggle)
                        GestureDetector(
                          onTap: isProcessing
                              ? null
                              : () => _toggleVendorConfirm(vendor),
                          child: Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(right: 14, top: 14),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isBooked
                                  ? const Color(0xFF10B981)
                                  : Colors.transparent,
                              border: Border.all(
                                color: isBooked
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFCBD5E1),
                                width: 2,
                              ),
                            ),
                            child: isBooked
                                ? const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 16,
                                  )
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
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: iconBgColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(iconData, color: iconColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vendor.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: context.textColor,
                                decoration: isBooked
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              vendor.category.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                                color: Color(0xFF7C3AF5),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusBgColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                vendor.displayStatusLabel.tr(context),
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (vendor.detailText.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            vendor.detailText,
                            style: TextStyle(
                              fontSize: looksLikeMoney(vendor.detailText)
                                  ? 15
                                  : 12,
                              fontWeight: FontWeight.bold,
                              color: looksLikeMoney(vendor.detailText)
                                  ? context.textColor
                                  : const Color(0xFF7C3AF5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
