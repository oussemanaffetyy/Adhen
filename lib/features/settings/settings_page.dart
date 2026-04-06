import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_state.dart';
import '../../widgets/credit_footer.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('المظهر', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<ThemeMode>(
                value: appState.themeMode,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'اختر وضع العرض',
                ),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('حسب إعدادات الجهاز'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('الوضع الفاتح'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('الوضع الداكن'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    context.read<AppState>().setThemeMode(value);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 12),
          Text('طريقة الحساب', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: const Icon(Icons.auto_awesome),
              title: const Text('تلقائي حسب الموقع'),
              subtitle: Text(appState.calculationMethodLabel),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'AUTO',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 12),
          Text('الإشعارات', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              value: appState.notificationsEnabled,
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              onChanged: (value) =>
                  context.read<AppState>().setNotificationsEnabled(value),
              title: const Text('إشعارات الصلاة'),
              subtitle: const Text('تذكير بدخول وقت الصلاة'),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: Icon(
                appState.notificationPermissionGranted
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_rounded,
              ),
              title: const Text('حالة الإشعارات'),
              subtitle: Text(
                appState.notificationPermissionGranted
                    ? 'مفعّلة وتوصلك تنبيهات وقت الصلاة.'
                    : 'غير مفعّلة. فعّل إذن الإشعارات باش توصلك التنبيهات.',
              ),
            ),
          ),
          if (appState.notificationsEnabled &&
              !appState.notificationPermissionGranted) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: context.read<AppState>().requestNotificationPermission,
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('منح إذن الإشعارات'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: context.read<AppState>().openAppSettings,
            icon: const Icon(Icons.settings_outlined),
            label: const Text('فتح إعدادات التطبيق'),
          ),
          const SizedBox(height: 14),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 12),
          Text('التحديث', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: FilledButton.icon(
              onPressed: appState.isLoading
                  ? null
                  : context.read<AppState>().refreshTimings,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('تحديث المواقيت'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'يتم تحديث المواقيت وإعادة جدولة الإشعارات تلقائيًا.',
            style: theme.textTheme.bodySmall,
          ),
          const CreditFooter(topPadding: 12, bottomPadding: 18),
        ],
      ),
    );
  }
}
