import 'package:equatable/equatable.dart';

/// Result of the check-phone Edge Function call.
///
/// Determines the login flow for a given phone number within a tenant:
/// - "unclaimed": phone exists in pre_registered_residents, show Set Password screen
/// - "needs_reset": phone exists in profiles with has_claimed=false, show Set Password screen
/// - "active": phone exists in profiles with has_claimed=true, show normal login
/// - "not_found": phone not registered, show contact admin message
class CheckPhoneResult extends Equatable {
  /// Status of the phone number lookup.
  ///
  /// One of: "unclaimed", "needs_reset", "active", "not_found".
  final String status;

  /// The tenant ID where this phone was found.
  /// Null only when status is "not_found".
  final String? tenantId;

  /// Display name of the resident (available for unclaimed, needs_reset, active).
  final String? displayName;

  /// Unit label of the resident (available for unclaimed, needs_reset, active).
  final String? unitLabel;

  /// The actual auth email for the user (available for active, needs_reset).
  /// Use this email to call signInWithPassword instead of phone-to-email mapping.
  final String? email;

  const CheckPhoneResult({
    required this.status,
    this.tenantId,
    this.displayName,
    this.unitLabel,
    this.email,
  });

  /// Creates a [CheckPhoneResult] from the check-phone Edge Function JSON response.
  ///
  /// Expected JSON format:
  /// ```json
  /// { "status": "unclaimed", "tenant_id": "uuid", "display_name": "Budi", "unit_label": "A-01", "email": "08xx@tetangga.app" }
  /// ```
  factory CheckPhoneResult.fromJson(Map<String, dynamic> json) {
    return CheckPhoneResult(
      status: json['status'] as String,
      tenantId: json['tenant_id'] as String?,
      displayName: json['display_name'] as String?,
      unitLabel: json['unit_label'] as String?,
      email: json['email'] as String?,
    );
  }

  /// Whether this result indicates the resident needs to set a password.
  bool get needsSetPassword =>
      status == 'unclaimed' || status == 'needs_reset';

  /// Whether this result indicates the phone is unclaimed (pre-registered but not yet activated).
  bool get isUnclaimed => status == 'unclaimed';

  /// Whether this result indicates the admin has reset the resident's password.
  bool get isNeedsReset => status == 'needs_reset';

  /// Whether this result indicates the resident can log in normally.
  bool get isActive => status == 'active';

  /// Whether this result indicates the phone is not registered.
  bool get isNotFound => status == 'not_found';

  @override
  List<Object?> get props => [status, tenantId, displayName, unitLabel, email];
}
