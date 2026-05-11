import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:equatable/equatable.dart';

/// Status of a queued operation.
enum QueuedOperationStatus {
  pending,
  failed,
}

/// A single operation waiting to be synced to the server.
class QueuedOperation extends Equatable {
  final String id;
  final String moduleId;
  final String operationType;
  final String table;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final QueuedOperationStatus status;

  const QueuedOperation({
    required this.id,
    required this.moduleId,
    required this.operationType,
    required this.table,
    required this.data,
    required this.createdAt,
    required this.status,
  });

  QueuedOperation copyWith({QueuedOperationStatus? status}) {
    return QueuedOperation(
      id: id,
      moduleId: moduleId,
      operationType: operationType,
      table: table,
      data: data,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [
        id,
        moduleId,
        operationType,
        table,
        data,
        createdAt,
        status,
      ];
}

/// Result of processing a queued operation.
sealed class QueueResult {
  const QueueResult();
}

/// Operation was processed successfully.
class QueueSuccess extends QueueResult {
  final String operationId;
  const QueueSuccess(this.operationId);
}

/// Operation failed to process.
class QueueFailure extends QueueResult {
  final String operationId;
  final String message;
  final bool isRetryable;

  const QueueFailure({
    required this.operationId,
    required this.message,
    required this.isRetryable,
  });
}

/// Callback type for processing a queued operation.
typedef OperationProcessor = Future<QueueResult> Function(QueuedOperation op);

/// Abstract interface for the offline operation queue.
///
/// Queues operations when the device is offline and processes
/// them in FIFO order when connectivity is restored.
abstract class OfflineQueue {
  /// Add an operation to the queue.
  void enqueue(QueuedOperation operation);

  /// Get all pending operations in FIFO order.
  List<QueuedOperation> getPending();

  /// Process all pending operations using the provided [processor].
  ///
  /// Operations are processed in FIFO order (by createdAt).
  /// Failed operations are retried up to 3 times with exponential backoff.
  Future<List<QueueResult>> flush(OperationProcessor processor);

  /// Remove a specific operation from the queue.
  void remove(String operationId);
}

/// In-memory implementation of [OfflineQueue].
///
/// Uses a simple List for storage. Operations are sorted by createdAt
/// for FIFO processing. Retry logic uses exponential backoff.
class InMemoryOfflineQueue implements OfflineQueue {
  final List<QueuedOperation> _queue = [];

  /// Maximum number of retry attempts per operation.
  static const int maxRetries = 3;

  @override
  void enqueue(QueuedOperation operation) {
    _queue.add(operation);
  }

  @override
  List<QueuedOperation> getPending() {
    final pending = _queue
        .where((op) => op.status == QueuedOperationStatus.pending)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(pending);
  }

  @override
  Future<List<QueueResult>> flush(OperationProcessor processor) async {
    final pending = getPending();
    final results = <QueueResult>[];

    for (final operation in pending) {
      final result = await _processWithRetry(operation, processor);
      results.add(result);

      if (result is QueueSuccess) {
        _queue.removeWhere((op) => op.id == operation.id);
      } else if (result is QueueFailure && !result.isRetryable) {
        // Mark as failed for non-retryable errors
        final index = _queue.indexWhere((op) => op.id == operation.id);
        if (index != -1) {
          _queue[index] =
              operation.copyWith(status: QueuedOperationStatus.failed);
        }
      }
    }

    return results;
  }

  @override
  void remove(String operationId) {
    _queue.removeWhere((op) => op.id == operationId);
  }

  /// Process an operation with retry logic.
  ///
  /// Retries up to [maxRetries] times with exponential backoff
  /// for retryable failures.
  Future<QueueResult> _processWithRetry(
    QueuedOperation operation,
    OperationProcessor processor,
  ) async {
    QueueResult lastResult = QueueFailure(
      operationId: operation.id,
      message: 'Not processed',
      isRetryable: false,
    );

    for (int attempt = 0; attempt < maxRetries; attempt++) {
      lastResult = await processor(operation);

      if (lastResult is QueueSuccess) {
        return lastResult;
      }

      final failure = lastResult as QueueFailure;
      if (!failure.isRetryable) {
        return failure;
      }

      // Exponential backoff: 1s, 2s, 4s
      if (attempt < maxRetries - 1) {
        final delay = Duration(milliseconds: pow(2, attempt).toInt() * 1000);
        developer.log(
          'Retrying operation ${operation.id} in ${delay.inMilliseconds}ms '
          '(attempt ${attempt + 1}/$maxRetries)',
          name: 'OfflineQueue',
        );
        await Future<void>.delayed(delay);
      }
    }

    return lastResult;
  }
}
