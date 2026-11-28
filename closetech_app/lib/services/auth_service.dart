import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/config.dart';
import '../models/models.dart';
import 'storage_service.dart';

class AuthService {
  late StorageService _storage;
  late SharedPreferences _prefs;
  static const _usersFile = 'users.json';
  static const _sessionKey = 'session_uid';
  static const _remoteKey = 'session_remote_user';

  static bool firebaseReady = false;

  bool get _useFirebase => firebaseReady && !_remote;

  String _fbError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Ya existe una cuenta con ese correo';
      case 'invalid-email':
        return 'El correo no es válido';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres';
      case 'user-not-found':
        return 'No existe una cuenta con ese correo';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos';
      case 'network-request-failed':
        return 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera un momento e inténtalo de nuevo';
      case 'operation-not-allowed':
        return 'Falta activar "Correo electrónico/contraseña" en Firebase > Authentication > Método de acceso';
      default:
        return e.message ?? 'Error de autenticación (${e.code})';
    }
  }

  AuthUser _fbUser(User u, [String fallbackName = '']) =>
      AuthUser(id: u.uid, email: u.email ?? '', name: (u.displayName ?? fallbackName));

  bool get _remote => AppConfig.supabaseUrl.isNotEmpty && AppConfig.supabaseAnonKey.isNotEmpty;
  String get _base => AppConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');

  Map<String, String> get _headers => {
        'apikey': AppConfig.supabaseAnonKey,
        if (AppConfig.supabaseAnonKey.startsWith('eyJ')) 'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
        'Content-Type': 'application/json',
      };

  String _remoteError(http.Response r) {
    String msg = '';
    try {
      final j = jsonDecode(r.body);
      if (j is Map) msg = (j['msg'] ?? j['error_description'] ?? j['message'] ?? j['error'] ?? '').toString();
    } catch (_) {}
    final l = msg.toLowerCase();
    if (l.contains('already registered') || l.contains('already been registered')) return 'Ya existe una cuenta con ese correo';
    if (l.contains('invalid login')) return 'Correo o contraseña incorrectos';
    if (l.contains('not confirmed')) return 'Debes confirmar tu correo antes de iniciar sesión (revisa tu bandeja)';
    if (l.contains('password') && l.contains('characters')) return 'La contraseña debe tener al menos 6 caracteres';
    if (l.contains('rate limit')) return 'Demasiados intentos. Espera un momento e inténtalo de nuevo';
    if (r.statusCode == 401 || l.contains('invalid api key')) return 'La clave de Supabase no es válida (revisa AppConfig)';
    return msg.isEmpty ? 'Error del servidor (${r.statusCode})' : msg;
  }

  AuthUser _fromRemote(Map u, String fallbackName) {
    final meta = (u['user_metadata'] is Map) ? Map<String, dynamic>.from(u['user_metadata'] as Map) : <String, dynamic>{};
    final name = (meta['name'] ?? fallbackName).toString();
    return AuthUser(id: (u['id'] as String).replaceAll('-', '').substring(0, 12), email: (u['email'] ?? '') as String, name: name);
  }

  Future<void> _saveRemote(AuthUser u) async {
    await _prefs.setString(_remoteKey, jsonEncode({'id': u.id, 'email': u.email, 'name': u.name}));
  }

  void attach(StorageService s, SharedPreferences p) {
    _storage = s;
    _prefs = p;
  }

  String _hash(String salt, String pass) => sha256.convert(utf8.encode('$salt:$pass')).toString();

  Future<List<Map<String, dynamic>>> _users() async {
    final j = await _storage.readJson(_usersFile);
    return ((j['users'] ?? []) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<AuthUser?> restoreSession() async {
    if (_useFirebase) {
      final cu = FirebaseAuth.instance.currentUser;
      if (cu != null) return _fbUser(cu);
    }
    final raw = _prefs.getString(_remoteKey);
    if (raw != null) {
      try {
        final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return AuthUser(id: m['id'] as String, email: m['email'] as String, name: (m['name'] ?? '') as String);
      } catch (_) {
        await _prefs.remove(_remoteKey);
      }
    }
    final id = _prefs.getString(_sessionKey);
    if (id == null) return null;
    final u = (await _users()).where((e) => e['id'] == id);
    if (u.isEmpty) return null;
    final e = u.first;
    return AuthUser(id: e['id'] as String, email: e['email'] as String, name: (e['name'] ?? '') as String);
  }

  Future<(AuthUser?, String?)> register(String email, String password, String name) async {
    email = email.trim().toLowerCase();
    if (_useFirebase) {
      try {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
        await cred.user?.updateDisplayName(name.trim());
        await cred.user?.reload();
        final u = FirebaseAuth.instance.currentUser ?? cred.user!;
        return (_fbUser(u, name.trim()), null);
      } on FirebaseAuthException catch (e) {
        return (null, _fbError(e));
      } catch (_) {
        return (null, 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo');
      }
    }
    if (_remote) {
      try {
        final r = await http
            .post(Uri.parse('$_base/auth/v1/signup'),
                headers: _headers, body: jsonEncode({'email': email, 'password': password, 'data': {'name': name.trim()}}))
            .timeout(const Duration(seconds: 20));
        if (r.statusCode >= 400) return (null, _remoteError(r));
        final j = jsonDecode(r.body) as Map;
        final u = j['user'] is Map ? j['user'] as Map : j;
        if (j['access_token'] == null) {

          final (lu, le) = await login(email, password);
          if (lu != null) return (lu, null);
          return (null, le != null && le.contains('confirmar')
              ? 'Cuenta creada, pero Supabase pide confirmar el correo. Desactiva "Confirm email" en Supabase o confírmala allí.'
              : le);
        }
        final user = _fromRemote(u, name.trim());
        await _saveRemote(user);
        return (user, null);
      } catch (_) {
        return (null, 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo');
      }
    }
    final users = await _users();
    if (users.any((e) => e['email'] == email)) return (null, 'Ya existe una cuenta con ese correo');
    final id = const Uuid().v4().substring(0, 8);
    final salt = const Uuid().v4();
    users.add({'id': id, 'email': email, 'name': name.trim(), 'salt': salt, 'hash': _hash(salt, password)});
    await _storage.writeJson(_usersFile, {'users': users});
    await _prefs.setString(_sessionKey, id);
    return (AuthUser(id: id, email: email, name: name.trim()), null);
  }

  Future<(AuthUser?, String?)> login(String email, String password) async {
    email = email.trim().toLowerCase();
    if (_useFirebase) {
      try {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
        return (_fbUser(cred.user!), null);
      } on FirebaseAuthException catch (e) {
        return (null, _fbError(e));
      } catch (_) {
        return (null, 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo');
      }
    }
    if (_remote) {
      try {
        final r = await http
            .post(Uri.parse('$_base/auth/v1/token?grant_type=password'),
                headers: _headers, body: jsonEncode({'email': email, 'password': password}))
            .timeout(const Duration(seconds: 20));
        if (r.statusCode >= 400) return (null, _remoteError(r));
        final j = jsonDecode(r.body) as Map;
        final user = _fromRemote(j['user'] as Map, '');
        await _saveRemote(user);
        return (user, null);
      } catch (_) {
        return (null, 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo');
      }
    }
    final users = await _users();
    final m = users.where((e) => e['email'] == email);
    if (m.isEmpty) return (null, 'No existe una cuenta con ese correo');
    final u = m.first;
    if (_hash(u['salt'] as String, password) != u['hash']) return (null, 'Contraseña incorrecta');
    await _prefs.setString(_sessionKey, u['id'] as String);
    return (AuthUser(id: u['id'] as String, email: email, name: (u['name'] ?? '') as String), null);
  }

  Future<void> logout() async {
    if (_useFirebase) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    await _prefs.remove(_sessionKey);
    await _prefs.remove(_remoteKey);
  }

  Future<void> deleteAccount(String id) async {
    final users = await _users();
    users.removeWhere((e) => e['id'] == id);
    await _storage.writeJson(_usersFile, {'users': users});
    await _prefs.remove(_sessionKey);
    await _prefs.remove(_remoteKey);
  }
}
