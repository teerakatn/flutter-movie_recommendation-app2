import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Lightweight local favorites persistence using SharedPreferences
class FavoritesService {
  static final FavoritesService I = FavoritesService._();
  FavoritesService._() {
    // Sync when auth state changes (KISS: reload and point to correct doc)
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      final newUid = user?.uid;
      if (newUid != _lastUid) {
        _loaded = false;
        _lastUid = newUid;
        _doc = newUid == null
            ? null
            : FirebaseFirestore.instance.collection('users').doc(newUid);
        await load();
      }
    });
  }

  static const _key = 'favorites_movie_ids_v1';
  final Set<int> _ids = <int>{};
  bool _loaded = false;
  String? _lastUid;
  DocumentReference<Map<String, dynamic>>? _doc;

  Future<void> load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    // Avoid unnecessary reload for same user session
    if (_loaded && uid == _lastUid) return;
    _lastUid = uid;

    if (uid == null) {
      // Local mode (not logged in): SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_key);
      _ids.clear();
      if (jsonStr != null) {
        try {
          final list = (json.decode(jsonStr) as List).map((e) => e as int).toList();
          _ids.addAll(list);
        } catch (_) {
          // ignore parse errors
        }
      }
      _loaded = true;
      return;
    }

    // Cloud mode (logged in): Firestore under users/{uid}
    _doc = FirebaseFirestore.instance.collection('users').doc(uid);

    // Fetch cloud
    final snap = await _doc!.get();
    final cloudRaw = (snap.data()?['favorite_ids'] as List?) ?? const [];
    final cloud = cloudRaw
        .map((e) => e is int ? e : int.tryParse('$e'))
        .whereType<int>()
        .toSet();

    // Read local to merge on first login of this device
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_key);
    final local = <int>{
      if (jsonStr != null)
        ...((json.decode(jsonStr) as List)
            .map((e) => e is int ? e : int.tryParse('$e'))
            .whereType<int>())
    };

    _ids
      ..clear()
      ..addAll({...cloud, ...local});
    await _save(); // ensure merged favorites are persisted to cloud
    _loaded = true;
  }

  Future<void> _save() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, json.encode(_ids.toList()));
      return;
    }
    final ref = _doc ?? FirebaseFirestore.instance.collection('users').doc(uid);
    await ref.set({'favorite_ids': _ids.toList()}, SetOptions(merge: true));
  }

  Set<int> all() => Set<int>.from(_ids);

  bool contains(int id) => _ids.contains(id);

  Future<void> add(int id) async {
    await load();
    if (_ids.add(id)) {
      await _save();
    }
  }

  Future<void> remove(int id) async {
    await load();
    if (_ids.remove(id)) {
      await _save();
    }
  }

  Future<bool> toggle(int id) async {
    await load();
    bool now;
    if (_ids.contains(id)) {
      _ids.remove(id);
      now = false;
    } else {
      _ids.add(id);
      now = true;
    }
    await _save();
    return now;
  }
}
