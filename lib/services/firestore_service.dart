import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

class FirestoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Save a single chat message for a persona under the current user.
  /// Returns true on success, false on failure.
  static Future<bool> savePersonaMessage({
    required String personaId,
    required String personaName,
    required Map<String, dynamic> messageData,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final uid = user?.uid ?? 'anonymous';

      final messagesRef = _db
          .collection('users')
          .doc(uid)
          .collection('personas')
          .doc(personaId)
          .collection('messages');

      final id = const Uuid().v4();
      await messagesRef.doc(id).set({
        'id': id,
        'personaId': personaId,
        'personaName': personaName,
        ...messageData,
      });

      // update persona metadata (lastMessage, updatedAt)
      final personaDoc = _db.collection('users').doc(uid).collection('personas').doc(personaId);
      await personaDoc.set({
        'personaId': personaId,
        'personaName': personaName,
        'lastMessage': messageData['text'] ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e, st) {
      // Surface errors to logs so they can be diagnosed
      // ignore: avoid_print
      print('FirestoreService.savePersonaMessage error: $e');
      // ignore: avoid_print
      print(st);
      return false;
    }
  }
}
