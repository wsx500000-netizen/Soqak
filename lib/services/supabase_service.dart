import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/listing_model.dart';

class SupabaseService {
  SupabaseService._();

  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => _url.isNotEmpty && _anonKey.isNotEmpty;
  static bool get isPartiallyConfigured =>
      _url.isNotEmpty != _anonKey.isNotEmpty;

  static Future<void> initialize() async {
    if (_url.isEmpty && _anonKey.isEmpty) return;
    if (_url.isEmpty || _anonKey.isEmpty) {
      throw StateError(
        'Set both SUPABASE_URL and SUPABASE_ANON_KEY to enable Supabase.',
      );
    }
    final uri = Uri.tryParse(_url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.host == 'localhost') {
      throw StateError('SUPABASE_URL must be a valid HTTPS project URL.');
    }
    if (_anonKey.trim().length < 20 ||
        _anonKey.contains('YOUR_') ||
        _anonKey.toLowerCase().contains('service_role')) {
      throw StateError(
        'SUPABASE_ANON_KEY must contain a publishable/anon client key.',
      );
    }

    await Supabase.initialize(url: _url, publishableKey: _anonKey);
  }

  static SupabaseClient get client => Supabase.instance.client;

  static User? get currentUser => isConfigured ? client.auth.currentUser : null;

  static Future<void> verifyConnection() async {
    if (!isConfigured) throw StateError('Supabase is not configured.');
    await client.from('listings').select('id').limit(1);
  }

  static Future<void> signOut() async {
    if (!isConfigured) return;
    await client.auth.signOut();
  }

  static Future<void> deleteMyAccount() async {
    if (!isConfigured) throw StateError('Supabase is not configured.');
    if (currentUser == null) throw StateError('Sign in before deleting account.');
    await client.rpc('delete_my_account');
  }

