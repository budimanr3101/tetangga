import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/pengumuman/data/read_receipt_repository.dart';

// --- Events ---

abstract class ReadTrackingEvent extends Equatable {
  const ReadTrackingEvent();

  @override
  List<Object?> get props => [];
}

class LoadReadTrackingEvent extends ReadTrackingEvent {
  final String announcementId;
  final int totalRecipients;

  const LoadReadTrackingEvent({
    required this.announcementId,
    required this.totalRecipients,
  });

  @override
  List<Object?> get props => [announcementId, totalRecipients];
}

class MarkAsReadEvent extends ReadTrackingEvent {
  final String announcementId;

  const MarkAsReadEvent(this.announcementId);

  @override
  List<Object?> get props => [announcementId];
}

// --- States ---

abstract class ReadTrackingState extends Equatable {
  const ReadTrackingState();

  @override
  List<Object?> get props => [];
}

class ReadTrackingInitial extends ReadTrackingState {
  const ReadTrackingInitial();
}

class ReadTrackingLoaded extends ReadTrackingState {
  final int readCount;
  final int totalRecipients;
  final double percentage;
  final List<Map<String, dynamic>> unreadResidents;

  const ReadTrackingLoaded({
    required this.readCount,
    required this.totalRecipients,
    required this.percentage,
    required this.unreadResidents,
  });

  @override
  List<Object?> get props => [
        readCount,
        totalRecipients,
        percentage,
        unreadResidents,
      ];
}

// --- BLoC ---

class ReadTrackingBloc extends Bloc<ReadTrackingEvent, ReadTrackingState> {
  final ReadReceiptRepository _repository;

  ReadTrackingBloc({required ReadReceiptRepository repository})
      : _repository = repository,
        super(const ReadTrackingInitial()) {
    on<LoadReadTrackingEvent>(_onLoad);
    on<MarkAsReadEvent>(_onMarkAsRead);
  }

  Future<void> _onLoad(
    LoadReadTrackingEvent event,
    Emitter<ReadTrackingState> emit,
  ) async {
    try {
      final readCount = await _repository.getReadCount(event.announcementId);
      final unreadResidents =
          await _repository.getUnreadResidents(event.announcementId);
      // Calculate total from actual data (readCount + unread count)
      final total = readCount + unreadResidents.length;
      final percentage = total > 0 ? (readCount / total) * 100 : 0.0;

      emit(ReadTrackingLoaded(
        readCount: readCount,
        totalRecipients: total,
        percentage: percentage,
        unreadResidents: unreadResidents,
      ));
    } catch (e) {
      // Silently fail — tracking is non-critical
      emit(const ReadTrackingLoaded(
        readCount: 0,
        totalRecipients: 0,
        percentage: 0,
        unreadResidents: [],
      ));
    }
  }

  Future<void> _onMarkAsRead(
    MarkAsReadEvent event,
    Emitter<ReadTrackingState> emit,
  ) async {
    try {
      await _repository.markAsRead(event.announcementId);
    } catch (_) {
      // Silently fail — read tracking is non-critical
    }
  }
}
