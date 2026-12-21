import 'package:flutter/material.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';

import '../../models/todo_task.dart';
import '../../repositories/todo_repository.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/confirm_dialog.dart';
import 'todo_priority_style.dart';

class TodoEditScreen extends StatefulWidget {
  const TodoEditScreen({super.key, required this.repository, this.task});

  final TodoRepository repository;
  final TodoTask? task;

  @override
  State<TodoEditScreen> createState() => _TodoEditScreenState();
}

class _TodoEditScreenState extends State<TodoEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(
    text: widget.task?.description,
  );
  late TodoPriority _priority = widget.task?.priority ?? TodoPriority.normal;
  late DateTime? _dueDate = widget.task?.dueDate;
  bool _isBusy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final initial = _dueDate ?? today;
    final first = DateTime(today.year - 1);
    final last = DateTime(today.year + 10, 12, 31);
    final date = await showPersianDatePicker(
      context: context,
      initialDate: Jalali.fromDateTime(initial),
      firstDate: Jalali.fromDateTime(initial.isBefore(first) ? initial : first),
      lastDate: Jalali.fromDateTime(initial.isAfter(last) ? initial : last),
    );
    if (date != null && mounted) setState(() => _dueDate = date.toDateTime());
  }

  Future<void> _persist(Future<void> Function() action, String error) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final task = TodoTask(
      id: widget.task?.id,
      title: _title.text.trim(),
      description: _description.text.trim(),
      priority: _priority,
      dueDate: _dueDate,
    );
    await _persist(
      () => widget.repository.save(task),
      'ذخیرهٔ کار انجام نشد. دوباره تلاش کنید.',
    );
  }

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'حذف کار',
      message: '«${widget.task!.title}» از فهرست کارها حذف شود؟',
    );
    if (!mounted || !confirmed) return;
    await _persist(
      () => widget.repository.delete(widget.task!.id!),
      'حذف کار انجام نشد. دوباره تلاش کنید.',
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBusy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'کار جدید' : 'ویرایش کار'),
        actions: [
          if (widget.task != null)
            IconButton(
              onPressed: _isBusy ? null : _delete,
              tooltip: 'حذف کار',
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _title,
                enabled: !_isBusy,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'عنوان کار'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'عنوان کار را وارد کنید.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                enabled: !_isBusy,
                keyboardType: TextInputType.multiline,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'توضیحات (اختیاری)',
                ),
              ),
              const SizedBox(height: 16),
              Text('اولویت', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final priority in TodoPriority.values)
                    ChoiceChip(
                      label: Text(priority.label),
                      labelStyle: TextStyle(
                        color: todoPriorityColor(context, priority),
                      ),
                      selectedColor: todoPriorityColor(
                        context,
                        priority,
                      ).withValues(alpha: 0.16),
                      checkmarkColor: todoPriorityColor(context, priority),
                      selected: _priority == priority,
                      onSelected: _isBusy
                          ? null
                          : (_) => setState(() => _priority = priority),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('موعد'),
                  subtitle: Text(
                    _dueDate == null
                        ? 'بدون موعد'
                        : formatJalaliDate(_dueDate!),
                  ),
                  onTap: _isBusy ? null : _pickDate,
                  trailing: _dueDate == null
                      ? null
                      : IconButton(
                          tooltip: 'پاک کردن موعد',
                          onPressed: _isBusy
                              ? null
                              : () => setState(() => _dueDate = null),
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isBusy ? null : _save,
                icon: const Icon(Icons.check),
                label: const Text('ذخیره کار'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
