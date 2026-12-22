class IncidenceData {
  final int id;
  final String title;
  final String description;
  final String email;
  final String phone;
  final String reply;
  final String fileUrl;
  final String createdAt;

  /// 1 = open, 2 = closed, 3 = rejected
  final int incidentType;

  const IncidenceData({
    required this.id,
    required this.title,
    required this.description,
    required this.email,
    required this.phone,
    required this.reply,
    required this.fileUrl,
    required this.createdAt,
    required this.incidentType,
  });

  factory IncidenceData.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : (v is String ? v : v.toString());
    int i(dynamic v) => v is int ? v : (int.tryParse(v?.toString() ?? '') ?? 0);
    final type = i(json['incident_type']);
    return IncidenceData(
      id: i(json['id']),
      title: s(json['title']),
      description: s(json['description']),
      email: s(json['email']),
      phone: s(json['phone']),
      reply: s(json['reply']),
      fileUrl: s(json['file_url']),
      createdAt: s(json['created_at']),
      incidentType: type == 0 ? 1 : type,
    );
  }
}

class IncidencePage {
  final List<IncidenceData> items;
  final bool hasMore;

  const IncidencePage({required this.items, required this.hasMore});
}