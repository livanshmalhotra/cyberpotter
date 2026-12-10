enum RequestStatus {
  received('Received'),
  inReview('In review'),
  replied('Replied'),
  closed('Closed');

  const RequestStatus(this.label);
  final String label;
}

enum ContactMethod {
  inApp('Reply in the app'),
  callback('Call me back on my registered number');

  const ContactMethod(this.label);
  final String label;
}

class ExpertRequest {
  const ExpertRequest({
    required this.ref,
    this.name,
    required this.issueType,
    required this.description,
    required this.contact,
    required this.createdAt,
    this.status = RequestStatus.received,
  });

  final String ref;

  /// Who asked, so the expert knows who they're helping.
  final String? name;
  final String issueType;
  final String description;
  final ContactMethod contact;
  final DateTime createdAt;
  final RequestStatus status;

  Map<String, Object> toJson() => {
        'ref': ref,
        if (name != null) 'name': name!,
        'issueType': issueType,
        'description': description,
        'contact': contact.name,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
      };

  static ExpertRequest? fromJson(Map<String, dynamic> json) {
    try {
      return ExpertRequest(
        ref: json['ref'] as String,
        name: json['name'] as String?,
        issueType: json['issueType'] as String,
        description: json['description'] as String,
        contact: ContactMethod.values.asNameMap()[json['contact']] ?? ContactMethod.inApp,
        createdAt: DateTime.parse(json['createdAt'] as String),
        status: RequestStatus.values.asNameMap()[json['status']] ?? RequestStatus.received,
      );
    } catch (_) {
      return null;
    }
  }
}