  static Future<bool> signIn(String email, String password) async {
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) return false;
    return _isCurrentUserActive(user.id);
  }

  static Future<void> sendPasswordResetEmail(String email) async {
    await client.auth.resetPasswordForEmail(email.trim());
  }

  static Future<void> updatePassword(String password) async {
    await client.auth.updateUser(UserAttributes(password: password));
  }

  static Future<void> resendSignUpConfirmation(String email) async {
    await client.auth.resend(type: OtpType.email, email: email.trim());
  }

  static Future<void> sendPhoneOtp(String phone) async {
    await client.auth.signInWithOtp(phone: phone.trim());
  }

  static Future<bool> verifyPhoneOtp(String phone, String token) async {
    final response = await client.auth.verifyOTP(
      phone: phone.trim(),
      token: token.trim(),
      type: OtpType.sms,
    );
    final user = response.user;
    if (user == null) return false;
    return _isCurrentUserActive(user.id);
  }

  static Future<bool> _isCurrentUserActive(String userId) async {
    final profile = await client
        .from('profiles')
        .select('is_active')
        .eq('id', userId)
        .maybeSingle();
    if (profile == null || profile['is_active'] != true) {
      await client.auth.signOut();
      return false;
    }
    return true;
  }

  static Future<bool> signUp(String email, String password) async {
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    return response.user != null && response.session != null;
  }

  static Future<bool> get hasStaffAccess async {
    final user = currentUser;
    if (user == null) return false;
    final profile = await client
        .from('profiles')
        .select('role,is_active')
        .eq('id', user.id)
        .maybeSingle();
    return profile != null &&
        profile['is_active'] == true &&
        const {'admin', 'supervisor'}.contains(profile['role']);
  }

  static Future<Set<String>> loadFavorites() async {
    final user = currentUser;
    if (user == null) return {};
    final rows = await client
        .from('favorites')
        .select('listing_id')
        .eq('user_id', user.id);
    return rows.map((row) => row['listing_id'] as String).toSet();
  }

  static Future<void> mergeLocalPreferences({
    required Set<String> favoriteIds,
  }) async {
    final user = currentUser;
    if (user == null) return;

    if (favoriteIds.isNotEmpty) {
      await client.from('favorites').upsert(
            favoriteIds
                .map((id) => {'user_id': user.id, 'listing_id': id})
                .toList(),
            onConflict: 'user_id,listing_id',
            ignoreDuplicates: true,
          );
    }
  }

  static Future<void> setFavorite(String listingId, bool isFavorite) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in to sync favorites.');
    if (isFavorite) {
      await client.from('favorites').upsert(
        {'user_id': user.id, 'listing_id': listingId},
        onConflict: 'user_id,listing_id',
        ignoreDuplicates: true,
      );
    } else {
      await client
          .from('favorites')
          .delete()
          .eq('user_id', user.id)
          .eq('listing_id', listingId);
    }
  }

  static Future<List<Map<String, dynamic>>> loadConversations() async {
    final user = currentUser;
    if (user == null) return [];
    final rows = await client.rpc('get_my_conversations');
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> loadAnnouncements() async {
    final rows = await client
        .from('system_announcements')
        .select('id,title,body,published_at')
        .eq('is_active', true)
        .order('published_at', ascending: false)
        .limit(20);
    return rows.cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> loadNotifications() async {
    final user = currentUser;
    if (user == null) return [];
    final rows = await client
        .from('user_notifications')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.cast<Map<String, dynamic>>();
  }

  static Future<Map<String, double>> loadExchangeRates() async {
    if (!isConfigured) {
      return const {'SAR_TO_YER': 640, 'USD_TO_YER': 2400};
    }
    final rows = await client
        .from('exchange_rates')
        .select('code,yer_per_unit');
    final result = <String, double>{
      'SAR_TO_YER': 640,
      'USD_TO_YER': 2400,
    };
    for (final row in rows) {
      final code = row['code'] as String?;
      final value = (row['yer_per_unit'] as num?)?.toDouble();
      if (code != null && value != null && value > 0) {
        result[code] = value;
      }
    }
    return result;
  }

  static Future<int> unreadConversationCount() async {
    final conversations = await loadConversations();
    return conversations.fold<int>(
      0,
      (total, conversation) =>
          total + (conversation['unread_count'] as num? ?? 0).toInt(),
    );
  }

  static Future<bool> toggleConversationFavorite(
    String conversationId,
  ) async {
    final response = await client.rpc(
      'toggle_conversation_favorite',
      params: {'target_conversation_id': conversationId},
    );
    return response == true;
  }

  static Future<void> hideConversation(String conversationId) async {
    await client.rpc(
      'hide_conversation',
      params: {'target_conversation_id': conversationId},
    );
  }

  static Future<void> markConversationRead(String conversationId) async {
    await client.rpc(
      'mark_conversation_read',
      params: {'target_conversation_id': conversationId},
    );
  }

  static Future<void> reportAndBlockConversation({
    required String conversationId,
    required String reason,
    String details = '',
  }) async {
    await client.rpc(
      'report_and_block_conversation',
      params: {
        'target_conversation_id': conversationId,
        'target_reason': reason,
        'target_details': details,
      },
    );
  }

  static Future<Map<String, bool>> loadMyChatPreferences() async {
    final user = currentUser;
    if (user == null) return {};
    final row = await client
        .from('user_preferences')
        .select(
          'chat_notifications,phone_reveal_notifications,listing_updates,show_online_status',
        )
        .eq('user_id', user.id)
        .maybeSingle();
    if (row == null) return {};
    return {
      'chat_notifications': row['chat_notifications'] as bool? ?? true,
      'phone_reveal_notifications':
          row['phone_reveal_notifications'] as bool? ?? true,
      'listing_updates': row['listing_updates'] as bool? ?? true,
      'show_online_status': row['show_online_status'] as bool? ?? true,
    };
  }

  static Future<void> saveMyChatPreferences(
    Map<String, bool> preferences,
  ) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before saving preferences.');
    await client.from('user_preferences').upsert({
      'user_id': user.id,
      ...preferences,
    });
  }

  static Future<void> markNotificationsRead() async {
    final user = currentUser;
    if (user == null) return;
    await client
        .from('user_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', user.id)
        .isFilter('read_at', null);
  }

  static Future<List<ListingModel>> loadSellerListings(String sellerId) async {
    final rows = await client
        .from('listings')
        .select()
        .eq('created_by', sellerId)
        .eq('status', 'approved')
        .order('created_at', ascending: false);
    return rows.map(_listingFromRow).toList();
  }

  static Future<Map<String, Object?>?> loadSellerProfile(
    String sellerId,
  ) async {
    final response = await client.rpc(
      'get_public_seller_profile',
      params: {'target_seller_id': sellerId},
    );
    if (response is! List || response.isEmpty) return null;
    return Map<String, Object?>.from(response.first as Map);
  }

  static Future<Map<String, Object?>?> loadMySellerProfile() async {
    final user = currentUser;
    if (user == null) return null;
    final response = await client
        .from('profiles')
        .select('full_name,avatar_url')
        .eq('id', user.id)
        .maybeSingle();
    return response == null ? null : Map<String, Object?>.from(response);
  }

  static Future<void> updateMySellerProfile({
    required String fullName,
    required String avatarUrl,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before updating your profile.');
    final response = await client
        .from('profiles')
        .update({'full_name': fullName.trim(), 'avatar_url': avatarUrl.trim()})
        .eq('id', user.id)
        .select('id')
        .maybeSingle();
    if (response == null) {
      throw StateError('Seller profile not found or cannot be updated.');
    }
  }

  static Future<List<Map<String, Object?>>> loadSellerReviews(
    String sellerId,
  ) async {
    final rows = await client
        .from('seller_reviews')
        .select('id,reviewer_id,listing_id,rating,comment,created_at')
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);
    return rows.cast<Map<String, Object?>>();
  }

  static Future<void> createSellerReview({
    required String sellerId,
    required String listingId,
    required int rating,
    required String comment,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before rating a seller.');
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'Must be between 1 and 5.');
    }
    await client.from('seller_reviews').insert({
      'seller_id': sellerId,
      'reviewer_id': user.id,
      'listing_id': listingId,
      'rating': rating,
      'comment': comment.trim(),
    });
  }

  static Future<String> createOrGetConversation(String listingId) async {
    final response = await client.rpc(
      'get_or_create_conversation',
      params: {'target_listing_id': listingId},
    );
    if (response is! String) {
      throw StateError('Supabase returned an invalid conversation identifier.');
    }
    return response;
  }

  static Stream<List<Map<String, dynamic>>> watchMessages(
    String conversationId,
  ) {
    return client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at')
        .map((rows) => rows);
  }

  static Stream<List<Map<String, dynamic>>> watchSupportMessages() {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before opening support chat.');
    return client
        .from('support_messages')
        .stream(primaryKey: ['id'])
        .eq('user_id', user.id)
        .order('created_at')
        .map((rows) => rows);
  }

  static Future<void> sendSupportMessage(String body) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before sending a message.');
    await client.from('support_messages').insert({
      'user_id': user.id,
      'sender_id': user.id,
      'body': body.trim(),
    });
  }

  static Future<void> sendChatMessage(
    String conversationId,
    String body,
  ) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before sending a message.');
    await client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': user.id,
      'body': body.trim(),
      'message_type': 'text',
    });
  }

  static Future<String> uploadChatMedia({
    required String conversationId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading chat media.');
    if (bytes.isEmpty) throw ArgumentError('The selected file is empty.');
    if (bytes.lengthInBytes > 25 * 1024 * 1024) {
      throw ArgumentError('The selected file must be smaller than 25 MB.');
    }
    final extension = fileName.contains('.')
        ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase()
        : 'bin';
    final objectPath =
        '${user.id}/$conversationId/${DateTime.now().microsecondsSinceEpoch}-$fileName';
    await client.storage.from('chat-media').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            upsert: false,
            contentType: _mediaContentType(extension),
          ),
        );
    return objectPath;
  }

  static String _mediaContentType(String extension) {
    return switch (extension) {
      'pdf' => 'application/pdf',
      'doc' => 'application/msword',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt' => 'application/vnd.ms-powerpoint',
      'pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'txt' => 'text/plain',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      _ => 'application/octet-stream',
    };
  }

  static Future<String> signedChatMediaUrl(String objectPath) async {
    return client.storage
        .from('chat-media')
        .createSignedUrl(objectPath, 60 * 60);
  }

  static Future<void> sendChatAudio({
    required String conversationId,
    required String objectPath,
    required int durationSeconds,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before sending audio.');
    await client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': user.id,
      'body': 'رسالة صوتية',
      'message_type': 'audio',
      'media_path': objectPath,
      'duration_seconds': durationSeconds,
    });
  }

  static Future<void> sendChatFile({
    required String conversationId,
    required String objectPath,
    required String fileName,
    required int fileSize,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before sending files.');
    await client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': user.id,
      'body': fileName,
      'message_type': 'file',
      'media_path': objectPath,
      'media_name': fileName,
      'media_size': fileSize,
    });
  }

  static Future<String> uploadChatImage({
    required String conversationId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading chat images.');
    if (bytes.isEmpty) throw ArgumentError('Chat image cannot be empty.');
    if (bytes.lengthInBytes > 10 * 1024 * 1024) {
      throw ArgumentError('Chat image must be smaller than 10 MB.');
    }
    final extension = fileName.contains('.')
        ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase()
        : 'jpg';
    final safeExtension =
        const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
            ? extension
            : 'jpg';
    final objectPath =
        '${user.id}/$conversationId/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await client.storage.from('chat-images').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            upsert: false,
            contentType: safeExtension == 'png'
                ? 'image/png'
                : safeExtension == 'webp'
                    ? 'image/webp'
                    : 'image/jpeg',
          ),
        );
    return objectPath;
  }

  static Future<String> signedChatImageUrl(String objectPath) async {
    final url = await client.storage
        .from('chat-images')
        .createSignedUrl(objectPath, 60 * 60);
    return url;
  }

  static Future<void> sendChatImage({
    required String conversationId,
    required String objectPath,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before sending chat images.');
    await client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': user.id,
      'body': 'صورة',
      'message_type': 'image',
      'image_path': objectPath,
      'media_path': objectPath,
    });
  }

  static Future<void> revealSellerPhone(String listingId) async {
    if (currentUser == null) {
      throw StateError('Sign in before revealing a seller phone number.');
    }
    await client.rpc(
      'reveal_seller_phone',
      params: {'target_listing_id': listingId},
    );
  }

  static Future<List<ListingModel>> loadListings({
    String? query,
    String? category,
    String? countryCode,
    String? city,
    String? district,
    String? currency,
    String? subcategory,
    String? condition,
    int? minPrice,
    int? maxPrice,
  }) async {
    final rows = await client.rpc(
      'search_listings',
      params: {
        'search_text': query?.trim().isEmpty == true ? null : query?.trim(),
        'target_country_code': countryCode,
        'target_city': city,
        'target_district': district,
        'target_currency': currency,
        'target_subcategory': subcategory,
        'target_category': category,
        'min_price': minPrice,
        'max_price': maxPrice,
        'target_condition': condition,
      },
    );
    if (rows is! List) {
      throw StateError('Supabase returned an invalid listing result.');
    }
    return rows
        .map((row) => _listingFromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  static Future<List<ListingModel>> loadMyListings() async {
    final user = currentUser;
    if (user == null) return [];
    final rows = await client
        .from('listings')
        .select()
        .eq('created_by', user.id)
        .order('created_at', ascending: false);
    return rows.map(_listingFromRow).toList();
  }

  static Future<List<Map<String, Object?>>> loadAdminListings() async {
    final rows = await client
        .from('listings')
        .select()
        .order('created_at', ascending: false);
    return rows.cast<Map<String, Object?>>();
  }

  static Future<void> createListing(ListingModel listing) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before creating a listing.');
    await client.from('listings').insert({
      'id': listing.id,
      'title': listing.title,
      'category': listing.category,
      'location': listing.location,
      'country_code': listing.countryCode,
      'city': listing.city.isEmpty ? listing.location : listing.city,
      'district': listing.district,
      'subcategory': listing.subcategory,
      'price': listing.price,
      'currency': listing.currency,
      'condition': listing.condition,
      'phone_number': listing.phoneNumber,
      'whatsapp_number': listing.whatsappNumber,
      'image_url': listing.imageUrl,
      'image_urls': listing.imageUrls.isEmpty
          ? (listing.imageUrl.isEmpty ? <String>[] : [listing.imageUrl])
          : listing.imageUrls,
      'description': listing.description,
      'created_by': user.id,
      'status': 'pending',
    });
  }

  static Future<void> updateMyPendingListing(ListingModel listing) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before editing a listing.');
    final response = await client
        .from('listings')
        .update({
          'title': listing.title,
          'category': listing.category,
          'location': listing.location,
          'country_code': listing.countryCode,
          'city': listing.city.isEmpty ? listing.location : listing.city,
          'district': listing.district,
          'subcategory': listing.subcategory,
          'price': listing.price,
          'currency': listing.currency,
          'condition': listing.condition,
          'phone_number': listing.phoneNumber,
          'whatsapp_number': listing.whatsappNumber,
          'image_url': listing.imageUrl,
          'image_urls': listing.imageUrls.isEmpty
              ? (listing.imageUrl.isEmpty ? <String>[] : [listing.imageUrl])
              : listing.imageUrls,
          'description': listing.description,
          'status': 'pending',
        })
        .eq('id', listing.id)
        .eq('created_by', user.id)
        .inFilter('status', ['pending', 'approved'])
        .select('id')
        .maybeSingle();
    if (response == null) {
      throw StateError('Listing not found or cannot be edited.');
    }
  }

  static Future<void> markListingSold(String listingId) async {
    final response = await client.rpc(
      'mark_listing_sold',
      params: {'target_listing_id': listingId},
    );
    if (response != null) {
      throw StateError('Supabase returned an unexpected sold status response.');
    }
  }

  static Future<String> uploadListingImage(String filePath) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading an image.');
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    return uploadListingImageBytes(
      bytes,
      fileName: filePath.split(Platform.pathSeparator).last,
    );
  }

  static Future<String> uploadListingImageBytes(
    Uint8List bytes, {
    String fileName = 'listing.jpg',
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading an image.');
    if (bytes.isEmpty) throw ArgumentError('Listing image cannot be empty.');
    if (bytes.lengthInBytes > 10 * 1024 * 1024) {
      throw ArgumentError('Listing image must be smaller than 10 MB.');
    }

    final extension = fileName.contains('.')
        ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase()
        : 'jpg';
    final safeExtension =
        const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
            ? extension
            : 'jpg';
    final objectPath =
        '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await client.storage.from('listing-images').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: safeExtension == 'png'
                ? 'image/png'
                : safeExtension == 'webp'
                    ? 'image/webp'
                    : 'image/jpeg',
          ),
        );
    return client.storage.from('listing-images').getPublicUrl(objectPath);
  }

  static Future<void> moderateListing(String id, String status) async {
    await client.rpc(
      'moderate_listing',
      params: {'target_listing_id': id, 'target_status': status},
    );
  }

  static Future<void> setListingFeatured(String id, bool isFeatured) async {
    await client.rpc(
      'set_listing_featured',
      params: {'target_listing_id': id, 'featured': isFeatured},
    );
  }

  static Future<void> reportListing({
    required String listingId,
    required String reason,
    String details = '',
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before reporting a listing.');
    await client.from('reports').insert({
      'listing_id': listingId,
      'reporter_id': user.id,
      'reason': reason,
      'details': details.trim(),
    });
  }

  static Future<List<Map<String, Object?>>> loadReports() async {
    if (!isConfigured) return [];
    final rows = await client
        .from('reports')
        .select(
          'id,listing_id,reporter_id,reason,details,status,created_at,listings(title)',
        )
        .order('created_at', ascending: false);
    return rows.cast<Map<String, Object?>>();
  }

  static Future<void> updateReportStatus(String id, String status) async {
    await client.rpc(
      'set_report_status',
      params: {'target_report_id': id, 'target_status': status},
    );
  }

  static Future<void> deleteListing(String id) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before deleting a listing.');
    final listing = await client
        .from('listings')
        .select('image_url,image_urls')
        .eq('id', id)
        .eq('created_by', user.id)
        .maybeSingle();
    final objectPaths = _listingImageObjectPaths(listing);
    if (objectPaths.isNotEmpty) {
      await client.storage.from('listing-images').remove(objectPaths);
    }
    await client
        .from('listings')
        .delete()
        .eq('id', id)
        .eq('created_by', user.id);
  }

  static Future<void> deleteListingAsStaff(String id) async {
    if (currentUser == null || !await hasStaffAccess) {
      throw StateError('Staff access is required to delete this listing.');
    }
    final listing = await client
        .from('listings')
        .select('image_url,image_urls')
        .eq('id', id)
        .maybeSingle();
    if (listing == null) throw StateError('Listing not found.');
    final objectPaths = _listingImageObjectPaths(listing);
    if (objectPaths.isNotEmpty) {
      await client.storage.from('listing-images').remove(objectPaths);
    }
    await client.from('listings').delete().eq('id', id);
  }

  static List<String> _listingImageObjectPaths(Map<String, dynamic>? listing) {
    final imageUrls = <String>[
      if (listing?['image_url'] is String &&
          (listing!['image_url'] as String).isNotEmpty)
        listing['image_url'] as String,
      if (listing?['image_urls'] is List)
        for (final value in listing!['image_urls'] as List) value.toString(),
    ].toSet();
    const marker = '/storage/v1/object/public/listing-images/';
    return [
      for (final imageUrl in imageUrls)
        if (imageUrl.isNotEmpty && imageUrl.contains(marker))
          Uri.decodeFull(
            imageUrl.substring(imageUrl.indexOf(marker) + marker.length),
          ),
    ];
  }

  static Future<List<Map<String, Object?>>> loadProfiles() async {
    final rows = await client
        .from('profiles')
        .select('id,email,role,is_active,created_at')
        .order('created_at', ascending: false);
    return rows.cast<Map<String, Object?>>();
  }

  static Future<void> setProfileActive(String id, bool isActive) async {
    await client.rpc(
      'set_profile_active',
      params: {'target_user_id': id, 'active': isActive},
    );
  }

  static Future<List<Map<String, Object?>>> loadPaidServices() async {
    final rows = await client
        .from('service_catalog')
        .select()
        .eq('is_active', true)
        .order('price');
    return rows.cast<Map<String, Object?>>();
  }

  static Future<String> createServicePayment({
    required String serviceId,
    String? listingId,
    required String provider,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before buying a paid service.');
    final response = await client.rpc(
      'create_service_payment',
      params: {
        'target_service_id': serviceId,
        'target_listing_id': listingId,
        'target_provider': provider,
      },
    );
    if (response is! String) {
      throw StateError('Supabase returned an invalid payment identifier.');
    }
    return response;
  }

  static Future<List<Map<String, Object?>>> loadPaymentOrders() async {
    final user = currentUser;
    if (user == null) return [];
    final rows = await client
        .from('payment_orders')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false);
    return rows.cast<Map<String, Object?>>();
  }

  static Future<void> cancelPaymentOrder(String paymentId) async {
    final response = await client.rpc(
      'cancel_service_payment',
      params: {'target_payment_id': paymentId},
    );
    if (response != null) {
      throw StateError('Supabase returned an unexpected payment response.');
    }
  }

  static ListingModel _listingFromRow(Map<String, dynamic> row) => ListingModel(
        id: row['id'] as String,
        title: row['title'] as String,
        category: row['category'] as String,
        location: row['location'] as String,
        countryCode: row['country_code'] as String? ?? 'YE',
        city: (row['city'] as String? ?? '').isEmpty
            ? row['location'] as String? ?? ''
            : row['city'] as String,
        district: row['district'] as String? ?? '',
        subcategory: row['subcategory'] as String? ?? '',
        price: (row['price'] as num).toInt(),
        currency: row['currency'] as String? ?? 'YER',
        condition: row['condition'] as String? ?? 'used',
        phoneNumber: row['phone_number'] as String? ?? '',
        whatsappNumber: row['whatsapp_number'] as String? ?? '',
        imageUrl: row['image_url'] as String? ?? '',
        imageUrls: (row['image_urls'] is List)
            ? (row['image_urls'] as List)
                .map((value) => value.toString())
                .where((value) => value.isNotEmpty)
                .toList()
            : (row['image_url'] as String? ?? '').isEmpty
                ? const <String>[]
                : [row['image_url'] as String],
        description: row['description'] as String? ?? '',
        isFeatured: row['is_featured'] as bool? ?? false,
        status: row['status'] as String? ?? 'approved',
        createdBy: row['created_by'] as String?,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      );
}
