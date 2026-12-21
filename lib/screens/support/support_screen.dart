import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/backup_provider.dart';
import '../backup/backup_screen.dart';
import '../other_apps/other_apps_screen.dart';
import 'advertising_request_screen.dart';
import 'error_report_screen.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پشتیبانی')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: const Text('پشتیبان‌گیری و بازیابی'),
                subtitle: const Text(
                  'تهیه یا بازیابی نسخه پشتیبان از داده‌های یادیار',
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => ChangeNotifierProvider(
                      create: (_) => BackupProvider(),
                      child: const BackupScreen(),
                    ),
                  ),
                ),
              ),
            ),
            Card(
              child: ListTile(
                key: const ValueKey('support_error_report_entry'),
                leading: const Icon(Icons.bug_report_outlined),
                title: const Text('ارسال گزارش خطا'),
                subtitle: const Text(
                  'مشکلی در برنامه دیدید؟ به ما اطلاع دهید.',
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const ErrorReportScreen()),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                key: const ValueKey('support_advertising_request_entry'),
                leading: const Icon(Icons.campaign_outlined),
                title: const Text('درخواست تبلیغ'),
                subtitle: const Text('می‌خواهید در یادیار تبلیغ کنید؟'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const AdvertisingRequestScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                key: const ValueKey('support_other_apps_entry'),
                leading: const Icon(Icons.apps_rounded),
                title: const Text('سایر اپلیکیشن‌های کاربردی'),
                subtitle: const Text('محصولات دیگر پارسیک در کافه‌بازار'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const OtherAppsScreen()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
