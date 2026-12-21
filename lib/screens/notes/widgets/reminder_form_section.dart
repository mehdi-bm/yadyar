import 'package:flutter/material.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';

import '../../../models/reminder.dart';
import '../../../services/notification_service.dart';
import '../../../utils/date_formatter.dart';
import '../../settings/reminder_sound_screen.dart';

const Map<ReminderRepeatType, String> reminderRepeatTypeLabels = {
  ReminderRepeatType.none: 'بدون تکرار',
  ReminderRepeatType.daily: 'روزانه',
  ReminderRepeatType.weekly: 'هفتگی',
  ReminderRepeatType.monthly: 'ماهانه',
};

/// انتخاب زمان و نوع تکرار با کلید فعال‌سازی اختیاری برای فرم یادداشت.
class ReminderFormSection extends StatelessWidget {
  const ReminderFormSection({
    super.key,
    required this.enabled,
    required this.dateTime,
    required this.repeatType,
    required this.soundKey,
    required this.onSoundChanged,
    this.onEnabledChanged,
    required this.onDateTimeChanged,
    required this.onRepeatTypeChanged,
  });

  final bool enabled;
  final DateTime dateTime;
  final ReminderRepeatType repeatType;
  final String? soundKey;
  final ValueChanged<String?> onSoundChanged;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<DateTime> onDateTimeChanged;
  final ValueChanged<ReminderRepeatType> onRepeatTypeChanged;

  Future<void> _pickDateTime(BuildContext context) async {
    final earliestReference = dateTime.isBefore(DateTime.now())
        ? dateTime
        : DateTime.now();
    final pickedDate = await showPersianDatePicker(
      context: context,
      initialDate: Jalali.fromDateTime(dateTime),
      firstDate: Jalali.fromDateTime(
        earliestReference.subtract(const Duration(days: 1)),
      ),
      lastDate: Jalali.fromDateTime(
        DateTime.now().add(const Duration(days: 365 * 5)),
      ),
    );
    if (pickedDate == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dateTime),
    );
    if (time == null) return;

    final date = pickedDate.toDateTime();
    onDateTimeChanged(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  Future<void> _pickSound(BuildContext context) async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            ReminderSoundScreen.forReminder(initialSoundKey: soundKey),
      ),
    );
    if (context.mounted && selected != null) {
      onSoundChanged(selected.isEmpty ? null : selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onEnabledChanged != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('افزودن یادآور'),
                value: enabled,
                onChanged: onEnabledChanged,
              ),
            if (enabled) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(formatJalaliDateTime(dateTime)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () => _pickDateTime(context),
              ),
              const SizedBox(height: 4),
              Text('نوع تکرار', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: ReminderRepeatType.values.map((type) {
                  return ChoiceChip(
                    label: Text(reminderRepeatTypeLabels[type]!),
                    selected: repeatType == type,
                    onSelected: (_) => onRepeatTypeChanged(type),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              if (NotificationService.supportsReminderSound)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.volume_up_outlined),
                  title: const Text('صدای یادآور'),
                  subtitle: Text(
                    ReminderSound.fromKey(soundKey)?.label ?? 'پیش‌فرض برنامه',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _pickSound(context),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
