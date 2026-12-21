import 'package:flutter/material.dart';

import '../../models/reminder.dart';
import '../../repositories/reminder_repository.dart';
import '../../services/notification_service.dart';
import '../notes/widgets/reminder_form_section.dart';

class ReminderEditScreen extends StatefulWidget {
  const ReminderEditScreen({
    super.key,
    required this.repository,
    this.reminder,
  });

  final ReminderRepository repository;
  final Reminder? reminder;

  @override
  State<ReminderEditScreen> createState() => _ReminderEditScreenState();
}

class _ReminderEditScreenState extends State<ReminderEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notifications = NotificationService.instance;
  late final _title = TextEditingController(text: widget.reminder?.title);
  late DateTime _dateTime =
      widget.reminder?.dateTime ?? DateTime.now().add(const Duration(hours: 1));
  late ReminderRepeatType _repeatType =
      widget.reminder?.repeatType ?? ReminderRepeatType.none;
  late Reminder? _savedReminder = widget.reminder;
  late String? _soundKey = widget.reminder?.soundKey;
  bool _isBusy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_isBusy || !_formKey.currentState!.validate()) return;
    final reminder = Reminder(
      id: _savedReminder?.id,
      title: _title.text.trim(),
      dateTime: _dateTime,
      repeatType: _repeatType,
      soundKey: _soundKey,
      isActive: _savedReminder?.isActive ?? true,
    );
    if (reminder.nextOccurrence() == null) {
      _showMessage('تاریخ و ساعتی در آینده انتخاب کنید.');
      return;
    }

    setState(() => _isBusy = true);
    var saved = false;
    try {
      final id = reminder.id;
      if (id == null) {
        _savedReminder = reminder.copyWith(
          id: await widget.repository.insert(reminder),
        );
      } else {
        await widget.repository.update(reminder);
        _savedReminder = reminder;
      }
      saved = true;
      await _notifications.scheduleReminderNotification(_savedReminder!);
      if (mounted) Navigator.of(context).pop();
    } on Exception {
      if (mounted) {
        _showMessage(
          saved
              ? 'یادآور ذخیره شد. برای زمان‌بندی اعلان، دوباره ذخیره کنید.'
              : 'ذخیرهٔ یادآور انجام نشد. دوباره تلاش کنید.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _delete() async {
    final id = _savedReminder?.id;
    if (_isBusy || id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف یادآور'),
        content: const Text('این یادآور و اعلان‌های آیندهٔ آن حذف شوند؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _isBusy = true);
    try {
      await _notifications.cancelReminder(id);
      await widget.repository.delete(id);
      if (mounted) Navigator.of(context).pop();
    } on Exception {
      if (mounted) _showMessage('حذف یادآور انجام نشد. دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBusy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_savedReminder == null ? 'یادآور جدید' : 'ویرایش یادآور'),
        actions: [
          if (_savedReminder != null)
            IconButton(
              tooltip: 'حذف یادآور',
              icon: const Icon(Icons.delete_outline),
              onPressed: _isBusy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              enabled: !_isBusy,
              decoration: const InputDecoration(labelText: 'عنوان یادآور'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'عنوان یادآور را وارد کنید.'
                  : null,
            ),
            AbsorbPointer(
              absorbing: _isBusy,
              child: ReminderFormSection(
                enabled: true,
                dateTime: _dateTime,
                repeatType: _repeatType,
                soundKey: _soundKey,
                onSoundChanged: (value) => setState(() => _soundKey = value),
                onDateTimeChanged: (date) => setState(() => _dateTime = date),
                onRepeatTypeChanged: (type) =>
                    setState(() => _repeatType = type),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _isBusy ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('ذخیره یادآور'),
            ),
          ],
        ),
      ),
    ),
  );
}
