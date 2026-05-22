import 'package:equatable/equatable.dart';

/// Result of the claim-account Edge Function call.
///
/// Returned when a pre-registered resident successfully sets their password
/// and their auth user + profile are created. The Mobile_App uses the [email]
/// field to perform auto sign-in with Supabase Auth.
class ClaimAccountResult extends Equatable {
  /// The newly created auth user ID.
  final String userId;

  /// The email used for Supabase Auth (format: "{phone}@tetangga.app").
  final String email;

  /// The resident's display name from the pre-registration record.
  final String displayName;

  /// The resident's unit label from the pre-registration record.
  final String unitLabel;

  const ClaimAccountResult({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.unitLabel,
  });

  /// Creates a [ClaimAccountResult] from the claim-account Edge Function JSON response.
  ///
  /// Expected JSON format:
  /// ```json
  /// {
  ///   "user_id": "uuid-here",
  ///   "email": "08123456789@tetangga.app",
  ///   "display_name": "Budi",
  ///   "unit_label": "A-01"
  /// }
  /// ```
  factory ClaimAccountResult.fromJson(Map<String, dynamic> json) {
    return ClaimAccountResult(
      userId: json['user_id'] as String,
      email: json['email'] as String,
      displayName: json['display_name'] as String,
      unitLabel: json['unit_label'] as String,
    );
  }

  @override
  List<Object?> get props => [userId, email, displayName, unitLabel];
}
