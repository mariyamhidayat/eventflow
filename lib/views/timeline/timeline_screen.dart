import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/timeline_item_model.dart';
import '../../models/event_model.dart';
import '../../services/firestore_service.dart';
import 'add_timeline_item_view.dart';
import '../../ utils/create_form_feedback.dart';
import '../../widgets/location_display_text.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  DateTime? _selectedDate;

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  String _formatDate(BuildContext context, DateTime date) {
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
    return '${months[date.month - 1].tr(context)} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            _buildDateSelector(),
            Expanded(
              child: StreamBuilder<List<TimelineItemModel>>(
                stream: _firestoreService.getTimelineStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Error: ${snapshot.error}'.tr(context)),
                    );
                  }

                  List<TimelineItemModel> items = snapshot.data ?? [];

                  // Filter by selected date
                  if (_selectedDate != null) {
                    final dateStr = _formatDate(context, _selectedDate!);
                    items = items.where((i) => i.date == dateStr).toList();
                  }

                  // Sorting items by time (simple sort for this demo assuming HH:mm AM/PM)
                  items.sort((a, b) {
                    // Crude time sorting
                    int aValue = _timeValue(a.time, a.amPm);
                    int bValue = _timeValue(b.time, b.amPm);
                    return aValue.compareTo(bValue);
                  });

                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        'No events scheduled for today.'.tr(context),
                        style: TextStyle(color: Color(0xFFA78BFA)),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 16, bottom: 88),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      return _buildTimelineItem(items[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 24.0, right: 8.0),
        child: SizedBox(
          width: 56,
          height: 56,
          child: FloatingActionButton(
            heroTag: 'fab-timeline',
            onPressed: () => openCreateFormAndShowSuccess(
              context,
              const AddTimelineItemScreen(),
            ),
            backgroundColor: const Color(0xFF7C3AF5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.add, color: context.cardColor, size: 28),
          ),
        ),
      ),
    );
  }

  int _timeValue(String timeStr, String amPm) {
    try {
      List<String> parts = timeStr.split(':');
      int hour = int.parse(parts[0]);
      int minute = int.parse(parts[1]);
      if (amPm.toUpperCase() == 'PM' && hour != 12) hour += 12;
      if (amPm.toUpperCase() == 'AM' && hour == 12) hour = 0;
      return hour * 60 + minute;
    } catch (e) {
      return 0;
    }
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Timeline'.tr(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Color(0xFF3B0764),
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => _pickDate(context),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF7C3AF5).withOpacity(
                      context.isDarkMode ? 0.2 : 0.02,
                    ),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.calendar_today,
                color: Color(0xFF3B0764),
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelector() {
    return StreamBuilder<List<EventModel>>(
      stream: _firestoreService.getEventsStream(),
      builder: (context, snapshot) {
        String eventDate = 'Oct 24, 2023'; // Fallback

        if (_selectedDate != null) {
          eventDate = _formatDate(context, _selectedDate!);
        } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          eventDate = snapshot.data!.first.date;
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Color(0xFF7C3AF5).withOpacity(
                  context.isDarkMode ? 0.2 : 0.02,
                ),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  if (_selectedDate != null) {
                    setState(() {
                      _selectedDate = _selectedDate!.subtract(
                        const Duration(days: 1),
                      );
                    });
                  }
                },
                child: const Icon(
                  Icons.chevron_left,
                  color: Color(0xFFA78BFA),
                  size: 28,
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      _selectedDate == null
                          ? 'EVENT DATE'.tr(context)
                          : 'SELECTED DATE'.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF7C3AF5),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      eventDate,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF3B0764),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  if (_selectedDate != null) {
                    setState(() {
                      _selectedDate = _selectedDate!.add(
                        const Duration(days: 1),
                      );
                    });
                  }
                },
                child: const Icon(
                  Icons.chevron_right,
                  color: Color(0xFFA78BFA),
                  size: 28,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTimelineItem(TimelineItemModel item) {
    Color itemColor = _getColorForType(item.type);
    IconData itemIcon = _getIconForType(item.type);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Time Column
          SizedBox(
            width: 80,
            child: Padding(
              padding: const EdgeInsets.only(top: 24, left: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    item.time,
                    style: const TextStyle(
                      color: Color(0xFF3B0764),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    item.amPm,
                    style: const TextStyle(
                      color: Color(0xFFA78BFA),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Vertical Line & Dot
          SizedBox(
            width: 32,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(width: 2, color: const Color(0xFFE2E8F0)),
                Positioned(
                  top: 28,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: itemColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFAFAFC),
                        width: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Card Column
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 24, bottom: 20),
              child: _buildCardContent(item, itemColor, itemIcon),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardContent(TimelineItemModel item, Color color, IconData icon) {
    if (item.isLive) {
      return Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: context.cardColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFCA5A5),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'LIVE NOW'.tr(context),
                    style: TextStyle(
                      color: context.cardColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.cardColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (item.description != null && item.description!.isNotEmpty) ...[
              Text(
                item.description!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.cardColor.withOpacity(0.95),
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: context.cardColor.withOpacity(0.7), size: 14),
                const SizedBox(width: 6),
                Expanded(
                  child: LocationDisplayText(
                    location: item.location,
                    style: TextStyle(
                      color: context.cardColor.withOpacity(0.75),
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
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
            // Left border indicator (only if not a plain grey item)
            if (color != const Color(0xFFCBD5E1))
              Container(
                width: 6,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                  ),
                ),
              ),
            if (color == const Color(0xFFCBD5E1))
              const SizedBox(width: 20)
            else
              const SizedBox(width: 14),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF3B0764),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (item.tag != null && item.tag!.isNotEmpty)
                          Flexible(
                            child: Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.tag!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (item.description != null &&
                        item.description!.isNotEmpty) ...[
                      Text(
                        item.description!,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF3B0764),
                          fontSize: 15,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: context.subtitleColor, size: 14),
                        const SizedBox(width: 6),
                        Expanded(
                          child: LocationDisplayText(
                            location: item.location,
                            style: const TextStyle(
                              color: Color(0xFF7C3AED),
                              fontSize: 12,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }

  Color _getColorForType(String type) {
    switch (type.toLowerCase()) {
      case 'ceremony':
        return const Color(0xFF7C3AF5); // Purple
      case 'workshop':
        return const Color(0xFFA855F7); // Light Purple
      case 'break':
        return const Color(0xFFFBBF24); // Yellow
      case 'keynote':
        return const Color(0xFFF43F5E); // Red
      case 'networking':
        return const Color(0xFF9333EA); // Teal
      case 'registration':
      default:
        return const Color(0xFFCBD5E1); // Grey
    }
  }

  IconData _getIconForType(String type) {
    switch (type.toLowerCase()) {
      case 'registration':
        return Icons.location_on;
      case 'ceremony':
        return Icons.campaign;
      case 'workshop':
        return Icons.edit;
      case 'break':
        return Icons.restaurant;
      case 'keynote':
        return Icons.mic;
      case 'networking':
        return Icons.celebration;
      default:
        return Icons.event;
    }
  }

}
