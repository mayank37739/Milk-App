import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import 'database.dart';

class BackupService {
  BackupService._();

  static final BackupService instance = BackupService._();
  static const backupFileName = 'milk_app_backup.json';
  static const driveScope = 'https://www.googleapis.com/auth/drive.file';

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  bool _initialized = false;

  Future<void> initialize() async {
    _ensureSupported();
    if (_initialized) return;
    await _googleSignIn.initialize();
    _initialized = true;
  }

  Future<GoogleSignInAccount> signIn() async {
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      throw UnsupportedError(
        'Google Sign-In is not supported in the Windows/Linux desktop build. '
        'Run the app on Android, iOS, macOS, or Web with OAuth credentials configured.',
      );
    }
    await initialize();

    try {
      // authenticate() shows the Google Sign-In dialog on Android
      final account = await _googleSignIn.authenticate();

      // Check if Drive authorization is already available (cached)
      var authorization = await account.authorizationClient
          .authorizationForScopes([driveScope]);

      // If not already authorized, explicitly request Drive scope permission
      if (authorization == null) {
        try {
          authorization = await account.authorizationClient.authorizeScopes([
            driveScope,
          ]);
        } catch (e) {
          throw StateError(
            'Failed to request Google Drive authorization: ${e.toString()}',
          );
        }
      }

      return account;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    await initialize();
    await _googleSignIn.signOut();
  }

  Future<GoogleSignInAccount?> restorePreviousSignIn() async {
    await initialize();
    return _googleSignIn.attemptLightweightAuthentication();
  }

  Future<String> uploadBackup(GoogleSignInAccount account) async {
    _ensureSupported();
    try {
      // First check if authorization is already available (cached)
      var authorization = await account.authorizationClient
          .authorizationForScopes([driveScope]);

      // If not cached, explicitly request Drive scope authorization from user
      if (authorization == null) {
        try {
          authorization = await account.authorizationClient.authorizeScopes([
            driveScope,
          ]);
        } catch (e) {
          throw StateError(
            'Failed to request Google Drive authorization: ${e.toString()}',
          );
        }
      }

      final client = _GoogleAuthClient(authorization.accessToken);
      try {
        final api = drive.DriveApi(client);
        final json = jsonEncode(await AppDatabase.instance.exportBackup());
        final bytes = Uint8List.fromList(utf8.encode(json));
        final media = drive.Media(
          Stream<List<int>>.value(bytes),
          bytes.length,
          contentType: 'application/json',
        );
        final existing = await api.files.list(
          q: "name = '$backupFileName' and trashed = false",
          $fields: 'files(id,name)',
          pageSize: 1,
        );
        final file = drive.File()..name = backupFileName;
        if (existing.files case [final existingFile, ...]) {
          await api.files.update(file, existingFile.id!, uploadMedia: media);
          return existingFile.id!;
        }
        final created = await api.files.create(file, uploadMedia: media);
        return created.id!;
      } finally {
        client.close();
      }
    } catch (e) {
      throw StateError('Backup upload failed: ${e.toString()}');
    }
  }

  Future<Map<String, dynamic>> downloadBackup(
    GoogleSignInAccount account,
  ) async {
    _ensureSupported();
    try {
      // First check if authorization is already available (cached)
      var authorization = await account.authorizationClient
          .authorizationForScopes([driveScope]);

      // If not cached, explicitly request Drive scope authorization from user
      if (authorization == null) {
        try {
          authorization = await account.authorizationClient.authorizeScopes([
            driveScope,
          ]);
        } catch (e) {
          throw StateError(
            'Failed to request Google Drive authorization: ${e.toString()}',
          );
        }
      }

      final client = _GoogleAuthClient(authorization.accessToken);
      try {
        final api = drive.DriveApi(client);
        final existing = await api.files.list(
          q: "name = '$backupFileName' and trashed = false",
          $fields: 'files(id,name,modifiedTime)',
          pageSize: 1,
        );
        if (existing.files == null || existing.files!.isEmpty) {
          throw StateError('No Google Drive backup was found');
        }
        final fileId = existing.files!.first.id!;
        final media = await api.files.get(
          fileId,
          downloadOptions: drive.DownloadOptions.fullMedia,
        ) as drive.Media;
        final bytes = <int>[];
        await for (final chunk in media.stream) {
          bytes.addAll(chunk);
        }
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Backup JSON must contain an object');
        }
        return decoded;
      } finally {
        client.close();
      }
    } catch (e) {
      throw StateError('Backup download failed: ${e.toString()}');
    }
  }

  Future<void> restoreFromDrive(GoogleSignInAccount account) async {
    final backup = await downloadBackup(account);
    await AppDatabase.instance.restoreBackup(backup);
  }

  void _ensureSupported() {
    if (kIsWeb) {
      throw UnsupportedError('Google Drive backup is unavailable on web.');
    }
  }
}

class _GoogleAuthClient extends http.BaseClient {
  _GoogleAuthClient(this._accessToken);

  final String _accessToken;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
