import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/pengumuman/data/announcement_repository.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';

// --- Events ---

abstract class AnnouncementListEvent extends Equatable {
  const AnnouncementListEvent();

  @override
  List<Object?> get props => [];
}

class LoadAnnouncementsEvent extends AnnouncementListEvent {
  const LoadAnnouncementsEvent();
}

class RefreshAnnouncementsEvent extends AnnouncementListEvent {
  const RefreshAnnouncementsEvent();
}

class PinAnnouncementEvent extends AnnouncementListEvent {
  final String id;

  const PinAnnouncementEvent(this.id);

  @override
  List<Object?> get props => [id];
}

class UnpinAnnouncementEvent extends AnnouncementListEvent {
  final String id;

  const UnpinAnnouncementEvent(this.id);

  @override
  List<Object?> get props => [id];
}

// --- States ---

abstract class AnnouncementListState extends Equatable {
  const AnnouncementListState();

  @override
  List<Object?> get props => [];
}

class AnnouncementsInitial extends AnnouncementListState {
  const AnnouncementsInitial();
}

class AnnouncementsLoading extends AnnouncementListState {
  const AnnouncementsLoading();
}

class AnnouncementsLoaded extends AnnouncementListState {
  final List<AnnouncementModel> announcements;
  final List<String> unreadIds;

  const AnnouncementsLoaded({
    required this.announcements,
    required this.unreadIds,
  });

  @override
  List<Object?> get props => [announcements, unreadIds];
}

class AnnouncementsError extends AnnouncementListState {
  final String message;

  const AnnouncementsError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class AnnouncementListBloc
    extends Bloc<AnnouncementListEvent, AnnouncementListState> {
  final AnnouncementRepository _repository;

  AnnouncementListBloc({required AnnouncementRepository repository})
      : _repository = repository,
        super(const AnnouncementsInitial()) {
    on<LoadAnnouncementsEvent>(_onLoad);
    on<RefreshAnnouncementsEvent>(_onRefresh);
    on<PinAnnouncementEvent>(_onPin);
    on<UnpinAnnouncementEvent>(_onUnpin);
  }

  Future<void> _onLoad(
    LoadAnnouncementsEvent event,
    Emitter<AnnouncementListState> emit,
  ) async {
    emit(const AnnouncementsLoading());
    await _fetchAnnouncements(emit);
  }

  Future<void> _onRefresh(
    RefreshAnnouncementsEvent event,
    Emitter<AnnouncementListState> emit,
  ) async {
    await _fetchAnnouncements(emit);
  }

  Future<void> _onPin(
    PinAnnouncementEvent event,
    Emitter<AnnouncementListState> emit,
  ) async {
    try {
      await _repository.pinAnnouncement(event.id);
      await _fetchAnnouncements(emit);
    } catch (e) {
      emit(AnnouncementsError('Gagal menyematkan pengumuman: ${e.toString()}'));
    }
  }

  Future<void> _onUnpin(
    UnpinAnnouncementEvent event,
    Emitter<AnnouncementListState> emit,
  ) async {
    try {
      await _repository.unpinAnnouncement(event.id);
      await _fetchAnnouncements(emit);
    } catch (e) {
      emit(AnnouncementsError(
        'Gagal melepas sematan pengumuman: ${e.toString()}',
      ));
    }
  }

  Future<void> _fetchAnnouncements(
    Emitter<AnnouncementListState> emit,
  ) async {
    try {
      final announcements = await _repository.getAnnouncements();
      final allIds = announcements.map((a) => a.id).toList();
      final unreadIds = await _repository.getUnreadIds(allIds);

      emit(AnnouncementsLoaded(
        announcements: announcements,
        unreadIds: unreadIds,
      ));
    } catch (e) {
      emit(AnnouncementsError('Gagal memuat pengumuman: ${e.toString()}'));
    }
  }
}
