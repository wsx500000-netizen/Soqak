import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:shop/services/supabase_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<Map<String, dynamic>>> _notifications;

  @override
  void initState() {
    super.initState();
    _notifications = SupabaseService.isConfigured
        ? SupabaseService.loadNotifications()
        : Future.value([]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          TextButton(
            onPressed: () async {
              await SupabaseService.markNotificationsRead();
              setState(() {
                _notifications = SupabaseService.loadNotifications();
              });
            },
            child: const Text('تعليم كمقروء'),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _notifications,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final notifications = snapshot.data ?? [];
          if (notifications.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/Notification.svg',
                      height: 56,
                      width: 56,
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF8A9492),
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'لا توجد إشعارات جديدة',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ستظهر هنا تحديثات الإعلانات والمحادثات.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _notifications = SupabaseService.loadNotifications();
              });
              await _notifications;
            },
            child: ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                final type =
                    notification['notification_type'] as String? ?? '';
                final icon = type == 'phone_reveal'
                    ? Icons.phone_in_talk_outlined
                    : type == 'listing_update'
                        ? Icons.campaign_outlined
                        : Icons.chat_bubble_outline;
                final unread = notification['read_at'] == null;
                return ListTile(
                  tileColor: unread
                      ? Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.35)
                      : null,
                  leading: CircleAvatar(child: Icon(icon)),
                  title: Text(
                    notification['title'] as String? ?? 'إشعار',
                    style: TextStyle(
                      fontWeight:
                          unread ? FontWeight.w800 : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    notification['body'] as String? ?? '',
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
