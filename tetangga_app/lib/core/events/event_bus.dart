import 'dart:async';
import 'dart:developer' as developer;

import 'app_event.dart';

/// Abstract interface for the application event bus.
///
/// Enables publish/subscribe communication between feature modules
/// without direct dependencies.
abstract class EventBus {
  /// Publish an event to all subscribers.
  void publish(AppEvent event);

  /// Subscribe to events of a specific type.
  ///
  /// Returns a [StreamSubscription] that can be cancelled.
  StreamSubscription<T> on<T extends AppEvent>(void Function(T event) handler);

  /// Stream of all events regardless of type.
  Stream<AppEvent> get allEvents;

  /// Dispose the event bus and close all streams.
  void dispose();
}

/// Stream-based implementation of [EventBus].
///
/// Uses a broadcast [StreamController] to deliver events to
/// multiple subscribers. Subscriber exceptions are caught and
/// logged to prevent one failing subscriber from blocking others.
class StreamEventBus implements EventBus {
  final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast();

  @override
  void publish(AppEvent event) {
    if (_controller.isClosed) return;
    _controller.add(event);
  }

  @override
  StreamSubscription<T> on<T extends AppEvent>(
    void Function(T event) handler,
  ) {
    return _controller.stream
        .where((event) => event is T)
        .cast<T>()
        .listen((event) {
      try {
        handler(event);
      } catch (e, stackTrace) {
        developer.log(
          'EventBus subscriber error for ${event.eventType}',
          error: e,
          stackTrace: stackTrace,
          name: 'EventBus',
        );
      }
    });
  }

  @override
  Stream<AppEvent> get allEvents => _controller.stream;

  @override
  void dispose() {
    _controller.close();
  }
}
