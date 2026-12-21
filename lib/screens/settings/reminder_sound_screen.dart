import 'package:flutter/material.dart';

import '../../services/notification_service.dart';

class ReminderSoundScreen extends StatefulWidget {
  const ReminderSoundScreen({super.key})
    : forReminder = false,
      initialSoundKey = null;

  const ReminderSoundScreen.forReminder({super.key, this.initialSoundKey})
    : forReminder = true;

  final bool forReminder;
  final String? initialSoundKey;

  @override
  State<ReminderSoundScreen> createState() => _ReminderSoundScreenState();
}

class _ReminderSoundScreenState extends State<ReminderSoundScreen> {
  final _notifications = NotificationService.instance;
  late String _selected = widget.forReminder
      ? ReminderSound.fromKey(widget.initialSoundKey)?.name ?? ''
      : _notifications.reminderSound.name;
  ReminderSound get _effectiveSound =>
      ReminderSound.fromKey(_selected) ?? _notifications.reminderSound;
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
          Text(
            widget.forReminder
                ? 'صدای اعلان این یادآور را انتخاب کنید.'
                : 'صدای اعلان یادآورهایی را که از پیش‌فرض برنامه استفاده می‌کنند، به همراه قبض‌ها و اشتراک‌ها تنظیم کنید.',
          ),
          const SizedBox(height: 12),
          RadioGroup<String>(
            groupValue: _selected,
            onChanged: (sound) {
              if (sound != null && !_isBusy) setState(() => _selected = sound);
            },
            child: Column(
              children: [
                if (widget.forReminder)
                  RadioListTile<String>(
                    value: '',
                    enabled: !_isBusy,
                    title: const Text('پیش‌فرض برنامه'),
                    subtitle: Text(_notifications.reminderSound.label),
                  ),
                for (final sound in ReminderSound.values)
                  RadioListTile<String>(
                    value: sound.name,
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
                    if (!await _notifications.previewReminderSound(
                      _effectiveSound,
                    )) {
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
                : widget.forReminder
                ? () => Navigator.of(context).pop(_selected)
                : () => _run(() async {
                    await _notifications.setReminderSound(_effectiveSound);
                    _showMessage('صدای یادآوری ذخیره شد.');
                  }, 'اعمال صدای یادآوری انجام نشد. دوباره تلاش کنید.'),
            icon: const Icon(Icons.check),
            label: Text(widget.forReminder ? 'انتخاب صدا' : 'ذخیره پیش‌فرض'),
          ),
          TextButton(
            onPressed: _isBusy
                ? null
                : () => _run(
                    () => _notifications.openReminderSoundSettings(
                      _effectiveSound,
                    ),
                    'باز کردن تنظیمات اعلان گوشی انجام نشد.',
                  ),
            child: const Text('تنظیمات اعلان در گوشی'),
          ),
          if (widget.forReminder)
            TextButton(
              onPressed: _isBusy
                  ? null
                  : () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const ReminderSoundScreen(),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
              child: const Text('تغییر صدای پیش‌فرض برنامه'),
            ),
        ],
      ),
    ),
  );
}
