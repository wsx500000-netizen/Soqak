import 'package:flutter/material.dart';
import 'package:shop/constants.dart';
import 'package:shop/services/supabase_service.dart';
import 'package:shop/services/local_database.dart';

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  bool _personalizedRecommendations = true;
  bool _listingUpdates = true;
  bool _chatNotifications = true;
  bool _marketingMessages = false;
  bool _dataSaver = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (SupabaseService.isConfigured &&
        SupabaseService.currentUser != null) {
      final prefs = await SupabaseService.loadMyChatPreferences();
      if (!mounted) return;
      setState(() {
        _chatNotifications =
            prefs['chat_notifications'] ?? _chatNotifications;
        _listingUpdates = prefs['listing_updates'] ?? _listingUpdates;
      });
      return;
    }
    final listing = await LocalDatabase.instance
        .getSettingBool('notifications.listings', defaultValue: true);
    final chat = await LocalDatabase.instance
        .getSettingBool('notifications.messages', defaultValue: true);
    final dataSaver = await LocalDatabase.instance
        .getSettingBool('data_saver', defaultValue: false);
    if (!mounted) return;
    setState(() {
      _listingUpdates = listing;
      _chatNotifications = chat;
      _dataSaver = dataSaver;
      LocalDatabase.dataSaverEnabled = dataSaver;
    });
  }

  Future<void> _save() async {
    if (SupabaseService.isConfigured &&
        SupabaseService.currentUser != null) {
      await SupabaseService.saveMyChatPreferences({
        'chat_notifications': _chatNotifications,
        'phone_reveal_notifications': _chatNotifications,
        'listing_updates': _listingUpdates,
      });
    }
    await LocalDatabase.instance
        .setSettingBool('notifications.messages', _chatNotifications);
    await LocalDatabase.instance
        .setSettingBool('notifications.listings', _listingUpdates);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("التفضيلات"),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _personalizedRecommendations = true;
                _listingUpdates = true;
                _chatNotifications = true;
                _marketingMessages = false;
              });
              _save();
            },
            child: const Text("إعادة ضبط"),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: defaultPadding),
        child: Column(
          children: [
            SwitchListTile(
              value: _personalizedRecommendations,
              onChanged: (value) =>
                  setState(() => _personalizedRecommendations = value),
              title: const Text('توصيات مخصصة'),
              subtitle: const Text('تحسين اقتراحات الإعلانات حسب اهتماماتك'),
            ),
            const Divider(height: 1),
            SwitchListTile(
              value: _listingUpdates,
              onChanged: (value) {
                setState(() => _listingUpdates = value);
                _save();
              },
              title: const Text('تحديثات الإعلانات'),
              subtitle: const Text('إشعارات مراجعة إعلاناتك وحالتها'),
            ),
            const Divider(height: 1),
            SwitchListTile(
              value: _chatNotifications,
              onChanged: (value) {
                setState(() => _chatNotifications = value);
                _save();
              },
              title: const Text('إشعارات المحادثات'),
              subtitle: const Text('تنبيه عند وصول رسالة جديدة'),
            ),
            const Divider(height: 1),
            SwitchListTile(
              value: _marketingMessages,
              onChanged: (value) => setState(() => _marketingMessages = value),
              title: const Text('رسائل ترويجية'),
              subtitle: const Text('عروض الباقات والبائعين المختارين'),
            ),
            const Divider(height: 1),
            SwitchListTile(
              value: _dataSaver,
              onChanged: (value) async {
                setState(() => _dataSaver = value);
                LocalDatabase.dataSaverEnabled = value;
                await LocalDatabase.instance
                    .setSettingBool('data_saver', value);
              },
              title: const Text('وضع توفير البيانات'),
              subtitle: const Text(
                'خفض جودة الصور المصغرة وتأجيل الصور الكبيرة في الدردشة',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
