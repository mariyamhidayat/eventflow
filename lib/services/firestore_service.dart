import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/profile_image_upload_result.dart';
import '../models/user_model.dart';
import '../models/guest_model.dart';
import '../models/vendor_model.dart';
import '../models/budget_item_model.dart';
import '../models/task_model.dart';
import '../models/event_model.dart';
import '../models/timeline_item_model.dart';
import '../models/notification_model.dart';
import '../models/venue_item_model.dart';
import '../exceptions/event_required_exception.dart';
import '../services/preferences_service.dart';
import '../ utils/event_selection_utils.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _currentUserId => _auth.currentUser?.uid;

  void _requireAuth() {
    if (_currentUserId == null) {
      throw StateError('Please sign in again to save.');
    }
  }

  static String? _memoryEventId;
  static String? _memoryEventName;
  static String? _memoryEventLocation;

  static String? get cachedActiveEventId => _memoryEventId;

  static String? get cachedActiveEventName => _memoryEventName;

  static String? get cachedActiveEventLocation => _memoryEventLocation;

  /// Loads cached event id from preferences so saves skip extra Firestore reads.
  static void warmEventCache() {
    final cachedId = PreferencesService.instance.getSelectedEventId();
    if (cachedId != null && cachedId.isNotEmpty) {
      _memoryEventId = cachedId;
    }
  }

  static void rememberActiveEvent(
    String id, {
    String? title,
    String? location,
  }) {
    _memoryEventId = id;
    if (title != null && title.isNotEmpty) {
      _memoryEventName = title;
    }
    if (location != null && location.isNotEmpty) {
      _memoryEventLocation = location;
    }
  }

  void _cacheActiveEvent(
    String id, {
    String? title,
    String? location,
  }) {
    rememberActiveEvent(id, title: title, location: location);
    unawaited(PreferencesService.instance.saveSelectedEventId(id));
  }

  bool _eventAccessibleToUser(
    Map<String, dynamic> data,
    String docId,
    String userId,
  ) {
    final owner = data['userId'] as String?;
    if (owner != null && owner.isNotEmpty) {
      return owner == userId;
    }
    // Legacy events without userId stay visible until claimed on save.
    return true;
  }

  EventModel _eventFromDoc(DocumentSnapshot doc) {
    return EventModel.fromJson(
      doc.data() as Map<String, dynamic>,
      doc.id,
    );
  }

  List<EventModel> _parseAccessibleEvents(QuerySnapshot snapshot, String userId) {
    final events = <EventModel>[];
    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (!_eventAccessibleToUser(data, doc.id, userId)) continue;
      events.add(_eventFromDoc(doc));
    }
    return events;
  }

  /// Resolves the active event id or throws [EventRequiredException].
  Future<String> requireActiveEventId() async {
    if (_memoryEventId != null && _memoryEventId!.isNotEmpty) {
      return _memoryEventId!;
    }

    final prefs = PreferencesService.instance;
    final cachedId = prefs.getSelectedEventId();
    if (cachedId != null && cachedId.isNotEmpty) {
      _memoryEventId = cachedId;
      return cachedId;
    }

    final userId = _currentUserId;
    if (userId == null) {
      throw StateError('Please sign in again to save.');
    }

    try {
      final ownedSnapshot = await _eventsRef
          .where('userId', isEqualTo: userId)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 10));
      var events = _parseAccessibleEvents(ownedSnapshot, userId);

      if (events.isEmpty) {
        final legacySnapshot = await _eventsRef
            .limit(50)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 10));
        events = _parseAccessibleEvents(legacySnapshot, userId);
      }

      final active = resolveActiveEvent(events, prefs);
      if (active == null || active.id.isEmpty) {
        throw const EventRequiredException();
      }

      _cacheActiveEvent(active.id, title: active.title);
      return active.id;
    } on FirebaseException catch (e) {
      throw StateError(_firestoreErrorMessage(e));
    }
  }

  Future<Map<String, dynamic>> _payloadWithEventId(
    Map<String, dynamic> data, {
    String? eventId,
  }) async {
    final resolvedId = (eventId != null && eventId.isNotEmpty)
        ? eventId
        : await requireActiveEventId();
    return {...data, 'eventId': resolvedId};
  }

  Future<void> _ensureActiveEventForMutation() async {
    await requireActiveEventId();
  }

  // Users Collection Reference
  CollectionReference get _usersRef => _db.collection('users');

  // Get a single user by ID
  Future<UserModel?> getUser(String uid) async {
    try {
      DocumentSnapshot doc = await _usersRef.doc(uid).get();
      if (doc.exists) {
        return UserModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // Update user profile
  Future<void> updateUser(String uid, Map<String, dynamic> data) async {
    await _usersRef.doc(uid).set(data, SetOptions(merge: true));
  }

  /// Creates `users/{uid}` on first auth if missing; fills gaps on return visits.
  Future<void> ensureUserDocument(
    User user, {
    String? fullName,
    String? role,
  }) async {
    final uid = user.uid;
    final snapshot = await _usersRef.doc(uid).get();

    if (!snapshot.exists) {
      final model = UserModel(
        uid: uid,
        fullName: fullName ?? user.displayName ?? 'New User',
        email: user.email ?? '',
        role: role ?? 'Organizer',
        profileImageUrl: user.photoURL,
      );
      await _usersRef.doc(uid).set(model.toJson());
      return;
    }

    final data = snapshot.data() as Map<String, dynamic>? ?? {};
    final updates = <String, dynamic>{};

    final authEmail = user.email ?? '';
    if (authEmail.isNotEmpty &&
        (data['email'] ?? '').toString().trim().isEmpty) {
      updates['email'] = authEmail;
    }

    final resolvedName = fullName ?? user.displayName ?? '';
    if (resolvedName.isNotEmpty &&
        (data['fullName'] ?? data['name'] ?? '').toString().trim().isEmpty) {
      updates['fullName'] = resolvedName;
    }

    if (role != null &&
        role.isNotEmpty &&
        (data['role'] ?? '').toString().trim().isEmpty) {
      updates['role'] = role;
    }

    final photo = user.photoURL;
    if (photo != null &&
        photo.isNotEmpty &&
        (data['profileImageUrl'] ?? data['photoUrl'] ?? '')
            .toString()
            .trim()
            .isEmpty) {
      updates['profileImageUrl'] = photo;
    }

    if (updates.isNotEmpty) {
      await updateUser(uid, updates);
    }
  }

  List<String> _profileStorageBucketCandidates() {
    final configured = Firebase.app().options.storageBucket?.trim();
    final projectId = Firebase.app().options.projectId?.trim() ?? '';
    final buckets = <String>[];
    if (configured != null && configured.isNotEmpty) {
      buckets.add(configured);
    }
    if (projectId.isNotEmpty) {
      buckets.add('$projectId.appspot.com');
      buckets.add('$projectId.firebasestorage.app');
    }
    return buckets.toSet().toList();
  }

  FirebaseStorage _storageForBucket(String bucket) {
    return FirebaseStorage.instanceFor(bucket: bucket);
  }

  bool _isStorageBucketMissing(FirebaseException e) {
    final code = e.code.toLowerCase();
    final message = (e.message ?? '').toLowerCase();
    if (code == 'bucket-not-found') return true;
    if (code == 'not-found' && message.contains('bucket')) return true;
    if (message.contains('bucket') &&
        (message.contains('not exist') || message.contains('does not exist'))) {
      return true;
    }
    return false;
  }

  static const int _profileImageMaxBase64Chars = 900000;

  /// Compresses, tries Firebase Storage, then saves to Firestore if Storage fails.
  Future<ProfileImageUploadResult> uploadProfileImage(
    String uid,
    XFile imageFile,
  ) async {
    if (uid.isEmpty) {
      throw Exception('User not signed in.');
    }

    final bytes = await _compressProfileImage(imageFile);
    if (bytes.isEmpty) {
      throw Exception('Could not read image file.');
    }

    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      customMetadata: {'uid': uid},
    );

    FirebaseException? lastError;
    for (final bucket in _profileStorageBucketCandidates()) {
      try {
        final storageRef = _storageForBucket(bucket)
            .ref()
            .child('profile_images')
            .child('$uid.jpg');
        await _putProfileImage(storageRef, bytes, metadata);
        final downloadUrl = await storageRef.getDownloadURL();
        await _usersRef.doc(uid).set(
          {
            'profileImageUrl': downloadUrl,
            'profileImageBase64': FieldValue.delete(),
          },
          SetOptions(merge: true),
        );
        return ProfileImageUploadResult(downloadUrl: downloadUrl);
      } on FirebaseException catch (e) {
        lastError = e;
      } catch (_) {
        // Try next bucket or Firestore fallback.
      }
    }

    return _saveProfileImageToFirestore(uid, bytes, lastError);
  }

  Future<Uint8List> _compressProfileImage(XFile imageFile) async {
    if (!kIsWeb && imageFile.path.isNotEmpty) {
      final compressed = await FlutterImageCompress.compressWithFile(
        imageFile.path,
        minWidth: 512,
        minHeight: 512,
        quality: 72,
        format: CompressFormat.jpeg,
      );
      if (compressed != null && compressed.isNotEmpty) {
        return Uint8List.fromList(compressed);
      }
    }

    final raw = await imageFile.readAsBytes();
    if (raw.isEmpty) return Uint8List(0);

    final compressed = await FlutterImageCompress.compressWithList(
      raw,
      minWidth: 512,
      minHeight: 512,
      quality: 72,
      format: CompressFormat.jpeg,
    );
    if (compressed.isNotEmpty) {
      return Uint8List.fromList(compressed);
    }
    return Uint8List.fromList(raw);
  }

  Future<void> _putProfileImage(
    Reference storageRef,
    Uint8List bytes,
    SettableMetadata metadata,
  ) async {
    await storageRef.putData(bytes, metadata);
  }

  Future<ProfileImageUploadResult> _saveProfileImageToFirestore(
    String uid,
    Uint8List bytes,
    FirebaseException? storageError,
  ) async {
    final base64Data = base64Encode(bytes);
    if (base64Data.length > _profileImageMaxBase64Chars) {
      throw Exception(
        'Image is too large. Choose a smaller photo or crop it.',
      );
    }

    try {
      await _usersRef.doc(uid).set(
        {
          'profileImageBase64': base64Data,
          'profileImageUrl': FieldValue.delete(),
        },
        SetOptions(merge: true),
      );
      return ProfileImageUploadResult(
        base64Data: base64Data,
        savedToFirestoreOnly: true,
      );
    } catch (e) {
      if (storageError != null) {
        throw Exception(_storageErrorMessage(storageError));
      }
      throw Exception('Could not save profile photo. Please try again.');
    }
  }

  String _storageErrorMessage(FirebaseException e) {
    if (_isStorageBucketMissing(e)) {
      return 'Firebase Storage is not enabled. Open Firebase Console → Storage → Get started, then run: firebase deploy --only storage';
    }
    switch (e.code) {
      case 'object-not-found':
        return 'Photo upload failed. Please try again.';
      case 'unauthorized':
      case 'permission-denied':
        return 'Not allowed to upload. Deploy storage.rules: firebase deploy --only storage';
      case 'unauthenticated':
        return 'Please sign in again to upload photos.';
      case 'canceled':
        return 'Upload was canceled.';
      case 'unknown':
        return e.message ?? 'Storage upload failed.';
      default:
        return e.message ?? 'Storage upload failed (${e.code}).';
    }
  }

  // Guests Collection Reference
  CollectionReference get _guestsRef => _db.collection('guests');

  // Get stream of guests
  Stream<List<GuestModel>> getGuestsStream() {
    return _guestsRef.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return GuestModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Add a new guest
  Future<String> addGuest(GuestModel guest, {String? eventId}) async {
    _requireAuth();
    final Map<String, dynamic> data;
    if (eventId != null && eventId.isNotEmpty) {
      data = {...guest.toJson(), 'eventId': eventId};
    } else {
      data = await _payloadWithEventId(guest.toJson());
    }
    final docRef = await _persistDocAdd(_guestsRef, data);
    unawaited(_syncGuestNotification(docRef.id, guest));
    return docRef.id;
  }

  // Update a guest status or details
  Future<void> updateGuest(String id, Map<String, dynamic> data) async {
    await _ensureActiveEventForMutation();
    await _guestsRef.doc(id).update(data);
    if (data.containsKey('status')) {
      final doc = await _guestsRef.doc(id).get();
      if (doc.exists) {
        final guest = GuestModel.fromJson(
          doc.data() as Map<String, dynamic>,
          doc.id,
        );
        await _syncGuestNotification(id, guest);
      }
    }
  }

  // Delete a guest
  Future<void> deleteGuest(String id) async {
    await _ensureActiveEventForMutation();
    await _guestsRef.doc(id).delete();
  }

  // Vendors Collection Reference
  CollectionReference get _vendorsRef => _db.collection('vendors');

  // Get stream of vendors
  Stream<List<VendorModel>> getVendorsStream() {
    return _vendorsRef.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return VendorModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Get stream of a single vendor
  Stream<VendorModel> getVendorStream(String id) {
    return _vendorsRef.doc(id).snapshots().map((doc) {
      return VendorModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
    });
  }

  // Add a new vendor
  Future<void> addVendor(VendorModel vendor, {String? eventId}) async {
    _requireAuth();
    final data = await _payloadWithEventId(vendor.toJson(), eventId: eventId);
    final docRef = await _persistDocAdd(_vendorsRef, data);
    unawaited(_syncVendorNotification(docRef.id, vendor));
  }

  // Update a vendor
  Future<void> updateVendor(String id, Map<String, dynamic> data) async {
    await _ensureActiveEventForMutation();
    await _vendorsRef.doc(id).update(data);
    unawaited(_syncVendorNotificationAfterChange(id));
  }

  Future<void> _syncVendorNotificationAfterChange(String vendorId) async {
    final doc = await _vendorsRef.doc(vendorId).get();
    if (!doc.exists) return;
    final vendor = VendorModel.fromJson(
      doc.data() as Map<String, dynamic>,
      doc.id,
    );
    if (vendor.isBooked) {
      await _dismissVendorNotification(vendorId);
    } else if (_isVendorPending(vendor)) {
      await _syncVendorNotification(vendorId, vendor);
    } else {
      await _dismissVendorNotification(vendorId);
    }
  }

  /// Refreshes vendor alerts only (faster than full ensure).
  Future<void> syncVendorNotificationsOnly() async {
    await _syncVendorNotifications();
  }

  // Delete a vendor
  Future<void> deleteVendor(String id) async {
    await _ensureActiveEventForMutation();
    await _dismissVendorNotification(id);
    await _vendorsRef.doc(id).delete();
  }

  // Budget Items Collection Reference
  CollectionReference get _budgetItemsRef => _db.collection('budget_items');

  // Get stream of budget items
  Stream<List<BudgetItemModel>> getBudgetItemsStream() {
    return _budgetItemsRef.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return BudgetItemModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Add a new budget item
  Future<void> addBudgetItem(BudgetItemModel item, {String? eventId}) async {
    _requireAuth();
    final data = await _payloadWithEventId(item.toJson(), eventId: eventId);
    final docRef = await _persistDocAdd(_budgetItemsRef, data);
    final itemId = docRef.id;
    unawaited(_syncBudgetItemAfterAdd(itemId, item));
  }

  Future<void> _syncBudgetItemAfterAdd(
    String itemId,
    BudgetItemModel item,
  ) async {
    await _syncBudgetNotifications();
    if (item.status.toLowerCase() != 'paid') {
      await _syncBudgetItemNotification(itemId, item);
    }
  }

  // Update a budget item
  Future<void> updateBudgetItem(String id, Map<String, dynamic> data) async {
    await _ensureActiveEventForMutation();
    await _budgetItemsRef.doc(id).update(data);
    await _syncBudgetNotifications();
    if (data.containsKey('status')) {
      final status = data['status']?.toString().toLowerCase();
      if (status == 'paid') {
        await _dismissBudgetNotification(id);
      } else if (status == 'unpaid' || status == 'pending') {
        final doc = await _budgetItemsRef.doc(id).get();
        if (doc.exists) {
          final item = BudgetItemModel.fromJson(
            doc.data() as Map<String, dynamic>,
            doc.id,
          );
          await _syncBudgetItemNotification(id, item);
        }
      }
    }
  }

  // Delete a budget item
  Future<void> deleteBudgetItem(String id) async {
    await _budgetItemsRef.doc(id).delete();
  }

  // Tasks Collection Reference
  CollectionReference get _tasksRef => _db.collection('tasks');

  // Get stream of tasks
  Stream<List<TaskModel>> getTasksStream() {
    return _tasksRef.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return TaskModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Add a new task
  Future<void> addTask(TaskModel task, {String? eventId}) async {
    _requireAuth();
    final data = await _payloadWithEventId(task.toJson(), eventId: eventId);
    await _persistDocAdd(_tasksRef, data);
  }

  // Update a task
  Future<void> updateTask(String id, Map<String, dynamic> data) async {
    await _ensureActiveEventForMutation();
    await _tasksRef.doc(id).update(data);
  }

  // Delete a task
  Future<void> deleteTask(String id) async {
    await _ensureActiveEventForMutation();
    await _tasksRef.doc(id).delete();
  }

  // Events Collection Reference
  CollectionReference get _eventsRef => _db.collection('events');

  // Get stream of events
  Stream<List<EventModel>> getEventsStream() {
    final userId = _currentUserId;
    if (userId == null) {
      return Stream.value(const []);
    }

    return _eventsRef.snapshots().map((snapshot) {
      return _parseAccessibleEvents(snapshot, userId);
    });
  }

  Future<EventModel?> getEventById(
    String id, {
    bool preferServer = false,
  }) async {
    if (id.isEmpty) return null;
    try {
      final doc = await _eventsRef.doc(id).get(
        GetOptions(
          source: preferServer ? Source.server : Source.serverAndCache,
        ),
      );
      if (!doc.exists) return null;
      return EventModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
    } catch (e) {
      debugPrint('getEventById failed: $e');
      return null;
    }
  }

  bool get _useClientTimestamps => _isWindowsDesktop || kIsWeb;

  bool get _isWindowsDesktop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Avoid server timestamp resolution hangs on Windows and web.
  Object _timestampField() => _useClientTimestamps
      ? DateTime.now().toUtc().toIso8601String()
      : FieldValue.serverTimestamp();

  String _firestoreErrorMessage(FirebaseException e) {
    switch (e.code) {
      case 'unavailable':
        return 'Could not reach Firebase. Check your internet connection and try again.';
      case 'permission-denied':
        return 'You do not have permission to save. Please sign in again.';
      case 'failed-precondition':
        return 'Firebase is not ready yet. Please wait a moment and try again.';
      default:
        return e.message ?? 'Firebase save failed. Please try again.';
    }
  }

  /// Best-effort sync; does not throw (Windows often never acks pending writes).
  Future<void> flushPendingWrites() async {
    try {
      await _db.waitForPendingWrites().timeout(const Duration(seconds: 5));
    } on TimeoutException {
      debugPrint('flushPendingWrites timed out; local writes may still sync.');
    }
  }

  Future<bool> _docExists(DocumentReference ref) async {
    for (final source in [Source.cache, Source.server]) {
      try {
        final snap = await ref
            .get(GetOptions(source: source))
            .timeout(const Duration(seconds: 4));
        if (snap.exists) return true;
      } catch (e) {
        debugPrint('_docExists ($source) failed: $e');
      }
    }
    return false;
  }

  Future<void> _persistDocSet(
    DocumentReference ref,
    Map<String, dynamic> data, {
    SetOptions? options,
  }) async {
    await _persistWrite(
      () => options == null ? ref.set(data) : ref.set(data, options),
      verifySaved: () => _docExists(ref),
    );
  }

  Future<DocumentReference> _persistDocAdd(
    CollectionReference collection,
    Map<String, dynamic> data,
  ) async {
    final docRef = collection.doc();
    await _persistDocSet(docRef, data);
    return docRef;
  }

  Future<bool> _verifyEventFields(
    String eventId, {
    required String title,
    required String date,
  }) async {
    for (final source in [Source.cache, Source.server]) {
      try {
        final doc = await _eventsRef.doc(eventId).get(
          GetOptions(source: source),
        ).timeout(const Duration(seconds: 8));
        if (!doc.exists) continue;
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        if ((data['title'] as String?) == title &&
            (data['date'] as String?) == date) {
          return true;
        }
      } catch (e) {
        debugPrint('_verifyEventFields ($source) failed: $e');
      }
    }
    return false;
  }

  /// Runs a Firestore write; on slow ack, optionally verifies the doc was saved.
  Future<void> _persistWrite(
    Future<void> Function() write, {
    Future<bool> Function()? verifySaved,
  }) async {
    final ackTimeout = kIsWeb
        ? const Duration(seconds: 15)
        : const Duration(seconds: 8);
    try {
      await write().timeout(ackTimeout);
      return;
    } on FirebaseException catch (e) {
      throw StateError(_firestoreErrorMessage(e));
    }     on TimeoutException {
      debugPrint('Firestore write ack timed out; verifying saved data...');
      if (verifySaved != null) {
        try {
          final saved = await verifySaved().timeout(
            const Duration(seconds: 6),
            onTimeout: () => false,
          );
          if (saved) return;
        } catch (e) {
          debugPrint('verifySaved failed: $e');
        }
      }
      // Web/desktop often queue writes locally without a server ack.
      if (kIsWeb || _isWindowsDesktop) {
        unawaited(flushPendingWrites());
        return;
      }
      throw StateError(
        'Firebase save timed out. Check your internet connection and try again.',
      );
    }
  }

  String _resolveEventLocation({
    required EventModel existingEvent,
    required String title,
    required String venueLocation,
    String? baselineVenueLocation,
  }) {
    final baseline = (baselineVenueLocation ?? existingEvent.location).trim();
    final venueLoc = venueLocation.trim();

    // Venue untouched — keep the event's previous location.
    if (venueLoc.isEmpty || (baseline.isNotEmpty && venueLoc == baseline)) {
      if (existingEvent.location.trim().isNotEmpty) {
        return existingEvent.location.trim();
      }
      if (venueLoc.isNotEmpty) return venueLoc;
      return title.trim().isNotEmpty ? title.trim() : existingEvent.location;
    }

    return venueLoc;
  }

  Future<bool> _verifyVenueFields(
    String venueId, {
    required String title,
  }) async {
    for (final source in [Source.cache, Source.server]) {
      try {
        final doc = await _venueItemsRef.doc(venueId).get(
          GetOptions(source: source),
        ).timeout(const Duration(seconds: 8));
        if (!doc.exists) continue;
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        if ((data['title'] as String?) == title) return true;
      } catch (e) {
        debugPrint('_verifyVenueFields ($source) failed: $e');
      }
    }
    return false;
  }

  Future<bool> _verifyEventLocation(
    String eventId, {
    required String location,
  }) async {
    for (final source in [Source.cache, Source.server]) {
      try {
        final doc = await _eventsRef.doc(eventId).get(
          GetOptions(source: source),
        ).timeout(const Duration(seconds: 6));
        if (!doc.exists) continue;
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        if ((data['location'] as String?) == location) return true;
      } catch (e) {
        debugPrint('_verifyEventLocation ($source) failed: $e');
      }
    }
    return false;
  }

  /// Keeps stored contact/details when an incoming save only has partial fields.
  Future<VenueItemModel> _mergeVenueWithStored(VenueItemModel incoming) async {
    if (incoming.id.isEmpty) return incoming;
    final stored = await getVenueById(incoming.id);
    if (stored == null) return incoming;
    return stored.combineWith(incoming);
  }

  /// Builds a venue snapshot from event fields when no venue_items doc exists yet.
  VenueItemModel? venueFallbackFromEvent(EventModel event) {
    if (event.venueId.isEmpty &&
        event.venueName.isEmpty &&
        event.location.isEmpty) {
      return null;
    }
    return VenueItemModel(
      id: event.venueId,
      title: event.venueName.isNotEmpty ? event.venueName : 'Venue',
      location: event.location,
      status: 'pending',
    );
  }

  /// Saves venue + syncs event location/venueName in one batch (fast, one ack).
  Future<VenueItemModel> saveVenueLinkedToEvent({
    required VenueItemModel venue,
    required String eventId,
  }) async {
    _requireAuth();
    final userId = _currentUserId!;
    var venueId = venue.id;

    if (venueId.isEmpty) {
      try {
        final linked = await fetchVenueForEvent(eventId);
        venueId = linked?.id ?? '';
      } catch (e) {
        debugPrint('saveVenueLinkedToEvent fetchVenueForEvent failed: $e');
      }
    }
    if (venueId.isEmpty) {
      venueId = _venueItemsRef.doc().id;
    }

    final venueModel =
        await _mergeVenueWithStored(venue.copyWith(id: venueId));
    final location = venueModel.location.trim();
    final venueRef = _venueItemsRef.doc(venueId);

    await _persistWrite(
      () async {
        await venueRef.set(
          {
            ...venueModel.toJson(),
            'eventId': eventId,
          },
          SetOptions(merge: true),
        );
        await _eventsRef.doc(eventId).set(
          {
            'location': location,
            'venueName': venueModel.title,
            'venueId': venueId,
            'userId': userId,
            'updatedAt': _timestampField(),
          },
          SetOptions(merge: true),
        );
      },
      verifySaved: () => _docExists(venueRef),
    );

    _cacheActiveEvent(
      eventId,
      title: _memoryEventName,
      location: location,
    );
    return venueModel;
  }

  /// Returns the user's active event, or null if none exists.
  Future<EventModel?> fetchActiveEvent({bool preferServer = false}) async {
    try {
      final id = await requireActiveEventId();

      EventModel? event;
      if (preferServer) {
        try {
          event = await getEventById(id, preferServer: true);
        } catch (e, stack) {
          debugPrint('fetchActiveEvent server read failed: $e\n$stack');
        }
      }
      event ??= await getEventById(id, preferServer: false);

      return event;
    } on EventRequiredException {
      return null;
    }
  }

  // Add a new event
  Future<String> addEvent(EventModel event) async {
    _requireAuth();
    final userId = _currentUserId!;
    final docRef = _eventsRef.doc();
    final createdAt = _timestampField();
    await _persistDocSet(docRef, {
      ...event.toJson(),
      'userId': userId,
      'createdAt': createdAt,
      'updatedAt': createdAt,
    });
    _cacheActiveEvent(docRef.id, title: event.title);
    return docRef.id;
  }

  // Update an event (e.g. budget or guest capacity)
  Future<void> updateEvent(String id, Map<String, dynamic> data) async {
    _requireAuth();
    final userId = _currentUserId!;
    await _persistDocSet(
      _eventsRef.doc(id),
      {
        ...data,
        'userId': userId,
        'updatedAt': _timestampField(),
      },
      options: SetOptions(merge: true),
    );
    final title = data['title'] as String?;
    final location = data['location'] as String?;
    _cacheActiveEvent(
      id,
      title: title != null && title.isNotEmpty ? title : _memoryEventName,
      location: location != null && location.isNotEmpty
          ? location
          : _memoryEventLocation,
    );
  }

  /// Saves event + linked venue and propagates name/location across the app.
  Future<EventModel> saveEventWithVenue({
    required EventModel? existingEvent,
    required VenueItemModel venue,
    required String title,
    required String date,
    required int totalGuests,
    required double budget,
    String? baselineVenueLocation,
  }) async {
    _requireAuth();
    var venueId = venue.id;
    var venueModel = venue;

    if (existingEvent != null) {
      final eventId = existingEvent.id;
      if (venueId.isEmpty && existingEvent.venueId.isNotEmpty) {
        venueId = existingEvent.venueId;
        venueModel = venueModel.copyWith(id: venueId);
      }
      if (venueId.isEmpty) {
        final linked = await fetchVenueForEvent(eventId);
        if (linked != null) {
          venueId = linked.id;
          venueModel = venueModel.copyWith(id: venueId);
        }
      }
      if (venueId.isEmpty) {
        venueId = await addVenueItem(venueModel, eventId: eventId);
        venueModel = venueModel.copyWith(id: venueId);
      }

      final eventLocation = _resolveEventLocation(
        existingEvent: existingEvent,
        title: title,
        venueLocation: venueModel.location,
        baselineVenueLocation: baselineVenueLocation,
      );
      venueModel = await _mergeVenueWithStored(
        venueModel.copyWith(id: venueId, location: eventLocation),
      );

      await _persistWrite(
        () async {
          final batch = _db.batch();
          batch.set(
            _eventsRef.doc(eventId),
            {
              'title': title,
              'date': date,
              'location': eventLocation,
              'totalGuests': totalGuests,
              'budget': budget,
              'invitationMessage': existingEvent.invitationMessage,
              'venueId': venueId,
              'venueName': venueModel.title,
              'userId': _currentUserId!,
              'updatedAt': _timestampField(),
            },
            SetOptions(merge: true),
          );
          if (venueId.isNotEmpty) {
            batch.set(
              _venueItemsRef.doc(venueId),
              {
                ...venueModel.toJsonForMerge(),
                'eventId': eventId,
              },
              SetOptions(merge: true),
            );
          }
          await batch.commit();
        },
        verifySaved: () =>
            _verifyEventFields(eventId, title: title, date: date),
      );

      final updated = EventModel(
        id: eventId,
        title: title,
        date: date,
        location: eventLocation,
        totalGuests: totalGuests,
        budget: budget,
        invitationMessage: existingEvent.invitationMessage,
        venueId: venueId,
        venueName: venueModel.title,
      );
      _cacheActiveEvent(
        eventId,
        title: title,
        location: eventLocation,
      );
      unawaited(_propagateEventSideEffects(
        eventId,
        title: title,
        venue: venueModel,
      ));
      return updated;
    }

    final userId = _currentUserId!;
    final eventRef = _eventsRef.doc();
    final eventId = eventRef.id;

    if (venueId.isEmpty) {
      final venueRef = _venueItemsRef.doc();
      venueId = venueRef.id;
      venueModel = venueModel.copyWith(id: venueId);
      final venueData = {
        ...venueModel.toJson(),
        'eventId': eventId,
      };

      final createdAt = _timestampField();
      await _persistWrite(
        () async {
          await eventRef.set({
            'title': title,
            'date': date,
            'location': venueModel.location,
            'totalGuests': totalGuests,
            'budget': budget,
            'venueName': venueModel.title,
            'venueId': venueId,
            'userId': userId,
            'createdAt': createdAt,
            'updatedAt': createdAt,
          });
          await venueRef.set(venueData);
        },
        verifySaved: () =>
            _verifyEventFields(eventId, title: title, date: date),
      );
      unawaited(_syncVenueItemNotification(venueId, venueModel));
    } else {
      venueModel = await _mergeVenueWithStored(
        venueModel.copyWith(id: venueId),
      );
      final createdAt = _timestampField();
      await _persistWrite(
        () async {
          await eventRef.set({
            'title': title,
            'date': date,
            'location': venueModel.location,
            'totalGuests': totalGuests,
            'budget': budget,
            'venueName': venueModel.title,
            'venueId': venueId,
            'userId': userId,
            'createdAt': createdAt,
            'updatedAt': createdAt,
          });
          await updateVenueItem(
            venueId,
            venueModel.toJsonForMerge(),
            eventId: eventId,
          );
        },
        verifySaved: () =>
            _verifyEventFields(eventId, title: title, date: date),
      );
    }

    final created = EventModel(
      id: eventId,
      title: title,
      date: date,
      location: venueModel.location,
      totalGuests: totalGuests,
      budget: budget,
      venueId: venueId,
      venueName: venueModel.title,
    );
    _cacheActiveEvent(eventId, title: title);
    unawaited(_propagateEventSideEffects(
      eventId,
      title: title,
      venue: venueModel,
    ));
    return created;
  }

  /// Notification + venue alert sync after event save (non-blocking for the save ack).
  Future<void> _propagateEventSideEffects(
    String eventId, {
    required String title,
    required VenueItemModel venue,
  }) async {
    try {
      await propagateEventChanges(
        eventId,
        title: title,
        venue: venue,
      );
    } catch (e, stack) {
      debugPrint('Event side-effect sync failed: $e\n$stack');
    }
  }

  /// Updates in-memory cache, notifications, and venue alerts after event edits.
  Future<void> propagateEventChanges(
    String eventId, {
    required String title,
    required VenueItemModel venue,
  }) async {
    _cacheActiveEvent(eventId, title: title);

    final userId = _currentUserId;
    if (userId != null) {
      final notifications = await _notificationsRef
          .where('userId', isEqualTo: userId)
          .get();
      if (notifications.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final doc in notifications.docs) {
          batch.update(doc.reference, {'eventName': title});
        }
        await batch.commit();
      }
    }

    if (venue.id.isNotEmpty) {
      await _dismissVenueNotification(venue.id);
    }
  }

  Future<void> deleteEvent(String id) async {
    _requireAuth();
    await _eventsRef.doc(id).delete();
    if (_memoryEventId == id) {
      _memoryEventId = null;
      _memoryEventName = null;
      unawaited(PreferencesService.instance.saveSelectedEventId(null));
    }
  }

  Future<void> saveInvitationMessage(String eventId, String message) async {
    await _eventsRef.doc(eventId).update({
      'invitationMessage': message,
      'invitationUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> logInvitationShare(String eventId, String channel) async {
    final field = channel == 'whatsapp'
        ? 'lastWhatsAppShareAt'
        : 'lastEmailShareAt';
    await _eventsRef.doc(eventId).update({
      field: FieldValue.serverTimestamp(),
    });
  }

  // Timeline Collection Reference
  CollectionReference get _timelineRef => _db.collection('timeline_items');

  // Get stream of timeline items
  Stream<List<TimelineItemModel>> getTimelineStream() {
    return _timelineRef.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return TimelineItemModel.fromJson(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Add a new timeline item
  Future<void> addTimelineItem(TimelineItemModel item, {String? eventId}) async {
    _requireAuth();
    final data = await _payloadWithEventId(item.toJson(), eventId: eventId);
    await _persistDocAdd(_timelineRef, data);
  }

  // Delete a timeline item
  Future<void> deleteTimelineItem(String id) async {
    await _ensureActiveEventForMutation();
    await _timelineRef.doc(id).delete();
  }

  // Venue Items Collection Reference
  CollectionReference get _venueItemsRef => _db.collection('venue_items');

  Stream<List<VenueItemModel>> getVenueItemsStream({String? eventId}) {
    final query = eventId != null && eventId.isNotEmpty
        ? _venueItemsRef.where('eventId', isEqualTo: eventId)
        : _venueItemsRef;
    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map(
            (doc) => VenueItemModel.fromJson(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();
    });
  }

  Stream<VenueItemModel> getVenueStream(String id) {
    return _venueItemsRef.doc(id).snapshots().map((doc) {
      return VenueItemModel.fromJson(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
    });
  }

  Future<VenueItemModel?> getVenueById(
    String id, {
    bool preferServer = false,
  }) async {
    if (id.isEmpty) return null;

    Future<VenueItemModel?> readFrom(Source source) async {
      try {
        final doc = await _venueItemsRef.doc(id).get(
          GetOptions(source: source),
        );
        if (!doc.exists) return null;
        return VenueItemModel.fromJson(
          doc.data() as Map<String, dynamic>,
          doc.id,
        );
      } catch (e) {
        debugPrint('getVenueById ($source) failed: $e');
        return null;
      }
    }

    if (preferServer) {
      final fromServer = await readFrom(Source.server);
      if (fromServer != null) return fromServer;
    }

    return readFrom(Source.serverAndCache);
  }

  Future<VenueItemModel?> fetchVenueForEvent(String eventId) async {
    if (eventId.isEmpty) return null;

    try {
      final event = await getEventById(eventId);
      if (event != null && event.venueId.isNotEmpty) {
        final linked = await getVenueById(event.venueId);
        if (linked != null) return linked;
      }

      final snapshot = await _venueItemsRef
          .where('eventId', isEqualTo: eventId)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache));
      if (snapshot.docs.isEmpty) return null;
      final doc = snapshot.docs.first;
      return VenueItemModel.fromJson(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
    } catch (e) {
      debugPrint('fetchVenueForEvent failed: $e');
      return null;
    }
  }

  Future<String> addVenueItem(VenueItemModel item, {String? eventId}) async {
    _requireAuth();
    final data = await _payloadWithEventId(item.toJson(), eventId: eventId);
    final docRef = _venueItemsRef.doc();
    await _persistDocSet(docRef, data);
    unawaited(_syncVenueItemNotification(docRef.id, item));
    return docRef.id;
  }

  Future<void> updateVenueItem(
    String id,
    Map<String, dynamic> data, {
    String? eventId,
  }) async {
    _requireAuth();
    final payload = (eventId != null && eventId.isNotEmpty)
        ? {...data, 'eventId': eventId}
        : data;
    await _persistDocSet(
      _venueItemsRef.doc(id),
      payload,
      options: SetOptions(merge: true),
    );
    if (data.containsKey('status')) {
      unawaited(_syncVenueStatusNotification(id));
    }
  }

  /// Keeps the active event's [location] and [venueName] in sync with a venue.
  Future<void> syncEventFromVenue(
    VenueItemModel venue, {
    String? eventId,
  }) async {
    final resolvedEventId =
        eventId ?? _memoryEventId ?? await requireActiveEventId();
    await saveVenueLinkedToEvent(venue: venue, eventId: resolvedEventId);
  }

  Future<void> _syncVenueStatusNotification(String id) async {
    final doc = await _venueItemsRef.doc(id).get();
    if (!doc.exists) return;
    final item = VenueItemModel.fromJson(
      doc.data() as Map<String, dynamic>,
      doc.id,
    );
    await _syncVenueItemNotification(id, item);
  }

  Future<void> deleteVenueItem(String id) async {
    await _ensureActiveEventForMutation();
    await _venueItemsRef.doc(id).delete();
    await _dismissVenueNotification(id);
  }

  Future<void> confirmVenueItem(String id) async {
    await updateVenueItem(id, {'status': 'confirmed'});
    await _dismissVenueNotification(id);
  }

  Future<void> _syncVenueItemNotification(
    String itemId,
    VenueItemModel item,
  ) async {
    await _dismissVenueNotification(itemId);
  }

  Future<void> _dismissVenueNotification(String itemId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: 'venue_$itemId')
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({'isDismissed': true, 'isRead': true});
    }
  }

  Future<void> _syncVenueNotifications() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('type', isEqualTo: 'venue_pending')
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({'isDismissed': true, 'isRead': true});
    }
  }

  // Notifications Collection Reference
  CollectionReference get _notificationsRef => _db.collection('notifications');

  Stream<List<AppNotificationModel>> getNotificationsStream() {
    final userId = _currentUserId;
    if (userId == null) {
      return Stream.value([]);
    }

    return _notificationsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final notifications = snapshot.docs
              .map(
                (doc) => AppNotificationModel.fromJson(
                  doc.data() as Map<String, dynamic>,
                  doc.id,
                ),
              )
              .where((n) => !n.isDismissed)
              .toList();
          notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return notifications;
        });
  }

  Stream<int> getUnreadNotificationCountStream() {
    final userId = _currentUserId;
    if (userId == null) {
      return Stream.value(0);
    }

    return _notificationsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => AppNotificationModel.fromJson(
                  doc.data() as Map<String, dynamic>,
                  doc.id,
                ),
              )
              .where((n) => !n.isDismissed && !n.isRead)
              .length,
        );
  }

  Future<String?> _getActiveEventName() async {
    if (_memoryEventName != null && _memoryEventName!.isNotEmpty) {
      return _memoryEventName;
    }

    final prefs = PreferencesService.instance;
    final cachedId = prefs.getSelectedEventId();
    if (cachedId != null && cachedId.isNotEmpty) {
      final doc = await _eventsRef.doc(cachedId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        _memoryEventName = data['title'] as String? ?? 'Event';
        _memoryEventId ??= cachedId;
        return _memoryEventName;
      }
    }

    final snapshot = await _eventsRef.limit(1).get();
    if (snapshot.docs.isEmpty) return 'Event';
    final data = snapshot.docs.first.data() as Map<String, dynamic>;
    _memoryEventId = snapshot.docs.first.id;
    _memoryEventName = data['title'] as String? ?? 'Event';
    return _memoryEventName;
  }

  String _capitalizeStatus(String status) {
    if (status.isEmpty) return status;
    return status[0].toUpperCase() + status.substring(1).toLowerCase();
  }

  String _budgetNotificationMessage(BudgetItemModel item) {
    final statusLabel = _capitalizeStatus(item.status);
    if (item.subtitle.isNotEmpty) {
      return '${item.subtitle} • $statusLabel';
    }
    return '${item.category} • $statusLabel';
  }

  String _vendorNotificationMessage(VendorModel vendor) {
    final statusLabel = vendor.displayStatusLabel;
    return '${vendor.category} • $statusLabel';
  }

  Future<void> _upsertNotificationDoc(
    QuerySnapshot existing,
    Map<String, dynamic> payload,
  ) async {
    if (existing.docs.isEmpty) {
      await _notificationsRef.add({
        ...payload,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await existing.docs.first.reference.update(payload);
    }
  }

  Future<void> _syncGuestNotification(String guestId, GuestModel guest) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final eventName = await _getActiveEventName();
    final status = guest.status.toLowerCase();

    String type;
    if (status == 'declined') {
      type = 'rsvp_declined';
    } else if (status == 'accepted') {
      type = 'rsvp_accepted';
    } else {
      type = 'rsvp_pending';
    }

    final existing = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: guestId)
        .limit(1)
        .get();

    final payload = {
      'userId': userId,
      'type': type,
      'guestId': guestId,
      'guestName': guest.name,
      'eventName': eventName,
      'additionalGuests': guest.additionalGuests,
      'isDismissed': status == 'accepted',
      'isRead': status == 'accepted',
    };

    if (existing.docs.isEmpty) {
      if (status != 'accepted') {
        await _notificationsRef.add({
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } else {
      final existingDoc = existing.docs.first;
      final existingData = existingDoc.data() as Map<String, dynamic>;
      final alreadyDismissed = existingData['isDismissed'] == true;

      if (status == 'accepted') {
        await existingDoc.reference.update({
          ...payload,
          'isDismissed': true,
          'isRead': true,
        });
      } else if (!alreadyDismissed) {
        await existingDoc.reference.update(payload);
      }
    }
  }

  Future<void> _dismissGuestNotifications(String guestId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: guestId)
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({
        'type': 'rsvp_accepted',
        'isDismissed': true,
        'isRead': true,
      });
    }
  }

  Future<void> ensureNotificationRecordsExist() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final guestsSnapshot = await _guestsRef.get();
    for (final doc in guestsSnapshot.docs) {
      final guest = GuestModel.fromJson(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
      if (guest.status.toLowerCase() != 'pending') continue;

      final existing = await _notificationsRef
          .where('userId', isEqualTo: userId)
          .where('guestId', isEqualTo: doc.id)
          .limit(1)
          .get();

      if (existing.docs.isEmpty) {
        await _syncGuestNotification(doc.id, guest);
      }
    }

    await _syncBudgetNotifications();
    await _syncVenueNotifications();
    await _syncVendorNotifications();
  }

  bool _isVendorPending(VendorModel vendor) => vendor.isPending;

  Future<void> _syncVendorNotification(String vendorId, VendorModel vendor) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final eventName = await _getActiveEventName();
    final notifKey = 'vendor_$vendorId';
    final existing = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: notifKey)
        .limit(1)
        .get();

    if (!_isVendorPending(vendor)) {
      await _dismissVendorNotification(vendorId);
      return;
    }

    final payload = {
      'userId': userId,
      'type': 'vendor_pending',
      'guestId': notifKey,
      'relatedId': vendorId,
      'guestName': vendor.name,
      'title': vendor.name,
      'eventName': eventName ?? 'Event',
      'message': _vendorNotificationMessage(vendor),
      'vendorStatus': vendor.normalizedStatus,
      'amount': 0,
      'additionalGuests': 0,
      'isDismissed': false,
      'isRead': false,
    };

    await _upsertNotificationDoc(existing, payload);
  }

  Future<void> _dismissVendorNotification(String vendorId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: 'vendor_$vendorId')
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({
        'isDismissed': true,
        'isRead': true,
        'vendorStatus': 'confirmed',
      });
    }
  }

  Future<void> _syncVendorNotifications() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _vendorsRef.get();
    for (final doc in snapshot.docs) {
      final vendor = VendorModel.fromJson(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
      if (_isVendorPending(vendor)) {
        await _syncVendorNotification(doc.id, vendor);
      } else {
        await _dismissVendorNotification(doc.id);
      }
    }
  }

  Future<void> confirmVendor(String vendorId) async {
    await updateVendor(vendorId, {'status': 'confirmed'});
    await _dismissVendorNotification(vendorId);
  }

  Future<void> syncGuestNotificationsFromExistingGuests() async {
    await ensureNotificationRecordsExist();
  }

  Future<void> _syncBudgetItemNotification(
    String itemId,
    BudgetItemModel item,
  ) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final eventName = await _getActiveEventName();
    final existing = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: itemId)
        .limit(1)
        .get();

    final payload = {
      'userId': userId,
      'type': 'budget_pending',
      'guestId': itemId,
      'relatedId': itemId,
      'guestName': item.title,
      'title': item.title,
      'eventName': eventName ?? 'Event',
      'message': _budgetNotificationMessage(item),
      'subtitle': item.subtitle,
      'amount': item.amount,
      'additionalGuests': 0,
      'isDismissed': false,
      'isRead': false,
    };

    await _upsertNotificationDoc(existing, payload);
  }

  Future<void> _dismissBudgetNotification(String itemId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: itemId)
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({'isDismissed': true, 'isRead': true});
    }
  }

  Future<void> _syncBudgetNotifications() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final eventName = await _getActiveEventName();
    final eventSnapshot = await _eventsRef.limit(1).get();
    if (eventSnapshot.docs.isEmpty) return;

    final eventData = eventSnapshot.docs.first.data() as Map<String, dynamic>;
    final eventBudget = (eventData['budget'] ?? 0).toDouble();

    final budgetSnapshot = await _budgetItemsRef.get();
    double totalSpent = 0;
    for (final doc in budgetSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final item = BudgetItemModel.fromJson(data, doc.id);
      if (item.isPaid) {
        totalSpent += item.amount;
      }
      final status = item.status.toLowerCase();
      if (status == 'unpaid' || status == 'pending') {
        await _syncBudgetItemNotification(doc.id, item);
      } else if (status == 'paid') {
        await _dismissBudgetNotification(doc.id);
      }
    }

    const exceededId = 'budget_exceeded';
    final exceededExisting = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: exceededId)
        .limit(1)
        .get();

    if (totalSpent > eventBudget) {
      final payload = {
        'userId': userId,
        'type': 'budget_exceeded',
        'guestId': exceededId,
        'relatedId': exceededId,
        'guestName': 'Budget Limit Exceeded',
        'title': 'Budget Limit Exceeded',
        'eventName': eventName ?? 'Event',
        'message':
            'Spent \$${totalSpent.toStringAsFixed(0)} of \$${eventBudget.toStringAsFixed(0)}',
        'amount': totalSpent - eventBudget,
        'additionalGuests': 0,
        'isDismissed': false,
        'isRead': false,
      };

      if (exceededExisting.docs.isEmpty) {
        await _notificationsRef.add({
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        final existingData =
            exceededExisting.docs.first.data() as Map<String, dynamic>;
        final wasDismissed = existingData['isDismissed'] == true;
        if (!wasDismissed) {
          await exceededExisting.docs.first.reference.update(payload);
        }
      }
    } else if (exceededExisting.docs.isNotEmpty) {
      await exceededExisting.docs.first.reference.update({
        'isDismissed': true,
        'isRead': true,
      });
    }
  }

  Future<void> markNotificationRead(String id) async {
    await _notificationsRef.doc(id).update({'isRead': true});
  }

  Future<void> markAllNotificationsRead() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .get();

    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['isRead'] != true) {
        batch.update(doc.reference, {'isRead': true});
      }
    }
    await batch.commit();
  }

  Future<void> dismissNotification(String id) async {
    await _notificationsRef.doc(id).update({
      'isDismissed': true,
      'isRead': true,
    });
  }

  Future<void> clearAllRsvpNotifications() async {
    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .get();

    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final type = data['type']?.toString() ?? '';
      if (type.startsWith('rsvp_')) {
        batch.update(doc.reference, {'isDismissed': true, 'isRead': true});
      }
    }
    await batch.commit();
  }

  Future<void> acceptGuestRsvp(String guestId, String notificationId) async {
    final batch = _db.batch();
    batch.update(_guestsRef.doc(guestId), {'status': 'accepted'});

    if (notificationId.isNotEmpty) {
      batch.update(_notificationsRef.doc(notificationId), {
        'type': 'rsvp_accepted',
        'isDismissed': true,
        'isRead': true,
      });
      await batch.commit();
      return;
    }

    await batch.commit();
    await _dismissGuestNotifications(guestId);
  }

  Future<void> declineGuestRsvp(String guestId, String notificationId) async {
    final batch = _db.batch();
    batch.update(_guestsRef.doc(guestId), {'status': 'declined'});

    if (notificationId.isNotEmpty) {
      batch.update(_notificationsRef.doc(notificationId), {
        'type': 'rsvp_declined',
        'isRead': false,
        'isDismissed': false,
      });
      await batch.commit();
      return;
    }

    await batch.commit();

    final userId = _currentUserId;
    if (userId == null) return;

    final snapshot = await _notificationsRef
        .where('userId', isEqualTo: userId)
        .where('guestId', isEqualTo: guestId)
        .get();

    for (final doc in snapshot.docs) {
      await doc.reference.update({
        'type': 'rsvp_declined',
        'isRead': false,
        'isDismissed': false,
      });
    }
  }

  Future<void> acceptGuestById(String guestId) async {
    await acceptGuestRsvp(guestId, '');
  }

  Future<void> declineGuestById(String guestId) async {
    await declineGuestRsvp(guestId, '');
  }

  Future<void> updateGuestStatus(String guestId, String status) async {
    await updateGuest(guestId, {'status': status});
    if (status.toLowerCase() == 'accepted') {
      await _dismissGuestNotifications(guestId);
    }
  }

  Future<void> markBudgetItemPaid(String itemId) async {
    await updateBudgetItem(itemId, {'status': 'Paid'});
    await _dismissBudgetNotification(itemId);
  }
}


