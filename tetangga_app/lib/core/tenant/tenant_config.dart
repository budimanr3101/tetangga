import 'package:equatable/equatable.dart';

/// The type of community a tenant represents.
enum CommunityType {
  cluster,
  apartment,
  kampung;

  /// Parse from a JSON string value.
  static CommunityType fromString(String value) {
    return CommunityType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => CommunityType.cluster,
    );
  }
}

/// Branding configuration for a tenant.
class TenantBranding extends Equatable {
  final String primaryColor;
  final String secondaryColor;
  final String? logoUrl;

  const TenantBranding({
    required this.primaryColor,
    required this.secondaryColor,
    this.logoUrl,
  });

  factory TenantBranding.fromJson(Map<String, dynamic> json) {
    return TenantBranding(
      primaryColor: json['primary_color'] as String? ?? '#0D9488',
      secondaryColor: json['secondary_color'] as String? ?? '#F59E0B',
      logoUrl: json['logo_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'primary_color': primaryColor,
      'secondary_color': secondaryColor,
      'logo_url': logoUrl,
    };
  }

  @override
  List<Object?> get props => [primaryColor, secondaryColor, logoUrl];
}

/// Configuration for a tenant including branding, terminology, and modules.
///
/// Loaded at login and cached in memory. Drives UI customization,
/// module activation, and terminology resolution.
class TenantConfig extends Equatable {
  final String id;
  final String name;
  final CommunityType communityType;
  final TenantBranding branding;
  final Map<String, String> terminology;
  final List<String> activeModuleIds;
  final List<String> structuralHierarchy;
  final Map<String, dynamic> settings;
  final String inviteCode;

  const TenantConfig({
    required this.id,
    required this.name,
    required this.communityType,
    required this.branding,
    required this.terminology,
    required this.activeModuleIds,
    required this.structuralHierarchy,
    required this.settings,
    required this.inviteCode,
  });

  factory TenantConfig.fromJson(Map<String, dynamic> json) {
    return TenantConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      communityType: CommunityType.fromString(
        json['community_type'] as String? ?? 'cluster',
      ),
      branding: TenantBranding.fromJson(
        json['branding'] as Map<String, dynamic>? ?? {},
      ),
      terminology: Map<String, String>.from(
        json['terminology'] as Map<String, dynamic>? ?? {},
      ),
      activeModuleIds: List<String>.from(
        json['active_module_ids'] as List<dynamic>? ?? [],
      ),
      structuralHierarchy: List<String>.from(
        json['structural_hierarchy'] as List<dynamic>? ?? [],
      ),
      settings: Map<String, dynamic>.from(
        json['settings'] as Map<String, dynamic>? ?? {},
      ),
      inviteCode: json['invite_code'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'community_type': communityType.name,
      'branding': branding.toJson(),
      'terminology': terminology,
      'active_module_ids': activeModuleIds,
      'structural_hierarchy': structuralHierarchy,
      'settings': settings,
      'invite_code': inviteCode,
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        communityType,
        branding,
        terminology,
        activeModuleIds,
        structuralHierarchy,
        settings,
        inviteCode,
      ];
}
