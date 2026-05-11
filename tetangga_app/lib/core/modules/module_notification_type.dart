import 'package:equatable/equatable.dart';

/// A notification type that a feature module declares.
///
/// Modules register their notification types so the platform can
/// manage user preferences and emergency overrides.
class ModuleNotificationType extends Equatable {
  final String typeId;
  final String displayName;
  final bool isEmergency;

  const ModuleNotificationType({
    required this.typeId,
    required this.displayName,
    this.isEmergency = false,
  });

  @override
  List<Object?> get props => [typeId, displayName, isEmergency];
}
