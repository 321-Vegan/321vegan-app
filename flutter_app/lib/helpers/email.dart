/// Loose email check before sending: one @, no spaces, a dot in the
/// domain. The API checks the address for real; this lets through every
/// address it accepts, "+" aliases and long extensions (.travel) included.
final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Whether [value], trimmed as it's sent, looks like an email.
bool isValidEmail(String value) => _emailPattern.hasMatch(value.trim());
