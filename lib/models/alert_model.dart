class AlertModel {
  final String message;
  final String type; // critical / warning / safe
  final DateTime timestamp;

  AlertModel({
    required this.message,
    required this.type,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'message': message,
      'type': type,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory AlertModel.fromMap(Map<String, dynamic> map) {
    return AlertModel(
      message: map['message'],
      type: map['type'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}