import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import '../../models/task_model.dart';
import '../../models/event_model.dart';
import '../../services/firestore_service.dart';
import 'add_task_view.dart';
import '../../ utils/create_form_feedback.dart';
import '../dashboard/dashboard_view.dart';
import '../events/event_detail_view.dart';
import '../auth/profile_view.dart';
import 'package:provider/provider.dart';
import '../../navigation/nav_controller.dart';

class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key});

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedFilter = 'All'; // 'All', 'Pending', 'Completed'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: StreamBuilder<List<TaskModel>>(
                stream: _firestoreService.getTasksStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Error: ${snapshot.error}'.tr(context)),
                    );
                  }

                  List<TaskModel> allTasks = snapshot.data ?? [];

                  // Filter
                  List<TaskModel> displayTasks = allTasks;
                  if (_selectedFilter == 'Pending') {
                    displayTasks = allTasks
                        .where((t) => !t.isCompleted)
                        .toList();
                  } else if (_selectedFilter == 'Completed') {
                    displayTasks = allTasks
                        .where((t) => t.isCompleted)
                        .toList();
                  }

                  int remainingCount = allTasks
                      .where((t) => !t.isCompleted)
                      .length;
                  int completedCount = allTasks
                      .where((t) => t.isCompleted)
                      .length;

                  List<TaskModel> pendingList = displayTasks
                      .where((t) => !t.isCompleted)
                      .toList();
                  List<TaskModel> completedList = displayTasks
                      .where((t) => t.isCompleted)
                      .toList();

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 100),
                    children: [
                      _buildHeader(
                        remainingCount: remainingCount,
                        completedCount: completedCount,
                        highPriorityCount: allTasks
                            .where(
                              (t) =>
                                  !t.isCompleted &&
                                  t.priority.toLowerCase() == 'high',
                            )
                            .length,
                        categoryLabel: _primaryCategoryLabel(allTasks),
                      ),
                      _buildTabs(),

                      if (pendingList.isNotEmpty) ...[
                        _buildSectionHeader('PRIORITY TASKS'.tr(context), null),
                        ...pendingList
                            .map((task) => _buildTaskCard(task))
                            .toList(),
                      ],

                      if (completedList.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildSectionHeader(
                          'COMPLETED'.tr(context),
                          '$completedCount Done',
                        ),
                        ...completedList
                            .map((task) => _buildCompletedTaskCard(task))
                            .toList(),
                      ],
                    ],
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
          width: 64,
          height: 64,
          child: FloatingActionButton(
            heroTag: 'fab-tasks',
            onPressed: () => openCreateFormAndShowSuccess(
              context,
              const AddTaskScreen(),
            ),
            backgroundColor: const Color(0xFF7C3AF5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(Icons.add, color: context.cardColor, size: 32),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return StreamBuilder<List<EventModel>>(
      stream: _firestoreService.getEventsStream(),
      builder: (context, snapshot) {
        String eventTitle = 'Event Details'.tr(context);
        String eventDate = 'TBD'.tr(context);

        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          final currentEvent = snapshot.data!.first;
          eventTitle = currentEvent.title;
          eventDate = currentEvent.date;
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new,
                  color: context.textColor,
                  size: 20,
                ),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    context.read<NavController>().changeTab(0);
                  }
                },
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        eventTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.textColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: Color(0xFFCBD5E1),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        eventDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.more_horiz, color: context.textColor),
                onPressed: () {},
              ),
            ],
          ),
        );
      },
    );
  }

  String _primaryCategoryLabel(List<TaskModel> tasks) {
    if (tasks.isEmpty) return 'General'.tr(context);
    final pending = tasks.where((t) => !t.isCompleted).toList();
    final source = pending.isNotEmpty ? pending : tasks;
    final category = source.first.category.trim();
    return category.isNotEmpty
        ? category.tr(context).toUpperCase()
        : 'General'.tr(context);
  }

  Widget _buildHeader({
    required int remainingCount,
    required int completedCount,
    required int highPriorityCount,
    required String categoryLabel,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              categoryLabel.tr(context),
              style: TextStyle(
                color: Color(0xFF7C3AF5),
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Preparation Tasks'.tr(context),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: context.textColor,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '$remainingCount tasks remaining'.tr(context),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF7C3AED),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (highPriorityCount > 0)
                      _buildTaskStatChip(
                        color: const Color(0xFF7C3AF5),
                        count: highPriorityCount,
                        label: 'High',
                      ),
                    _buildTaskStatChip(
                      color: const Color(0xFFFBBF24),
                      count: remainingCount,
                      label: 'Pending',
                    ),
                    _buildTaskStatChip(
                      color: const Color(0xFF10B981),
                      count: completedCount,
                      label: 'Done',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskStatChip({
    required Color color,
    required int count,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$count ${label.tr(context)}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF7C3AF5).withOpacity(context.isDarkMode ? 0.2 : 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(child: _buildTabItem('All')),
            Expanded(child: _buildTabItem('Pending')),
            Expanded(child: _buildTabItem('Completed')),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(String filterKey) {
    final isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = filterKey;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF7C3AF5) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            filterKey.tr(context),
            style: TextStyle(
              color: isSelected ? context.cardColor : context.subtitleColor,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String? trailing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFA78BFA),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          if (trailing != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                trailing,
                style: const TextStyle(
                  color: Color(0xFF10B981),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(TaskModel task) {
    // Determine colors
    bool isOverdue =
        task.status.toLowerCase() == 'action needed' ||
        task.status.toLowerCase() == 'overdue';
    Color leftBorderColor = isOverdue
        ? const Color(0xFFEF4444)
        : const Color(0xFFFBBF24);

    return Container(
      margin: const EdgeInsets.only(left: 24, right: 24, bottom: 16),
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
                color: leftBorderColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => _toggleTaskCompletion(task),
                          child: Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(right: 16, top: 2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: context.textColor,
                                ),
                              ),
                              if (task.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  task.description,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF7C3AED),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (task.priority.toLowerCase() == 'high')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7C3AF5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'High'.tr(context),
                              style: TextStyle(
                                color: context.cardColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const SizedBox(width: 40), // indent past circle
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isOverdue
                                ? const Color(0xFFFEF2F2)
                                : context.bgColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isOverdue
                                    ? Icons.warning_rounded
                                    : Icons.calendar_today,
                                size: 14,
                                color: isOverdue
                                    ? const Color(0xFFEF4444)
                                    : context.subtitleColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isOverdue
                                    ? '${'Overdue'.tr(context)} ${task.dueDate}'
                                    : '${'Due'.tr(context)} ${task.dueDate}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isOverdue
                                      ? const Color(0xFFEF4444)
                                      : context.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isOverdue
                                ? const Color(0xFFFEF2F2)
                                : const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isOverdue
                                ? 'Action Needed'.tr(context)
                                : 'Pending'.tr(context),
                            style: TextStyle(
                              color: isOverdue
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFB45309),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildCompletedTaskCard(TaskModel task) {
    return Container(
      margin: const EdgeInsets.only(left: 24, right: 24, bottom: 16),
      decoration: BoxDecoration(
        color: context.bgColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _toggleTaskCompletion(task),
            child: Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(right: 16, top: 2),
              decoration: const BoxDecoration(
                color: Color(0xFF10B981),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check, color: context.cardColor, size: 16),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFA78BFA),
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle,
                          size: 14,
                          color: Color(0xFFCBD5E1),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          task.completedDate != null
                              ? '${'Done on'.tr(context)} ${task.completedDate}'
                              : 'Done'.tr(context),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFA78BFA),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Completed'.tr(context),
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toggleTaskCompletion(TaskModel task) {
    bool newIsCompleted = !task.isCompleted;
    String newStatus = newIsCompleted ? 'Completed' : 'Pending';
    String? newCompletedDate;
    if (newIsCompleted) {
      final now = DateTime.now();
      const months = [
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
      newCompletedDate = '${months[now.month - 1]} ${now.day}';
    }

    _firestoreService.updateTask(task.id, {
      'isCompleted': newIsCompleted,
      'status': newStatus,
      'completedDate': newCompletedDate,
    });
  }
}
