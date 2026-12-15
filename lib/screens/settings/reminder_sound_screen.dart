import 'package:flutter/material.dart';

import '../../services/notification_service.dart';

class ReminderSoundScreen extends StatefulWidget {
  const ReminderSoundScreen({super.key});

  @override
  State<ReminderSoundScreen> createState() => _ReminderSoundScreenState();
}

class _ReminderSoundScreenState extends State<ReminderSoundScreen> {
  final _notifications = NotificationService.instance;
  late ReminderSound _selected = _notifications.reminderSound;
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() action, String errorMessage) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } on Object {
      _showMessage(errorMessage);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBusy,
    child: Scaffold(
      appBar: AppBar(title: const Text('صدای یادآوری')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'صدای اعلان یادداشت‌ها، قبض‌ها و اشتراک‌ها را انتخاب کنید.',
          ),
          const SizedBox(height: 12),
          RadioGroup<ReminderSound>(
            groupValue: _selected,
            onChanged: (sound) {
              if (sound != null && !_isBusy) setState(() => _selected = sound);
            },
            child: Column(
              children: [
                for (final sound in ReminderSound.values)
                  RadioListTile<ReminderSound>(
                    value: sound,
                    enabled: !_isBusy,
                    title: Text(sound.label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isBusy
                ? null
                : () => _run(() async {
                    if (!await _notifications.previewReminderSound(_selected)) {
                      _showMessage(
                        'برای آزمایش صدا، اعلان‌های یادیار را فعال کنید.',
                      );
                    }
                  }, 'آزمایش صدای یادآوری انجام نشد.'),
            icon: const Icon(Icons.volume_up_outlined),
            label: const Text('آزمایش با اعلان'),
          ),
          FilledButton.icon(
            onPressed: _isBusy
                ? null
                : () => _run(() async {
                    await _notifications.setReminderSound(_selected);
                    _showMessage('صدای یادآوری ذخیره شد.');
                  }, 'اعمال صدای یادآوری انجام نشد. دوباره تلاش کنید.'),
            icon: const Icon(Icons.check),
            label: const Text('ذخیره صدا'),
          ),
          TextButton(
            onPressed: _isBusy
                ? null
                : () => _run(
                    () => _notifications.openReminderSoundSettings(_selected),
                    'باز کردن تنظیمات اعلان گوشی انجام نشد.',
                  ),
            child: const Text('تنظیمات اعلان در گوشی'),
          ),
        ],
      ),
    ),
  );
}
