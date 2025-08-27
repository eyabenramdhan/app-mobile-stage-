class Study {
  String id;
  String childId;
  String name;
  double priceFor4;
  List<DateTime> sessions;
  int lastPaidSessionIndex;

  Study({
    required this.id,
    required this.childId,
    required this.name,
    required this.priceFor4,
    List<DateTime>? sessions,
    this.lastPaidSessionIndex = 0,
  }) : sessions = sessions ?? [];

  int get sessionCount => sessions.length;

  bool get shouldShowPayButton => (sessionCount - lastPaidSessionIndex) >= 4;

  void addSession(DateTime sessionDate) {
    sessions.add(sessionDate);
  }

  void markAsPaid() {
    lastPaidSessionIndex += 4;
  }

  List<DateTime> get paidSessions =>
      sessions.take(lastPaidSessionIndex).toList();

  List<DateTime> get unpaidSessions =>
      sessions.skip(lastPaidSessionIndex).toList();

  factory Study.fromJson(Map<String, dynamic> json) {
    return Study(
      id: json['_id'],
      childId: json['childId'],
      name: json['name'],
      priceFor4: (json['priceFor4'] as num).toDouble(),
      sessions:
          (json['sessions'] as List<dynamic>)
              .map((e) => DateTime.parse(e))
              .toList(),
      lastPaidSessionIndex: json['lastPaidSessionIndex'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'childId': childId,
      'name': name,
      'priceFor4': priceFor4,
      'sessions': sessions.map((e) => e.toIso8601String()).toList(),
      'lastPaidSessionIndex': lastPaidSessionIndex,
    };
  }
}
