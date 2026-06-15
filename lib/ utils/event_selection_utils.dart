import '../models/event_model.dart';
import '../services/firestore_service.dart';
import '../services/preferences_service.dart';

EventModel _applyMemoryCache(EventModel event) {
  if (event.id != FirestoreService.cachedActiveEventId) return event;

  final cachedLocation = FirestoreService.cachedActiveEventLocation;
  if (cachedLocation == null || cachedLocation.isEmpty) return event;
  if (event.location == cachedLocation) return event;

  return EventModel(
    id: event.id,
    title: event.title,
    date: event.date,
    location: cachedLocation,
    totalGuests: event.totalGuests,
    budget: event.budget,
    invitationMessage: event.invitationMessage,
    venueId: event.venueId,
    venueName: event.venueName,
  );
}

/// Resolves which event should be treated as active using local cache + list.
EventModel? resolveActiveEvent(
  List<EventModel> events,
  PreferencesService preferences,
) {
  if (events.isEmpty) return null;

  final savedId = preferences.getSelectedEventId();
  EventModel? active;
  if (savedId != null && savedId.isNotEmpty) {
    for (final event in events) {
      if (event.id == savedId) {
        active = event;
        break;
      }
    }
  }
  active ??= events.first;
  return _applyMemoryCache(active);
}

/// Returns true when at least one event can be used as active.
bool hasActiveEvent(
  List<EventModel> events,
  PreferencesService preferences,
) =>
    resolveActiveEvent(events, preferences) != null;

/// Persists the active event id when it changes (no-op if unchanged).
Future<void> syncSelectedEventId(
  EventModel? event,
  PreferencesService preferences,
) async {
  if (event != null && event.id.isNotEmpty) {
    FirestoreService.rememberActiveEvent(
      event.id,
      title: event.title,
      location: event.location,
    );
  }
  await preferences.saveSelectedEventId(event?.id);
}
