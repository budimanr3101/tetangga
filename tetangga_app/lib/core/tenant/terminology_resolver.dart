/// Resolves generic terms to tenant-specific terminology.
///
/// Each tenant can customize labels (e.g., "unit" → "kavling",
/// "block" → "blok"). If no mapping exists, the generic term
/// is returned unchanged.
class TerminologyResolver {
  final Map<String, String> _mappings;

  /// Creates a resolver with the given term mappings.
  ///
  /// Keys are generic terms, values are tenant-specific replacements.
  const TerminologyResolver(this._mappings);

  /// Creates an empty resolver that always returns the generic term.
  const TerminologyResolver.empty() : _mappings = const {};

  /// Resolve a single generic term to its tenant-specific value.
  ///
  /// Returns [genericTerm] unchanged if no mapping exists.
  String resolve(String genericTerm) {
    return _mappings[genericTerm] ?? genericTerm;
  }

  /// Resolve multiple terms at once.
  ///
  /// Returns a map with the same keys, but values replaced by
  /// their tenant-specific equivalents where mappings exist.
  Map<String, String> resolveAll(Map<String, String> terms) {
    return terms.map(
      (key, value) => MapEntry(key, _mappings[value] ?? value),
    );
  }
}
