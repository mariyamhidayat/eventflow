import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/currency_utils.dart';
import '../../models/budget_item_model.dart';
import '../../models/event_model.dart';
import '../../services/firestore_service.dart';
import 'add_budget_item_view.dart';
import '../../ utils/create_form_feedback.dart';
import 'package:provider/provider.dart';
import '../../navigation/nav_controller.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedFilter = 'All'; // 'All', 'Paid', 'Pending'
  final Set<String> _processingItems = {};

  Future<void> _toggleBudgetPaid(BudgetItemModel item) async {
    if (_processingItems.contains(item.id)) return;
    setState(() => _processingItems.add(item.id));
    try {
      final isPaid = item.isPaid;
      await _firestoreService.updateBudgetItem(item.id, {
        'status': isPaid ? 'Unpaid' : 'Paid',
      });
    } finally {
      if (mounted) setState(() => _processingItems.remove(item.id));
    }
  }

  // Total Budget is loaded dynamically from Firestore

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textColor),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              context.read<NavController>().changeTab(0);
            }
          },
        ),
        title: Text(
          'Event Budget'.tr(context),
          style: TextStyle(
            color: context.textColor,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.more_vert, color: context.textColor),
            onPressed: () {},
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-budget',
        onPressed: () => openCreateFormAndShowSuccess(
          context,
          const AddExpenseScreen(),
        ),
        backgroundColor: const Color(0xFF7C3AF5),
        child: Icon(Icons.add, color: context.cardColor, size: 28),
      ),
      body: SafeArea(
        child: StreamBuilder<List<EventModel>>(
          stream: _firestoreService.getEventsStream(),
          builder: (context, eventSnapshot) {
            if (eventSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final events = eventSnapshot.data ?? [];
            final activeEvent = events.isNotEmpty ? events.first : null;
            final double totalBudget = activeEvent?.budget ?? 0.0;

            return StreamBuilder<List<BudgetItemModel>>(
              stream: _firestoreService.getBudgetItemsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error: ${snapshot.error}'.tr(context)),
                  );
                }

                List<BudgetItemModel> allItems = snapshot.data ?? [];

                // Only paid expenses reduce remaining / count as used
                final double usedBudget = allItems
                    .where((item) => item.isPaid)
                    .fold(0.0, (sum, item) => sum + item.amount);
                double remainingBudget = totalBudget - usedBudget;
                double usagePercent = totalBudget > 0
                    ? (usedBudget / totalBudget) * 100
                    : 0;
                if (usagePercent.isNaN || usagePercent.isInfinite) {
                  usagePercent = 0;
                }
                usagePercent = usagePercent.clamp(0, 100);

                // Apply filters
                List<BudgetItemModel> displayItems = allItems;
                if (_selectedFilter != 'All') {
                  displayItems = allItems.where((item) {
                    if (_selectedFilter == 'Paid') {
                      return item.status.toLowerCase() == 'paid';
                    } else if (_selectedFilter == 'Pending') {
                      return item.status.toLowerCase() == 'unpaid' ||
                          item.status.toLowerCase() == 'pending';
                    }
                    return true;
                  }).toList();
                }

                // Group by category
                Map<String, List<BudgetItemModel>> groupedItems = {};
                for (var item in displayItems) {
                  if (!groupedItems.containsKey(item.category)) {
                    groupedItems[item.category] = [];
                  }
                  groupedItems[item.category]!.add(item);
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        child: _buildTopCard(
                          remainingBudget,
                          totalBudget,
                          usedBudget,
                          usagePercent,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(child: _buildFilterChips()),
                    ...groupedItems.keys.map((category) {
                      List<BudgetItemModel> itemsInCategory =
                          groupedItems[category]!;
                      double categoryTotal = itemsInCategory.fold(
                        0,
                        (sum, item) => sum + item.amount,
                      );

                      return SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: _buildCategoryHeader(
                              category,
                              categoryTotal,
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              return _buildBudgetItemCard(
                                itemsInCategory[index],
                                showCircleToggle: _selectedFilter == 'All',
                              );
                            }, childCount: itemsInCategory.length),
                          ),
                        ],
                      );
                    }).toList(),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 100), // Padding for FAB
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopCard(
    double remainingBudget,
    double totalBudget,
    double usedBudget,
    double usagePercent,
  ) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF8B5CF6),
            Color(0xFF9333EA),
          ], // Purple to Indigo gradient
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9333EA).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'TOTAL REMAINING'.tr(context),
            style: TextStyle(
              color: context.cardColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            formatMoney(context, remainingBudget),
            style: TextStyle(
              color: context.cardColor,
              fontSize: 48,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: context.cardColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF34D399), // Green
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'On Track'.tr(context),
                  style: TextStyle(
                    color: context.cardColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: context.cardColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Total Budget'.tr(context),
                        style: TextStyle(
                          //70
                          color: context.cardColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatMoney(context, totalBudget),
                        style: TextStyle(
                          color: context.cardColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: context.cardColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Used'.tr(context),
                        style: TextStyle(
                          color: context.cardColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatMoney(context, usedBudget),
                        style: TextStyle(
                          color: context.cardColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Budget Usage'.tr(context),
                style: TextStyle(
                  color: context.cardColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${usagePercent.toStringAsFixed(1)}%'.tr(context),
                style: TextStyle(
                  color: context.cardColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: usagePercent / 100,
              minHeight: 8,
              backgroundColor: Color(0xFF7C3AF5).withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF34D399),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = ['All', 'Paid', 'Pending'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? context.textColor : context.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: isSelected
                      ? null
                      : Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: isSelected
                      ? null
                      : [
                          BoxShadow(
                            color: Color(0xFF7C3AF5).withOpacity(
                              context.isDarkMode ? 0.2 : 0.02,
                            ),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: Text(
                  filter.tr(context),
                  style: TextStyle(
                    color: isSelected
                        ? context.cardColor
                        : context.subtitleColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCategoryHeader(String category, double total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            category.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFFA78BFA),
              letterSpacing: 1.0,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${formatMoney(context, total)} ${'total'.tr(context)}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetItemCard(
    BudgetItemModel item, {
    bool showCircleToggle = true,
  }) {
    final status = item.status.toLowerCase();
    final isPaid = status == 'paid';
    final isPending = status == 'pending';
    final isProcessing = _processingItems.contains(item.id);
    final borderColor = isPaid
        ? const Color(0xFF10B981)
        : isPending
            ? const Color(0xFFFBBF24)
            : const Color(0xFFF97316);

    String statusLabel;
    Color statusTextColor;
    Color statusBgColor;
    if (isPaid) {
      statusLabel = 'Paid';
      statusTextColor = const Color(0xFF10B981);
      statusBgColor = const Color(0xFFECFDF5);
    } else if (isPending) {
      statusLabel = 'Pending';
      statusTextColor = const Color(0xFFB45309);
      statusBgColor = const Color(0xFFFFFBEB);
    } else {
      statusLabel = 'Unpaid';
      statusTextColor = const Color(0xFFF97316);
      statusBgColor = const Color(0xFFFFF7ED);
    }

    IconData icon;
    Color iconBgColor;
    Color iconColor;
    final cat = item.category.toUpperCase();

    if (cat == 'VENUE') {
      icon = Icons.apartment;
      iconBgColor = const Color(0xFFEEF2FF);
      iconColor = const Color(0xFF9333EA);
    } else if (cat == 'CATERING') {
      icon = Icons.fastfood;
      iconBgColor = const Color(0xFFFFF7ED);
      iconColor = const Color(0xFFF97316);
    } else if (cat == 'DECORATION') {
      icon = Icons.local_florist;
      iconBgColor = const Color(0xFFFAF5FF);
      iconColor = const Color(0xFFA855F7);
    } else if (cat == 'PHOTOGRAPHY') {
      icon = Icons.camera_alt;
      iconBgColor = const Color(0xFFFDF2F8);
      iconColor = const Color(0xFFEC4899);
    } else {
      icon = Icons.category;
      iconBgColor = const Color(0xFFF1F5F9);
      iconColor = context.subtitleColor;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withOpacity(context.isDarkMode ? 0.2 : 0.02),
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
                color: borderColor,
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
                        onTap: isProcessing ? null : () => _toggleBudgetPaid(item),
                        child: Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(right: 14, top: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPaid
                                ? const Color(0xFF10B981)
                                : Colors.transparent,
                            border: Border.all(
                              color: isPaid
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFCBD5E1),
                              width: 2,
                            ),
                          ),
                          child: isPaid
                              ? const Icon(Icons.check, color: Colors.white, size: 16)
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBgColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: iconColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: context.textColor,
                              decoration: isPaid
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (item.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.subtitleColor,
                              ),
                            ),
                          ],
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
                              statusLabel.tr(context),
                              style: TextStyle(
                                color: statusTextColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatMoney(context, item.amount),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: context.textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
