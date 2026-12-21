import 'package:flutter/material.dart';

import '../../models/todo_task.dart';
import '../../repositories/todo_repository.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_formatter.dart';
import '../../utils/digit_converter.dart';
import '../../widgets/empty_state.dart';
import 'todo_edit_screen.dart';
import 'todo_priority_style.dart';

enum _TaskFilter {
  open('باز'),
  today('امروز'),
  completed('انجام‌شده'),
  all('همه');

  const _TaskFilter(this.label);

  final String label;
}

class TodoListScreen extends StatefulWidget {
  const TodoListScreen({super.key, this.repository});

  final TodoRepository? repository;

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  late final _repository = widget.repository ?? TodoRepository();
  final _search = TextEditingController();
  List<TodoTask>? _tasks;
  _TaskFilter _filter = _TaskFilter.open;
  bool _loadFailed = false;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tasks = await _repository.getAll();
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loadFailed = false;
      });
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _edit([TodoTask? task]) async {
    if (_isUpdating) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TodoEditScreen(repository: _repository, task: task),
      ),
    );
    if (!mounted || changed != true) return;
    if (task == null) {
      setState(() {
        _filter = _TaskFilter.open;
        _search.clear();
      });
    }
    await _load();
  }

  Future<void> _setCompleted(TodoTask task, bool completed) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      await _repository.setCompleted(task.id!, completed);
      await _load();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تغییر وضعیت کار انجام نشد. دوباره تلاش کنید.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  List<TodoTask> _visibleTasks(List<TodoTask> tasks, DateTime today) {
    final query = _searchText(_search.text.trim());
    return tasks.where((task) {
      final matchesFilter = switch (_filter) {
        _TaskFilter.open => !task.isCompleted,
        _TaskFilter.today =>
          !task.isCompleted && DateUtils.isSameDay(task.dueDate, today),
        _TaskFilter.completed => task.isCompleted,
        _TaskFilter.all => true,
      };
      return matchesFilter &&
          (query.isEmpty ||
              _searchText(task.title).contains(query) ||
              _searchText(task.description).contains(query));
    }).toList();
  }

  String _searchText(String text) => toWesternDigits(
    text.toLowerCase().replaceAll('ي', 'ی').replaceAll('ك', 'ک'),
  );

  Widget _buildBody() {
    if (_loadFailed) {
      return EmptyStateView(
        icon: Icons.cloud_off_outlined,
        message: 'بارگذاری کارها انجام نشد.',
        actionLabel: 'تلاش دوباره',
        onAction: _load,
      );
    }
    final tasks = _tasks;
    if (tasks == null) return const Center(child: CircularProgressIndicator());
    if (tasks.isEmpty) {
      return const EmptyStateView(
        icon: Icons.checklist_rounded,
        message: 'هنوز کاری ثبت نکرده‌اید. با «کار جدید» شروع کنید.',
      );
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final completed = tasks.where((task) => task.isCompleted).length;
    final visible = _visibleTasks(tasks, today);

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  _TaskProgress(completed: completed, total: tasks.length),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'جست‌وجوی کارها',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'پاک کردن جست‌وجو',
                              onPressed: () => setState(_search.clear),
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final filter in _TaskFilter.values)
                          ChoiceChip(
                            label: Text(filter.label),
                            selected: _filter == filter,
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (visible.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _search.text.trim().isNotEmpty
                      ? 'کاری با این جست‌وجو پیدا نشد.'
                      : 'کاری در این بخش وجود ندارد.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
            sliver: SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final task = visible[index];
                return _TaskTile(
                  key: ValueKey(task.id),
                  task: task,
                  today: today,
                  onEdit: () => _edit(task),
                  onCompleted: _isUpdating
                      ? null
                      : (value) => _setCompleted(task, value!),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('فهرست کارها')),
    body: _buildBody(),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(),
      tooltip: 'کار جدید',
      icon: const Icon(Icons.add),
      label: const Text('کار جدید'),
    ),
  );
}

class _TaskProgress extends StatelessWidget {
  const _TaskProgress({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress =
        '${formatNumber(completed)} از ${formatNumber(total)} کار انجام شده';
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${formatNumber(total - completed)} کار باقی مانده',
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(progress, style: TextStyle(color: scheme.onPrimaryContainer)),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: completed / total,
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    super.key,
    required this.task,
    required this.today,
    required this.onEdit,
    required this.onCompleted,
  });

  final TodoTask task;
  final DateTime today;
  final VoidCallback onEdit;
  final ValueChanged<bool?>? onCompleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final due = task.dueDate;
    final overdue = due != null && !task.isCompleted && due.isBefore(today);
    final dueToday = DateUtils.isSameDay(due, today);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onEdit,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(4, 8, 12, 8),
        leading: Checkbox(
          value: task.isCompleted,
          semanticLabel: task.isCompleted
              ? 'بازگرداندن ${task.title} به کارهای باز'
              : 'انجام ${task.title}',
          onChanged: onCompleted,
        ),
        title: Text(
          task.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (task.description.isNotEmpty)
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: todoPriorityColor(
                        context,
                        task.priority,
                      ).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'اولویت ${task.priority.label}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: todoPriorityColor(context, task.priority),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (due != null)
                    Text(
                      overdue
                          ? 'عقب‌افتاده · ${formatJalaliDate(due)}'
                          : dueToday
                          ? 'موعد امروز'
                          : formatJalaliDate(due),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: overdue ? scheme.error : scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_left),
      ),
    );
  }
}
