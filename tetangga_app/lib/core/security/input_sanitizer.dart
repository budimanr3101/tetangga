/// Sanitizes user-generated content to prevent XSS and injection attacks.
///
/// Strips dangerous HTML tags and event handlers while preserving
/// markdown formatting (users may use basic formatting like **bold**).
class InputSanitizer {
  const InputSanitizer._();

  /// Dangerous HTML tags that are always stripped.
  static final RegExp _dangerousTags = RegExp(
    r'<\s*/?\s*(script|iframe|object|embed|link|style)[^>]*>',
    caseSensitive: false,
  );

  /// Event handler attributes (onclick, onerror, onload, etc.).
  static final RegExp _eventHandlers = RegExp(
    r"""\s*on\w+\s*=\s*["'][^"']*["']""",
    caseSensitive: false,
  );

  /// Remaining HTML tags (after dangerous ones are stripped).
  static final RegExp _htmlTags = RegExp(r'<[^>]+>');

  /// Sanitize a single input string.
  ///
  /// 1. Strips dangerous tags: `<script>`, `<iframe>`, `<object>`,
  ///    `<embed>`, `<link>`, `<style>`
  /// 2. Strips event handlers: `onclick=`, `onerror=`, etc.
  /// 3. Escapes remaining `<` and `>` to HTML entities
  ///
  /// Markdown is preserved since it doesn't use `<` / `>` for formatting.
  static String sanitize(String input) {
    if (input.isEmpty) return input;

    var result = input;

    // Step 1: Remove dangerous tags and their content for script/style
    result = result.replaceAll(
      RegExp(
        r'<\s*script[^>]*>[\s\S]*?<\s*/\s*script\s*>',
        caseSensitive: false,
      ),
      '',
    );
    result = result.replaceAll(
      RegExp(
        r'<\s*style[^>]*>[\s\S]*?<\s*/\s*style\s*>',
        caseSensitive: false,
      ),
      '',
    );

    // Step 2: Remove remaining dangerous tags (self-closing or opening)
    result = result.replaceAll(_dangerousTags, '');

    // Step 3: Remove event handlers
    result = result.replaceAll(_eventHandlers, '');

    // Step 4: Escape remaining HTML angle brackets
    result = result.replaceAll(_htmlTags, '');
    result = result.replaceAll('<', '&lt;');
    result = result.replaceAll('>', '&gt;');

    return result;
  }

  /// Sanitize specific fields in a map.
  ///
  /// Only fields listed in [fieldsToSanitize] are processed.
  /// Other fields are returned unchanged.
  static Map<String, dynamic> sanitizeMap(
    Map<String, dynamic> data,
    List<String> fieldsToSanitize,
  ) {
    final result = Map<String, dynamic>.from(data);

    for (final field in fieldsToSanitize) {
      final value = result[field];
      if (value is String) {
        result[field] = sanitize(value);
      }
    }

    return result;
  }
}
