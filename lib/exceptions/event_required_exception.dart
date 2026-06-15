/// Thrown when an operation requires an active event but none exists.
class EventRequiredException implements Exception {
  final String message;

  const EventRequiredException([
    this.message = 'Please create an event first.',
  ]);

  @override
  String toString() => message;
}
