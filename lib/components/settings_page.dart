import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/notification_service.dart';
import '../services/support_service.dart';
import '../services/ad_service.dart';
import 'ad_banner.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F7A5A),
        foregroundColor: Colors.white,
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const AdBanner(position: 'Top Ad'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Theme',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Choose between light and dark mode',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF888888),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: SettingsService.themeMode,
                      builder: (context, mode, _) {
                        return Row(
                          children: [
                            Expanded(
                              child: _ThemeOption(
                                icon: Icons.light_mode_rounded,
                                label: 'Light',
                                isSelected: mode == ThemeMode.light,
                                onTap: () => SettingsService.themeMode.value = ThemeMode.light,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _ThemeOption(
                                icon: Icons.dark_mode_rounded,
                                label: 'Dark',
                                isSelected: mode == ThemeMode.dark,
                                onTap: () => SettingsService.themeMode.value = ThemeMode.dark,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Translation Language',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Select the language for dua translations',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF888888),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<String>(
                      valueListenable: SettingsService.selectedLanguage,
                      builder: (context, selected, _) {
                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: SettingsService.availableLanguages.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final lang = SettingsService.availableLanguages[index];
                            final isSelected = lang == selected;

                            return Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFF1F7A5A)
                                      : const Color(0xFFE8DED0),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: ListTile(
                                title: Text(
                                  SettingsService.languageNames[lang] ?? lang,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected
                                        ? const Color(0xFF1F7A5A)
                                        : const Color(0xFF2C3E50),
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF1F7A5A),
                                      )
                                    : const Icon(
                                        Icons.circle_outlined,
                                        color: Color(0xFFCCCCCC),
                                      ),
                                onTap: () {
                                  SettingsService.selectedLanguage.value = lang;
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Receive a daily reminder to open the app and read Duas',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF888888),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<bool>(
                      valueListenable: SettingsService.notificationsEnabled,
                      builder: (context, enabled, _) {
                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(
                              color: Color(0xFFE8DED0),
                              width: 1,
                            ),
                          ),
                          child: SwitchListTile(
                            activeColor: const Color(0xFF1F7A5A),
                            title: const Text(
                              'Daily Reminder Notification',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF2C3E50),
                              ),
                            ),
                            value: enabled,
                            onChanged: (bool value) async {
                              SettingsService.notificationsEnabled.value = value;
                              if (value) {
                                final granted = await NotificationService.requestPermissions();
                                if (granted) {
                                  await NotificationService.scheduleDailyDuaNotification();
                                } else {
                                  SettingsService.notificationsEnabled.value = false;
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Notification permission is required for daily reminders.'),
                                      ),
                                    );
                                  }
                                }
                              } else {
                                await NotificationService.cancelDailyReminders();
                              }
                            },
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Support & Feedback',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Help us keep this app growing and free for everyone',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF888888),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(
                          color: Color(0xFFE8DED0),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: SupportService.appRatedNotifier,
                            builder: (context, rated, _) {
                              if (rated) return const SizedBox.shrink();
                              return Column(
                                children: [
                                  ListTile(
                                    leading: const Icon(
                                      Icons.star_rounded,
                                      color: Color(0xFFC68B2C),
                                    ),
                                    title: const Text(
                                      'Rate App',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF2C3E50),
                                      ),
                                    ),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => SupportService.rateApp(context),
                                  ),
                                  const Divider(height: 1, color: Color(0xFFE8DED0)),
                                ],
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(
                              Icons.share_rounded,
                              color: Color(0xFF1F7A5A),
                            ),
                            title: const Text(
                              'Share With Friends',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF2C3E50),
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: SupportService.shareApp,
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: SupportService.coffeePurchasedNotifier,
                            builder: (context, bought, _) {
                              if (bought) return const SizedBox.shrink();
                              return Column(
                                children: [
                                  const Divider(height: 1, color: Color(0xFFE8DED0)),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.local_cafe_rounded,
                                      color: Color(0xFF6F4E37),
                                    ),
                                    title: const Text(
                                      'Buy Developer a Coffee (\$1.99)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF2C3E50),
                                      ),
                                    ),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => SupportService.buyCoffee(context),
                                  ),
                                ],
                              );
                            },
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: AdService.rewardedReadyNotifier,
                            builder: (context, rewardedReady, _) {
                              return ValueListenableBuilder<bool>(
                                valueListenable: AdService.adFreeTodayNotifier,
                                builder: (context, isAdFree, _) {
                                  if (!rewardedReady || isAdFree) {
                                    return const SizedBox.shrink();
                                  }
                                  return Column(
                                    children: [
                                      const Divider(height: 1, color: Color(0xFFE8DED0)),
                                      ListTile(
                                        leading: const Icon(
                                          Icons.play_circle_filled_rounded,
                                          color: Color(0xFFC68B2C),
                                        ),
                                        title: const Text(
                                          'Watch Ad · 24 Hours Ad-Free',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF2C3E50),
                                          ),
                                        ),
                                        trailing: const Icon(Icons.chevron_right_rounded),
                                        onTap: () =>
                                            AdService.showRewardedAdFor24hAdFree(context),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                          const Divider(height: 1, color: Color(0xFFE8DED0)),
                          ValueListenableBuilder<bool>(
                            valueListenable: AdService.adFreeTodayNotifier,
                            builder: (context, _, __) {
                              final removed = AdService.isAdsRemoved;
                              return ListTile(
                                leading: Icon(
                                  removed
                                      ? Icons.verified_rounded
                                      : Icons.block_rounded,
                                  color: const Color(0xFF1F7A5A),
                                ),
                                title: Text(
                                  removed ? 'Ads Removed' : 'Remove Ads (\$4.99)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2C3E50),
                                  ),
                                ),
                                trailing: removed
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF1F7A5A),
                                      )
                                    : const Icon(Icons.chevron_right_rounded),
                                onTap: removed
                                    ? null
                                    : () => SupportService.buyRemoveAds(context),
                              );
                            },
                          ),
                          const Divider(height: 1, color: Color(0xFFE8DED0)),
                          ListTile(
                            leading: const Icon(
                              Icons.restore_rounded,
                              color: Color(0xFF888888),
                            ),
                            title: const Text(
                              'Restore Purchases',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF2C3E50),
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => SupportService.restorePurchases(context),
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: AdService.privacyOptionsRequiredNotifier,
                            builder: (context, required, _) {
                              if (!required) return const SizedBox.shrink();
                              return Column(
                                children: [
                                  const Divider(height: 1, color: Color(0xFFE8DED0)),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.privacy_tip_rounded,
                                      color: Color(0xFF1F7A5A),
                                    ),
                                    title: const Text(
                                      'Ad Privacy Options',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF2C3E50),
                                      ),
                                    ),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: AdService.showPrivacyOptionsForm,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const AdBanner(position: 'Bottom Ad'),
          ],
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF1F7A5A) : const Color(0xFFE8DED0),
            width: isSelected ? 2 : 1,
          ),
          color: isSelected ? const Color(0xFFE7F4EE) : Colors.transparent,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? const Color(0xFF1F7A5A) : const Color(0xFF888888),
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? const Color(0xFF1F7A5A) : const Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
