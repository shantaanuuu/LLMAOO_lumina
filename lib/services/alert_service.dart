import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/alert_model.dart';

class AlertService {
  static final _collection =
      FirebaseFirestore.instance.collection('alerts');

  static Future<void> addAlert(AlertModel alert) async {
    await _collection.add(alert.toMap());
  }

  static Stream<List<AlertModel>> getAlerts() {
    return _collection
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AlertModel.fromMap(doc.data()))
            .toList());
  }
}