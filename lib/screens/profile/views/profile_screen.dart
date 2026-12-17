import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shop/components/list_tile/divider_list_tile.dart';
import 'package:shop/constants.dart';
import 'package:shop/route/screen_export.dart';
import 'package:shop/services/marketplace_state.dart';
import 'package:shop/services/supabase_service.dart';
import 'package:shop/services/local_database.dart';

import 'components/profile_card.dart';
import 'components/profile_menu_item_list_tile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _dataSaver = false;

  @override
  void initState() {
    super.initState();
    LocalDatabase.instance
        .getSettingBool('data_saver', defaultValue: false)
        .then((value) {
      if (!mounted) return;
      setState(() => _dataSaver = value);
      LocalDatabase.dataSaverEnabled = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseService.currentUser;
    final displayEmail = user?.email;
    final displayName = user?.userMetadata?['name'] as String?;
    return Scaffold(
      body: ListView(
        children: [
          ProfileCard(
            name: displayName ??
                (displayEmail == null ? "زائر" : displayEmail.split('@').first),
            email: displayEmail ?? "سجّل الدخول لمزامنة حسابك",
            imageSrc: "",
            // proLableText: "Sliver",
            // isPro: true, if the user is pro
            press: () {
              Navigator.pushNamed(context, userInfoScreenRoute);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: defaultPadding),
            child: Text(
              "الحساب",
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: defaultPadding / 2),
          ProfileMenuListTile(
            text: "إعلاناتي",
            svgSrc: "assets/icons/Product.svg",
            press: () {
              Navigator.pushNamed(context, myListingsScreenRoute);
            },
          ),
          ProfileMenuListTile(
            text: "المحادثات",
            svgSrc: "assets/icons/Chat.svg",
            press: () {
              Navigator.pushNamed(context, chatScreenRoute);
            },
          ),
          ProfileMenuListTile(
            text: "المفضلة",
            svgSrc: "assets/icons/Wishlist.svg",
            press: () {
              Navigator.pushNamed(context, bookmarkScreenRoute);
            },
          ),
          ProfileMenuListTile(
            text: "خدمات سوقك المدفوعة",
            svgSrc: "assets/icons/Preferences.svg",
            press: () {
              Navigator.pushNamed(context, paidServicesScreenRoute);
            },
          ),
          ProfileMenuListTile(
            text: "الشروط وسياسة الخصوصية",
            svgSrc: "assets/icons/Help.svg",
            press: () {
              Navigator.pushNamed(context, privacyTermsScreenRoute);
            },
          ),
          const SizedBox(height: defaultPadding),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: defaultPadding),
            child: _CustomerSupportCard(
              onOpenChat: () =>
                  Navigator.pushNamed(context, supportChatScreenRoute),
              onOpenWhatsApp: () => _launchSupportUri(
                context,
                Uri.parse('https://wa.me/967780767767'),
              ),
              onSendEmail: () => _launchSupportUri(
                context,
                Uri(
                  scheme: 'mailto',
                  path: 'wsx500000@gmail.com',
                  queryParameters: {'subject': 'الدعم الفني - سوقك'},
                ),
              ),
            ),
          ),
          const SizedBox(height: defaultPadding),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: defaultPadding,
              vertical: defaultPadding / 2,
            ),
            child: Text(
              "التخصيص",
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          FutureBuilder<bool>(
            future: LocalDatabase.instance.getSettingBool(
              'notifications.messages',
              defaultValue: true,
            ),
            builder: (context, snapshot) {
              final enabled = snapshot.data ?? true;
              return DividerListTileWithTrilingText(
                svgSrc: "assets/icons/Notification.svg",
                title: "الإشعارات",
                trilingText: enabled ? "مفعّلة" : "متوقف",
                press: () async {
                  await Navigator.pushNamed(
                    context,
                    enableNotificationScreenRoute,
                  );
                },
              );
            },
          ),
          ProfileMenuListTile(
            text: "التفضيلات",
            svgSrc: "assets/icons/Preferences.svg",
            press: () {
              Navigator.pushNamed(context, preferencesScreenRoute);
            },
          ),
          const SizedBox(height: defaultPadding),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: defaultPadding,
              vertical: defaultPadding / 2,
            ),
            child: Text(
              "الإعدادات",
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.network_cell_rounded),
            title: const Text('وضع توفير البيانات'),
            subtitle: const Text(
              'تحميل مصغر أسرع وتأجيل الصور الكبيرة',
            ),
            value: _dataSaver,
            onChanged: (value) async {
              setState(() => _dataSaver = value);
              LocalDatabase.dataSaverEnabled = value;
              await LocalDatabase.instance
                  .setSettingBool('data_saver', value);
            },
          ),
          ProfileMenuListTile(
            text: "اللغة",
            svgSrc: "assets/icons/Language.svg",
            press: () {
              Navigator.pushNamed(context, selectLanguageScreenRoute);
            },
          ),
          const SizedBox(height: defaultPadding),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: defaultPadding,
              vertical: defaultPadding / 2,
            ),
            child: Text(
              "المساعدة والدعم",
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ProfileMenuListTile(
            text: "احصل على المساعدة",
            svgSrc: "assets/icons/Help.svg",
            press: () {
              Navigator.pushNamed(context, getHelpScreenRoute);
            },
          ),
          ProfileMenuListTile(
            text: "الأسئلة الشائعة",
            svgSrc: "assets/icons/FAQ.svg",
            press: () {
              Navigator.pushNamed(context, getHelpScreenRoute);
            },
            isShowDivider: false,
          ),
          const SizedBox(height: defaultPadding),

          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: errorColor),
            title: const Text(
              'حذف الحساب والبيانات',
              style: TextStyle(color: errorColor),
            ),
            subtitle: const Text(
              'يحذف حسابك والإعلانات والمحادثات المرتبط بها.',
            ),
            onTap: () => _confirmDeleteAccount(context),
          ),
          const SizedBox(height: defaultPadding),

          // Log Out
          ListTile(
            onTap: () async {
              final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('تسجيل الخروج؟'),
                      content: const Text(
                        'سيتم إنهاء الجلسة الحالية على هذا الجهاز.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('إلغاء'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('تسجيل الخروج'),
                        ),
                      ],
                    ),
                  ) ??
                  false;
              if (!confirmed || !context.mounted) return;
              if (SupabaseService.isConfigured) {
                await SupabaseService.signOut();
                if (!context.mounted) return;
                await MarketplaceScope.of(context).clearSignedInUserData();
                if (!context.mounted) return;
              }
              Navigator.pushNamedAndRemoveUntil(
                context,
                logInScreenRoute,
                (route) => false,
              );
            },
            minLeadingWidth: 24,
            leading: SvgPicture.asset(
              "assets/icons/Logout.svg",
              height: 24,
              width: 24,
              colorFilter: const ColorFilter.mode(errorColor, BlendMode.srcIn),
            ),
            title: const Text(
              "تسجيل الخروج",
              style: TextStyle(color: errorColor, fontSize: 14, height: 1),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmDeleteAccount(BuildContext context) async {
  final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('حذف الحساب نهائياً؟'),
          content: const Text(
            'سيتم حذف حسابك والإعلانات والمحادثات المرتبط بها. لا يمكن التراجع عن هذا الإجراء.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: errorColor),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف الحساب'),
            ),
          ],
        ),
      ) ??
      false;
  if (!confirmed || !context.mounted) return;
  try {
    if (SupabaseService.isConfigured) {
      await SupabaseService.deleteMyAccount();
    } else {
      await LocalDatabase.instance.deleteLocalAccount();
    }
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      logInScreenRoute,
      (route) => false,
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تعذر حذف الحساب حالياً. حاول مجددًا أو تواصل مع الدعم.'),
      ),
    );
  }
}

Future<void> _launchSupportUri(BuildContext context, Uri uri) async {
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح التطبيق المطلوب.')),
      );
    }
  } catch (error) {
    debugPrint('Opening customer support link failed: $error');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح التطبيق المطلوب.')),
      );
    }
  }
}

class _CustomerSupportCard extends StatelessWidget {
  const _CustomerSupportCard({
    required this.onOpenChat,
    required this.onOpenWhatsApp,
    required this.onSendEmail,
  });

  final VoidCallback onOpenChat;
  final VoidCallback onOpenWhatsApp;
  final VoidCallback onSendEmail;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.support_agent_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'تواصل مع خدمة العملاء',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'نحن هنا لمساعدتك عبر القناة التي تناسبك.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onOpenChat,
                icon: const Icon(Icons.chat_rounded),
                label: const Text('دردشة مباشرة مع الدعم'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenWhatsApp,
                    icon: const Icon(Icons.phone_rounded),
                    label: const Text('واتساب'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onSendEmail,
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('البريد'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}
