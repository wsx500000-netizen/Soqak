import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants.dart';
import '../../models/listing_model.dart';
import '../../route/route_constants.dart';
import '../../services/local_database.dart';
import '../../services/supabase_service.dart';
import '../auth/views/login_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.listing,
    this.conversationId,
    this.listingId,
    this.name = 'البائع',
    this.isSupport = false,
  });

  final ListingModel? listing;
  final String? conversationId;
  final String? listingId;
  final String name;
  final bool isSupport;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

enum _InboxFilter { all, verified, selling, buying, unread, favorite }

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _announcements = [];
  List<Map<String, Object?>> _localMessages = [];
  List<Map<String, Object?>> _localConversations = [];
  Stream<List<Map<String, dynamic>>>? _messageStream;
  Stream<List<Map<String, dynamic>>>? _supportMessageStream;
  String? _conversationId;
  String? _error;
  bool _loaded = false;
  bool _sending = false;
  _InboxFilter _filter = _InboxFilter.all;
  int _unreadCount = 0;
  bool _offlineInbox = false;
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _recordingTimer;
  int _recordingSeconds = 0;
  bool _isRecording = false;

  bool get _usesSupabase => SupabaseService.isConfigured;
  bool get _isInbox =>
      !widget.isSupport &&
      widget.listing == null &&
      widget.conversationId == null &&
      widget.listingId == null;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _recorder.dispose();
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (widget.isSupport) {
      await _initializeSupport();
      return;
    }
    if (!_usesSupabase) {
      if (_isInbox) {
        await _loadLocalInbox();
      } else {
        await _loadLocalMessages();
      }
      return;
    }
    if (SupabaseService.currentUser == null) {
      if (mounted) setState(() => _loaded = true);
      return;
    }
    try {
      if (widget.listing != null) {
        _conversationId =
            await SupabaseService.createOrGetConversation(widget.listing!.id);
        _messageStream = SupabaseService.watchMessages(_conversationId!);
        await SupabaseService.markConversationRead(_conversationId!);
      } else if (widget.conversationId != null) {
        _conversationId = widget.conversationId;
        _messageStream = SupabaseService.watchMessages(_conversationId!);
        await SupabaseService.markConversationRead(_conversationId!);
      } else if (_isInbox) {
        await _loadRemoteInbox();
        _offlineInbox = false;
      }
      _error = null;
    } catch (error) {
      debugPrint('Chat initialization failed: $error');
      _error = 'تعذر تحميل المحادثات. تحقق من الاتصال وحاول مجددًا.';
      if (_isInbox) {
        await _loadLocalInbox();
        _error = null;
      }
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _initializeSupport() async {
    if (!_usesSupabase) {
      await _loadLocalMessages();
      return;
    }
    if (SupabaseService.currentUser == null) {
      if (mounted) setState(() => _loaded = true);
      return;
    }
    try {
      _supportMessageStream = SupabaseService.watchSupportMessages();
      _error = null;
    } catch (error) {
      debugPrint('Support chat initialization failed: $error');
      _error = 'تعذر تحميل محادثة الدعم.';
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _loadRemoteInbox() async {
    final results = await Future.wait([
      SupabaseService.loadConversations(),
      SupabaseService.loadAnnouncements(),
      SupabaseService.unreadConversationCount(),
    ]);
    _conversations = results[0] as List<Map<String, dynamic>>;
    _announcements = results[1] as List<Map<String, dynamic>>;
    _unreadCount = results[2] as int;
    final db = await LocalDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.delete('chats');
      for (final conversation in _conversations.take(60)) {
        await txn.insert('chats', {
          'name': conversation['other_user_name'] as String? ??
              conversation['listing_title'] as String? ??
              'المحادثة',
          'listingId': conversation['listing_id'] as String?,
          'text': conversation['last_message'] as String? ?? '',
          'sentByMe': 0,
          'createdAt': conversation['last_message_at'] as String? ??
              DateTime.now().toIso8601String(),
        });
      }
    });
  }

  Future<void> _loadLocalInbox() async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT c.*
      FROM chats c
      INNER JOIN (
        SELECT COALESCE(listingId, name) AS chat_key, MAX(id) AS max_id
        FROM chats
        GROUP BY COALESCE(listingId, name)
      ) latest ON c.id = latest.max_id
      ORDER BY c.id DESC
    ''');
    if (!mounted) return;
    setState(() {
      _localConversations = rows;
      _loaded = true;
      _offlineInbox = true;
    });
  }

  Future<void> _loadLocalMessages() async {
    final db = await LocalDatabase.instance.database;
    final listingId = widget.listing?.id ?? widget.listingId;
    final rows = listingId != null
        ? await db.query(
            'chats',
            where: 'listingId = ?',
            whereArgs: [listingId],
            orderBy: 'id ASC',
          )
        : await db.query(
            'chats',
            where: 'name = ?',
            whereArgs: [widget.isSupport ? 'خدمة العملاء' : widget.name],
            orderBy: 'id ASC',
          );
    if (!mounted) return;
    setState(() {
      _localMessages = rows;
      _loaded = true;
    });
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      if (widget.isSupport && _usesSupabase) {
        await SupabaseService.sendSupportMessage(body);
      } else if (_usesSupabase) {
        if (_conversationId == null) {
          throw StateError('المحادثة غير جاهزة.');
        }
        await SupabaseService.sendChatMessage(_conversationId!, body);
      } else {
        final db = await LocalDatabase.instance.database;
        await db.insert('chats', {
          'name': widget.isSupport ? 'خدمة العملاء' : widget.name,
          'listingId': widget.listing?.id ?? widget.listingId,
          'text': body,
          'sentByMe': 1,
          'createdAt': DateTime.now().toIso8601String(),
        });
        await _loadLocalMessages();
      }
      _controller.clear();
    } catch (error) {
      debugPrint('Chat send failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إرسال الرسالة. حاول مجددًا.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _startRecording() async {
    if (!_usesSupabase || _conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('التسجيل متاح بعد فتح محادثة سحابية.')),
      );
      return;
    }
    try {
      if (!await _recorder.hasPermission()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('يرجى السماح للتطبيق باستخدام المايكروفون.'),
            ),
          );
        }
        return;
      }
      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/soqak-${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 16000,
        ),
        path: path,
      );
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordingSeconds++);
      });
    } catch (error) {
      debugPrint('Start recording failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر بدء التسجيل الصوتي.')),
        );
      }
    }
  }

  Future<void> _stopRecording({required bool cancel}) async {
    if (!_isRecording) return;
    _recordingTimer?.cancel();
    final path = await _recorder.stop();
    setState(() {
      _isRecording = false;
    });
    if (cancel) {
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      return;
    }
    if (path == null || _conversationId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال التسجيل. حاول مجددًا.')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final file = File(path);
      if (!await file.exists()) throw StateError('Recording file missing.');
      final bytes = await file.readAsBytes();
      final objectPath = await SupabaseService.uploadChatMedia(
        conversationId: _conversationId!,
        bytes: bytes,
        fileName: 'voice-note.m4a',
      );
      await SupabaseService.sendChatAudio(
        conversationId: _conversationId!,
        objectPath: objectPath,
        durationSeconds: _recordingSeconds,
      );
    } catch (error) {
      debugPrint('Send recording failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر رفع الرسالة الصوتية.')),
        );
      }
    } finally {
      try {
        await File(path).delete();
      } catch (_) {}
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendFile() async {
    if (!_usesSupabase || _conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('إرسال الملفات متاح في المحادثات السحابية.')),
      );
      return;
    }
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'xls',
          'xlsx',
          'ppt',
          'pptx',
          'txt',
          'jpg',
          'jpeg',
          'png',
          'webp',
        ],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) throw StateError('Selected file cannot be read.');
      setState(() => _sending = true);
      final objectPath = await SupabaseService.uploadChatMedia(
        conversationId: _conversationId!,
        bytes: bytes,
        fileName: file.name,
      );
      await SupabaseService.sendChatFile(
        conversationId: _conversationId!,
        objectPath: objectPath,
        fileName: file.name,
        fileSize: file.size,
      );
    } catch (error) {
      debugPrint('Send file failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر رفع الملف. حاول مجددًا.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    if (!_usesSupabase || _conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رفع الصور متاح عند تفعيل السحابة.')),
      );
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('التقاط صورة'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('اختيار من الصور'),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    setState(() => _sending = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1280,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final objectPath = await SupabaseService.uploadChatImage(
        conversationId: _conversationId!,
        bytes: Uint8List.fromList(bytes),
        fileName: picked.name,
      );
      await SupabaseService.sendChatImage(
        conversationId: _conversationId!,
        objectPath: objectPath,
      );
    } catch (error) {
      debugPrint('Chat image send failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر رفع وإرسال الصورة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInbox) {
      return _buildInboxScaffold();
    }
    final title = widget.isSupport
        ? 'خدمة العملاء'
        : widget.listing?.title ?? widget.name;
    final user = SupabaseService.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (!widget.isSupport && _conversationId != null)
            PopupMenuButton<String>(
              onSelected: _handleRoomAction,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'block',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.report_gmailerrorred_outlined),
                    title: Text('حظر وإبلاغ'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.delete_outline),
                    title: Text('حذف الدردشة'),
                  ),
                ),
                PopupMenuItem(
                  value: 'favorite',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.star_outline),
                    title: Text('إضافة إلى المفضلة'),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _usesSupabase && user == null
          ? _buildSignInPrompt()
          : !_usesSupabase
              ? _buildConversation()
              : _buildConversation(),
    );
  }

  Widget _buildInboxScaffold() {
    if (_usesSupabase && SupabaseService.currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('دردشاتي')),
        body: _buildSignInPrompt(),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('دردشاتي'),
            if (_unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5484D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () =>
                Navigator.pushNamed(context, preferencesScreenRoute),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: () => Navigator.pushNamed(
              context,
              notificationsScreenRoute,
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'مركز المساعدة',
            onPressed: () =>
                Navigator.pushNamed(context, supportChatScreenRoute),
            icon: const Icon(Icons.support_agent_rounded),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError(_error!)
              : Column(
                  children: [
                    _buildSearchAndFilters(),
                    Expanded(child: _buildInbox()),
                  ],
                ),
    );
  }

  Widget _buildSearchAndFilters() => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو عنوان الإعلان',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _filterChip('الكل', _InboxFilter.all),
                _filterChip('حساب موثق', _InboxFilter.verified),
                _filterChip('البيع', _InboxFilter.selling),
                _filterChip('الشراء', _InboxFilter.buying),
                _filterChip('غير مقروء', _InboxFilter.unread),
                _filterChip('المفضلة', _InboxFilter.favorite),
              ],
            ),
          ),
        ],
      );

  Widget _filterChip(String label, _InboxFilter value) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == value,
          onSelected: (_) => setState(() => _filter = value),
        ),
      );

  Widget _buildInbox() {
    if (_usesSupabase && !_offlineInbox) {
      final query = _searchController.text.trim();
      var conversations = _conversations.where((conversation) {
        final name =
            conversation['other_user_name'] as String? ?? '';
        final title =
            conversation['listing_title'] as String? ?? '';
        if (query.isNotEmpty &&
            !name.contains(query) &&
            !title.contains(query)) {
          return false;
        }
        switch (_filter) {
          case _InboxFilter.verified:
            return conversation['other_is_verified'] == true;
          case _InboxFilter.selling:
            return conversation['is_selling'] == true;
          case _InboxFilter.buying:
            return conversation['is_selling'] != true;
          case _InboxFilter.unread:
            return (conversation['unread_count'] as num? ?? 0) > 0;
          case _InboxFilter.favorite:
            return conversation['is_favorite'] == true;
          case _InboxFilter.all:
            return true;
        }
      }).toList();

      final announcement = _announcements.isEmpty
          ? null
          : _announcements.first;
      return RefreshIndicator(
        onRefresh: _initialize,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (announcement != null)
              _officialChatCard(
                announcement['title'] as String? ?? 'إدارة سوقك',
                announcement['body'] as String? ?? '',
              ),
            if (conversations.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 48, 24, 24),
                child: Text(
                  'لا توجد محادثات مطابقة.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              ...conversations.map(_remoteConversationTile),
          ],
        ),
      );
    }

    if (_localConversations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد محادثات بعد. افتح إعلاناً واضغط «محادثة».',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _initialize,
      child: ListView.separated(
        itemCount: _localConversations.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final row = _localConversations[index];
          return ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.chat_bubble_outline),
            ),
            title: Text(row['name'] as String? ?? 'المحادثة'),
            subtitle: Text(row['text'] as String? ?? ''),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ChatScreen(
                  listingId: row['listingId'] as String?,
                  name: row['name'] as String? ?? 'المحادثة',
                  conversationId: null,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _officialChatCard(String title, String body) => Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Material(
          color: const Color(0xFFF1F7F5),
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            leading: const CircleAvatar(
              backgroundColor: primaryColor,
              child: Icon(Icons.verified_rounded, color: Colors.white),
            ),
            title: Row(
              children: [
                const Expanded(
                  child: Text(
                    'إدارة سوقك',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const Icon(
                  Icons.verified,
                  size: 18,
                  color: primaryColor,
                ),
              ],
            ),
            subtitle: Text(
              '$title — $body',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.push_pin_outlined),
            onTap: () => _openAnnouncement(title, body),
          ),
        ),
      );

  void _openAnnouncement(String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  CircleAvatar(
                    backgroundColor: primaryColor,
                    child: Icon(Icons.verified, color: Colors.white),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'إدارة سوقك',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Icon(Icons.push_pin_outlined),
                ],
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _remoteConversationTile(Map<String, dynamic> conversation) {
    final name = conversation['other_user_name'] as String? ?? 'مستخدم سوقك';
    final title = conversation['listing_title'] as String? ?? 'إعلان';
    final lastMessage = conversation['last_message'] as String? ?? '';
    final unread = (conversation['unread_count'] as num? ?? 0).toInt();
    final verified = conversation['other_is_verified'] == true;
    final favorite = conversation['is_favorite'] == true;
    final imageUrl = conversation['listing_image_url'] as String? ?? '';
    final time = DateTime.tryParse(
      conversation['last_message_at'] as String? ?? '',
    )?.toLocal();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundImage: imageUrl.isEmpty ? null : NetworkImage(imageUrl),
          child: imageUrl.isEmpty
              ? Text(name.isEmpty ? 'م' : name.substring(0, 1))
              : null,
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (verified)
              const Icon(Icons.verified, size: 17, color: primaryColor),
            if (favorite)
              const Padding(
                padding: EdgeInsetsDirectional.only(start: 4),
                child: Icon(Icons.star_rounded, size: 16, color: Colors.amber),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              lastMessage.isEmpty ? 'ابدأ المحادثة' : lastMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (time != null)
              Text(
                '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            if (unread > 0)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$unread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ChatScreen(
              conversationId: conversation['conversation_id'] as String,
              name: name,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInPrompt() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              const Text(
                'سجّل الدخول لمزامنة المحادثات والإشعارات.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => LoginScreen(
                      redirectRoute: chatScreenRoute,
                    ),
                  ),
                ),
                child: const Text('تسجيل الدخول'),
              ),
            ],
          ),
        ),
      );

  Widget _buildConversation() {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _buildError(_error!);
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F1),
            border: Border.all(color: const Color(0xFFB42318)),
          ),
          child: const Text(
            '⚠️ تنبيه: قم بتفقد المنتج جيداً قبل شرائه • لا تقم بإرسال المال مسبقاً.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFB42318),
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
        Expanded(
          child: _usesSupabase
              ? widget.isSupport
                  ? _buildSupportMessages()
                  : _buildRemoteMessages()
              : _buildLocalMessages(),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _isRecording
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5484D)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          color: Color(0xFFE5484D),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'جاري التسجيل 00:${_recordingSeconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: Color(0xFFB42318),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              _stopRecording(cancel: true),
                          child: const Text('إلغاء'),
                        ),
                        IconButton.filled(
                          onPressed: () =>
                              _stopRecording(cancel: false),
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      IconButton(
                        tooltip: 'إرفاق صورة',
                        onPressed: _sending ? null : _pickAndSendImage,
                        icon: const Icon(Icons.camera_alt_rounded),
                      ),
                      IconButton(
                        tooltip: 'إرسال ملف',
                        onPressed: _sending ? null : _pickAndSendFile,
                        icon: const Icon(Icons.attach_file_rounded),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          maxLines: 4,
                          minLines: 1,
                          maxLength: 2000,
                          onChanged: (_) => setState(() {}),
                          decoration:
                              const InputDecoration(hintText: 'اكتب رسالتك'),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onLongPressStart: (_) => _startRecording(),
                        onLongPressEnd: (_) => _stopRecording(cancel: false),
                        child: IconButton(
                          tooltip: 'تسجيل صوتي',
                          onPressed: _startRecording,
                          icon: const Icon(Icons.mic_rounded),
                        ),
                      ),
                      IconButton.filled(
                        onPressed: _sending ||
                                _controller.text.trim().isEmpty
                            ? null
                            : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildRemoteMessages() {
    final stream = _messageStream;
    if (stream == null) return _buildError('تعذر فتح تدفق الرسائل.');
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _buildError('تعذر تحميل الرسائل.');
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _messageList(
          snapshot.data!,
          (message) =>
              message['sender_id'] == SupabaseService.currentUser?.id,
        );
      },
    );
  }

  Widget _buildSupportMessages() {
    final stream = _supportMessageStream;
    if (stream == null) return _buildError('تعذر فتح محادثة الدعم.');
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _messageList(
          snapshot.data!,
          (message) =>
              message['sender_id'] == SupabaseService.currentUser?.id,
        );
      },
    );
  }

  Widget _buildLocalMessages() => _messageList(
        _localMessages,
        (message) => message['sentByMe'] == 1,
      );

  Widget _messageList(
    List<Map<String, dynamic>> messages,
    bool Function(Map<String, dynamic>) isMine,
  ) {
    if (messages.isEmpty) {
      return const Center(child: Text('ابدأ المحادثة بإرسال رسالة.'));
    }
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[messages.length - index - 1];
        final mine = isMine(message);
        final system = message['message_type'] == 'system';
        final imageType = message['message_type'] == 'image';
        final createdAt = message['created_at'] ?? message['createdAt'];
        final time = _formatTime(createdAt);
        final body = (message['body'] ?? message['text'] ?? '') as String;

        if (system) {
          return Align(
            alignment: Alignment.center,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3CD),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF704B00),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          );
        }
        return Align(
          alignment:
              mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 300),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            decoration: BoxDecoration(
              color: mine
                  ? primaryColor
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft:
                    mine ? const Radius.circular(16) : const Radius.circular(4),
                bottomRight:
                    mine ? const Radius.circular(4) : const Radius.circular(16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (imageType &&
                    ((message['image_path'] is String &&
                            (message['image_path'] as String).isNotEmpty) ||
                        (message['media_path'] is String &&
                            (message['media_path'] as String).isNotEmpty)))
                  _ChatImage(
                    (message['image_path'] is String &&
                            (message['image_path'] as String).isNotEmpty)
                        ? message['image_path'] as String
                        : message['media_path'] as String,
                  )
                else if (message['message_type'] == 'audio')
                  _AudioMessage(
                    objectPath: message['media_path'] as String? ?? '',
                    durationSeconds:
                        (message['duration_seconds'] as num? ?? 0).toInt(),
                  )
                else if (message['message_type'] == 'file')
                  _FileMessage(
                    objectPath: message['media_path'] as String? ?? '',
                    fileName: message['media_name'] as String? ??
                        message['body'] as String? ??
                        'ملف',
                    fileSize: (message['media_size'] as num? ?? 0).toInt(),
                  )
                else
                  Text(
                    body,
                    style: TextStyle(
                      color: mine
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                      height: 1.45,
                    ),
                  ),
                if (time.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    time,
                    style: TextStyle(
                      color: mine
                          ? const Color(0xCCFFFFFF)
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTime(Object? value) {
    if (value == null) return '';
    final date = value is DateTime
        ? value
        : DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _handleRoomAction(String action) async {
    if (_conversationId == null) return;
    if (action == 'delete') {
      await SupabaseService.hideConversation(_conversationId!);
      if (mounted) {
        Navigator.pop(context);
      }
    } else if (action == 'favorite') {
      await SupabaseService.toggleConversationFavorite(_conversationId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث المفضلة.')),
        );
      }
    } else if (action == 'block') {
      await _showBlockDialog();
    }
  }

  Future<void> _showBlockDialog() async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('حظر وإبلاغ'),
            content: TextField(
              controller: reasonController,
              maxLength: 120,
              decoration: const InputDecoration(
                hintText: 'سبب الإبلاغ',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, reasonController.text.trim().length >= 2),
                child: const Text('حظر وإبلاغ'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || _conversationId == null) return;
    try {
      await SupabaseService.reportAndBlockConversation(
        conversationId: _conversationId!,
        reason: reasonController.text.trim(),
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم الحظر وإرسال البلاغ.')),
        );
      }
    } catch (error) {
      debugPrint('Block/report failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تنفيذ الإجراء.')),
        );
      }
    } finally {
      reasonController.dispose();
    }
  }

  Widget _buildError(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _initialize,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
}

class _ChatImage extends StatefulWidget {
  const _ChatImage(this.objectPath);
  final String objectPath;

  @override
  State<_ChatImage> createState() => _ChatImageState();
}

class _ChatImageState extends State<_ChatImage> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    if (LocalDatabase.dataSaverEnabled && !_revealed) {
      return SizedBox(
        width: 220,
        height: 140,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _revealed = true),
          icon: const Icon(Icons.image_outlined),
          label: const Text('عرض الصورة'),
        ),
      );
    }
    return FutureBuilder<String>(
      future: SupabaseService.signedChatImageUrl(widget.objectPath),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            width: 220,
            height: 160,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            snapshot.data!,
            width: 220,
            height: 220,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}

class _AudioMessage extends StatefulWidget {
  const _AudioMessage({
    required this.objectPath,
    required this.durationSeconds,
  });

  final String objectPath;
  final int durationSeconds;

  @override
  State<_AudioMessage> createState() => _AudioMessageState();
}

class _AudioMessageState extends State<_AudioMessage> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  StreamSubscription<void>? _completeSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.durationSeconds);
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
    _positionSubscription = _player.onPositionChanged.listen((position) {
      if (mounted) setState(() => _position = position);
    });
    _durationSubscription = _player.onDurationChanged.listen((duration) {
      if (duration > Duration.zero && mounted) {
        setState(() => _duration = duration);
      }
    });
  }

  @override
  void dispose() {
    _completeSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
        if (mounted) setState(() => _playing = false);
        return;
      }
      final url =
          await SupabaseService.signedChatMediaUrl(widget.objectPath);
      await _player.play(UrlSource(url));
      if (mounted) setState(() => _playing = true);
    } catch (error) {
      debugPrint('Audio playback failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تشغيل المقطع الصوتي.')),
        );
      }
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration.inMilliseconds == 0
        ? 0.0
        : (_position.inMilliseconds / _duration.inMilliseconds)
            .clamp(0.0, 1.0)
            .toDouble();
    return SizedBox(
      width: 220,
      child: Row(
        children: [
          IconButton(
            onPressed: _toggle,
            icon: Icon(
              _playing
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_fill_rounded,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 4),
                Text(
                  _formatDuration(
                    _playing ? _position : _duration,
                  ),
                  style: const TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FileMessage extends StatelessWidget {
  const _FileMessage({
    required this.objectPath,
    required this.fileName,
    required this.fileSize,
  });

  final String objectPath;
  final String fileName;
  final int fileSize;

  String get _sizeLabel {
    if (fileSize >= 1024 * 1024) {
      return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (fileSize >= 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '$fileSize بايت';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: OutlinedButton(
        onPressed: () async {
          try {
            final url =
                await SupabaseService.signedChatMediaUrl(objectPath);
            final opened = await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            );
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تعذر فتح الملف الآن.')),
              );
            }
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تعذر فتح الملف الآن.')),
              );
            }
          }
        },
        child: Row(
          children: [
            const Icon(Icons.attach_file_rounded),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _sizeLabel,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
