import 'dart:async';

import 'package:dio/dio.dart';
import 'package:just_audio/just_audio.dart' show AndroidEqualizer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/platform/device_volume.dart';
import 'package:soundify/core/platform/notification_permission.dart';
import 'package:soundify/core/security/biometric_service.dart';
import 'package:soundify/core/security/device_security.dart';
import 'package:soundify/core/storage/prefs.dart';
import 'package:soundify/core/storage/secure_token_storage.dart';
import 'package:soundify/data/models/auth_tokens.dart';
import 'package:soundify/data/models/login_result.dart';
import 'package:soundify/data/models/otp_request_result.dart';
import 'package:soundify/data/models/otp_verify_result.dart';
import 'package:soundify/data/models/paged.dart';
import 'package:soundify/data/models/playlist.dart';
import 'package:soundify/data/models/register_result.dart';
import 'package:soundify/data/models/track.dart';
import 'package:soundify/data/models/user.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/data/repositories/favorites_repository.dart';
import 'package:soundify/data/repositories/playlists_repository.dart';
import 'package:soundify/data/repositories/tracks_repository.dart';
import 'package:soundify/features/player/player_controller.dart';
import 'package:soundify/features/player/player_engine.dart';

/// In-memory token storage (no platform channel in tests).
class MemoryTokenStorage extends SecureTokenStorage {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> save(AuthTokens t) async => tokens = t;
  @override
  Future<void> clear() async => tokens = null;
}

/// Auth repository that behaves like the real course server, in memory:
/// - register → account created *unverified*, code "emailed", no tokens;
/// - login → 400 wrong credentials, 403 if unverified, tokens otherwise;
/// - otp/verify → marks the email verified, returns `{verified: true}` and
///   NO tokens (unless [otpReturnsTokens] is set).
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(Dio());

  static const validCode = '123456';
  static const tokens = AuthTokens(accessToken: 'acc', refreshToken: 'ref');

  /// email → password
  final _passwords = <String, String>{};
  final _verified = <String>{};

  final registered = <String>[];
  final otpRequests = <String>[];
  int loginCalls = 0;
  int meCalls = 0;
  Duration resendAfter = const Duration(seconds: 60);
  bool otpReturnsTokens = false;

  void addVerifiedAccount(String email, String password) {
    _passwords[email] = password;
    _verified.add(email);
  }

  @override
  Future<RegisterResult> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    if (_passwords.containsKey(email)) {
      throw const ApiException(
        code: 'conflict',
        message: 'exists',
        statusCode: 409,
      );
    }
    registered.add(email);
    _passwords[email] = password;
    return const RegisterResult(verificationRequired: true);
  }

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (_passwords[email] != password) {
      throw const ApiException(
        code: 'invalid_credentials',
        message: 'ایمیل یا رمز عبور اشتباه است.',
        statusCode: 400,
      );
    }
    if (!_verified.contains(email)) {
      throw const ApiException(
        code: 'email_not_verified',
        message: 'not verified',
        statusCode: 403,
      );
    }
    return LoginResult(tokens: tokens, user: user);
  }

  @override
  Future<OtpRequestResult> requestOtp(String email) async {
    otpRequests.add(email);
    return OtpRequestResult(resendAfter: resendAfter);
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required String email,
    required String code,
  }) async {
    if (code != validCode) {
      throw const ApiException(
        code: 'invalid_code',
        message: 'کد نادرست است.',
        statusCode: 400,
      );
    }
    _verified.add(email);
    return OtpVerifyResult(
      verified: true,
      tokens: otpReturnsTokens ? tokens : null,
    );
  }

  final resetRequests = <String>[];

  @override
  Future<OtpRequestResult> requestPasswordReset(String email) async {
    resetRequests.add(email);
    return OtpRequestResult(resendAfter: resendAfter);
  }

  @override
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    if (code != validCode) {
      throw const ApiException(
        code: 'invalid_code',
        message: 'کد نادرست است.',
        statusCode: 400,
      );
    }
    _passwords[email] = newPassword;
  }

  /// Tokens passed to [logout].
  final loggedOut = <AuthTokens>[];
  bool failLogout = false;

  @override
  Future<void> logout(AuthTokens tokens) async {
    loggedOut.add(tokens);
    if (failLogout) {
      throw const ApiException(code: 'no_connection', message: 'offline');
    }
  }

  static const user = User(id: '1', email: 'a@b.co', username: 'amir');

  @override
  Future<User> me() async {
    meCalls++;
    return user;
  }
}

/// Biometric sensor stand-in: returns [nextResult] for every prompt.
class FakeBiometricService extends BiometricService {
  FakeBiometricService({this.available = true});

  bool available;
  BiometricResult nextResult = BiometricResult.success;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<BiometricResult> authenticate(String reason) async {
    prompts++;
    return nextResult;
  }
}

/// Overrides every test needs when the whole app is pumped: in-memory
/// SharedPreferences (seeded with [prefs]), a fake biometric sensor, a
/// fixed device-security report and an in-memory catalog ([tracks]).
/// Device security stand-in returning a fixed [report].
class FakeDeviceSecurityService extends DeviceSecurityService {
  FakeDeviceSecurityService([this.report = secure]);

  static const secure = DeviceSecurityReport(
    rooted: false,
    emulator: false,
    developerMode: false,
    usbDebugging: false,
    externalStorage: false,
  );

  final DeviceSecurityReport report;

  @override
  Future<DeviceSecurityReport> check() async => report;
}

Future<List<Override>> appTestOverrides({
  FakeBiometricService? biometric,
  FakeTracksRepository? tracks,
  FakeFavoritesRepository? favorites,
  FakePlaylistsRepository? playlists,
  FakePlayerEngine? player,
  FakeNotificationPermission? notifications,
  FakeDeviceVolume? volume,
  DeviceSecurityReport deviceSecurity = FakeDeviceSecurityService.secure,
  Map<String, Object> prefs = const {},
}) async {
  // Onboarding counts as seen unless a test says otherwise.
  SharedPreferences.setMockInitialValues({
    PrefKeys.onboardingSeen: true,
    ...prefs,
  });
  return [
    sharedPreferencesProvider.overrideWithValue(
      await SharedPreferences.getInstance(),
    ),
    biometricServiceProvider.overrideWithValue(
      biometric ?? FakeBiometricService(),
    ),
    deviceSecurityServiceProvider.overrideWithValue(
      FakeDeviceSecurityService(deviceSecurity),
    ),
    tracksRepositoryProvider.overrideWithValue(
      tracks ?? FakeTracksRepository(const []),
    ),
    favoritesRepositoryProvider.overrideWithValue(
      favorites ?? FakeFavoritesRepository(),
    ),
    playlistsRepositoryProvider.overrideWithValue(
      playlists ?? FakePlaylistsRepository(),
    ),
    playerEngineProvider.overrideWithValue(player ?? FakePlayerEngine()),
    notificationPermissionProvider.overrideWithValue(
      notifications ?? FakeNotificationPermission(),
    ),
    deviceVolumeProvider.overrideWithValue(volume ?? FakeDeviceVolume()),
  ];
}

Track fakeTrack(String id, {String artist = 'Ebi'}) => Track(
  id: id,
  title: 'Song $id',
  artist: artist,
  album: 'Album',
  coverUrl: '',
  duration: const Duration(seconds: 200),
  streamUrl: 'https://example.test/$id',
);

/// One recorded `list()` call.
typedef ListCall = ({
  int page,
  String? query,
  String? artist,
  CancelToken? token,
});

/// In-memory catalog: [catalog] split into pages of [pageSize]. A search
/// matches title or artist (case-insensitive). Set [failNext] to make the
/// next call throw, [delay] to slow calls down.
class FakeTracksRepository extends TracksRepository {
  FakeTracksRepository(this.catalog, {this.featuredTracks = const []})
    : super(Dio());

  List<Track> catalog;
  List<Track> featuredTracks;
  int pageSize = 3;
  Duration delay = Duration.zero;
  ApiException? failNext;

  /// Like [failNext], but only for the next `list()` call.
  ApiException? failNextList;
  final calls = <ListCall>[];

  static const serverError = ApiException(
    code: 'server_error',
    message: 'خطای سرور. کمی بعد دوباره تلاش کنید.',
    statusCode: 500,
  );

  @override
  Future<List<Track>> featured() async {
    await Future<void>.delayed(delay);
    _maybeFail();
    return featuredTracks;
  }

  @override
  Future<Paged<Track>> list({
    int page = 1,
    String? query,
    String? artist,
    CancelToken? cancelToken,
  }) async {
    calls.add((page: page, query: query, artist: artist, token: cancelToken));
    await Future<void>.delayed(delay);
    if (cancelToken?.isCancelled ?? false) {
      throw const ApiException(code: 'cancelled', message: 'درخواست لغو شد.');
    }
    final listError = failNextList;
    if (listError != null) {
      failNextList = null;
      throw listError;
    }
    _maybeFail();
    final q = query?.toLowerCase();
    final matches = catalog.where((t) {
      if (artist != null && t.artist != artist) return false;
      if (q == null) return true;
      return t.title.toLowerCase().contains(q) ||
          t.artist.toLowerCase().contains(q);
    }).toList();
    final start = (page - 1) * pageSize;
    final items = matches.skip(start).take(pageSize).toList();
    return Paged(
      items: items,
      totalCount: matches.length,
      hasMore: start + pageSize < matches.length,
    );
  }

  void _maybeFail() {
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }
}

/// In-memory favorites "server". [failNext] makes the next call throw;
/// [delay] slows add/remove down.
class FakeFavoritesRepository extends FavoritesRepository {
  FakeFavoritesRepository([List<Track> initial = const []])
    : liked = [...initial],
      super(Dio());

  final List<Track> liked;
  final requests = <String>[]; // 'add:id' / 'remove:id'
  ApiException? failNext;
  Duration delay = Duration.zero;

  /// Tracks the catalog knows, so `add(id)` can store the full track.
  final known = <String, Track>{};

  @override
  Future<List<Track>> list() async {
    _maybeFail();
    return [for (final t in liked) t.copyWith(isFavorite: true)];
  }

  @override
  Future<void> add(String trackId) async {
    requests.add('add:$trackId');
    await Future<void>.delayed(delay);
    _maybeFail();
    if (liked.every((t) => t.id != trackId)) {
      liked.insert(0, known[trackId] ?? fakeTrack(trackId));
    }
  }

  @override
  Future<void> remove(String trackId) async {
    requests.add('remove:$trackId');
    await Future<void>.delayed(delay);
    _maybeFail();
    liked.removeWhere((t) => t.id == trackId);
  }

  void _maybeFail() {
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }
}

/// In-memory playlists "server" (newest first). [failNext] makes the next
/// call throw.
class FakePlaylistsRepository extends PlaylistsRepository {
  FakePlaylistsRepository() : super(Dio());

  /// id → (name, description, tracks)
  final data =
      <String, ({String name, String description, List<Track> tracks})>{};
  final order = <String>[];
  final requests = <String>[];
  ApiException? failNext;
  int _nextId = 1;

  Playlist _toPlaylist(String id, {bool withTracks = false}) {
    final p = data[id]!;
    return Playlist(
      id: id,
      name: p.name,
      description: p.description,
      trackCount: p.tracks.length,
      coverUrl: p.tracks.isEmpty ? '' : p.tracks.first.coverUrl,
      tracks: withTracks ? [...p.tracks] : null,
    );
  }

  String seed(String name, {List<Track> tracks = const []}) {
    final id = 'pl${_nextId++}';
    data[id] = (name: name, description: '', tracks: [...tracks]);
    order.insert(0, id);
    return id;
  }

  @override
  Future<List<Playlist>> list() async {
    _maybeFail();
    return [for (final id in order) _toPlaylist(id)];
  }

  @override
  Future<Playlist> get(String id) async {
    requests.add('get:$id');
    _maybeFail();
    if (!data.containsKey(id)) {
      throw const ApiException(
        code: 'not_found',
        message: 'پیدا نشد.',
        statusCode: 404,
      );
    }
    return _toPlaylist(id, withTracks: true);
  }

  @override
  Future<Playlist> create({
    required String name,
    String description = '',
  }) async {
    requests.add('create:$name');
    _maybeFail();
    final id = seed(name);
    data[id] = (name: name, description: description, tracks: <Track>[]);
    return _toPlaylist(id);
  }

  @override
  Future<Playlist> update(
    String id, {
    required String name,
    required String description,
  }) async {
    requests.add('update:$id:$name');
    _maybeFail();
    data[id] = (name: name, description: description, tracks: data[id]!.tracks);
    return _toPlaylist(id);
  }

  @override
  Future<void> delete(String id) async {
    requests.add('delete:$id');
    _maybeFail();
    data.remove(id);
    order.remove(id);
  }

  /// Tracks the catalog knows, so `addTrack(id)` can store the full track.
  final known = <String, Track>{};

  @override
  Future<bool> addTrack(String playlistId, String trackId) async {
    requests.add('add:$playlistId:$trackId');
    _maybeFail();
    final tracks = data[playlistId]!.tracks;
    if (tracks.any((t) => t.id == trackId)) return false;
    tracks.add(known[trackId] ?? fakeTrack(trackId));
    return true;
  }

  @override
  Future<void> removeTrack(String playlistId, String trackId) async {
    requests.add('remove:$playlistId:$trackId');
    _maybeFail();
    data[playlistId]!.tracks.removeWhere((t) => t.id == trackId);
  }

  void _maybeFail() {
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }
}

/// In-memory player: no audio. Records calls and emits states like the real
/// engine (index, playing, hasNext/hasPrevious, shuffle, repeat).
class FakePlayerEngine implements PlayerEngine {
  final _states = StreamController<EngineState>.broadcast();
  final _positions = StreamController<PositionData>.broadcast();
  final _failures = StreamController<PlayerFailure>.broadcast();

  final calls = <String>[];
  List<Track> queue = const [];
  int? index;
  bool playing = false;
  bool shuffle = false;
  PlayerRepeat repeat = PlayerRepeat.off;
  @override
  Duration position = Duration.zero;

  /// Makes the next [load] fail.
  bool failNextLoad = false;

  @override
  Stream<EngineState> get states => _states.stream;
  @override
  Stream<PositionData> get positions => _positions.stream;
  @override
  Stream<PlayerFailure> get failures => _failures.stream;
  @override
  AndroidEqualizer? get equalizer => null;

  void emit() => _states.add(
    EngineState(
      index: index,
      playing: playing,
      shuffle: shuffle,
      repeat: repeat,
      hasNext: _target(1) != null,
      hasPrevious: _target(-1) != null,
    ),
  );

  /// Same rule as the real engine (play order = queue order here).
  int? _target(int offset) => skipTarget(
    order: [for (var i = 0; i < queue.length; i++) i],
    current: index,
    offset: offset,
    repeat: repeat,
  );

  /// Simulates the current track ending: repeat-one plays it again,
  /// otherwise the next one starts (wrapping with repeat-all).
  void finishTrack() {
    if (repeat != PlayerRepeat.one) index = _target(1) ?? index;
    position = Duration.zero;
    emit();
  }

  void emitPosition(PositionData p) => _positions.add(p);
  void emitFailure() => _failures.add(PlayerFailure.loadFailed);

  @override
  Future<void> load(List<Track> queue, int index) async {
    calls.add('load:${queue.length}@$index');
    if (failNextLoad) {
      failNextLoad = false;
      throw PlayerFailure.loadFailed;
    }
    this.queue = queue;
    this.index = index;
    position = Duration.zero;
    emit();
  }

  @override
  Future<void> play() async {
    calls.add('play');
    playing = true;
    emit();
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    playing = false;
    emit();
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inSeconds}');
    this.position = position;
  }

  @override
  Future<void> next() async {
    calls.add('next');
    index = _target(1) ?? index;
    position = Duration.zero;
    emit();
  }

  @override
  Future<void> previous() async {
    calls.add('previous');
    index = _target(-1) ?? index;
    position = Duration.zero;
    emit();
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    calls.add('shuffle:$enabled');
    shuffle = enabled;
    emit();
  }

  @override
  Future<void> setRepeat(PlayerRepeat mode) async {
    calls.add('repeat:${mode.name}');
    repeat = mode;
    emit();
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    playing = false;
    queue = const [];
    index = null;
    emit();
  }

  @override
  Future<void> dispose() async {
    await _states.close();
    await _positions.close();
    await _failures.close();
  }
}

/// Notification permission stand-in (Android 13+ dialog).
class FakeNotificationPermission extends NotificationPermission {
  FakeNotificationPermission({this.granted = false, this.userAllows = true});

  bool granted;
  final bool userAllows;
  int requests = 0;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<bool> request() async {
    requests++;
    granted = userAllows;
    return granted;
  }
}

/// Media volume in memory. [pressHardwareButton] simulates the phone's
/// volume keys (a change that doesn't come from the app).
class FakeDeviceVolume extends DeviceVolume {
  FakeDeviceVolume([this.level = 0.6]);

  double level;
  final sets = <double>[];
  final _changes = StreamController<double>.broadcast();

  @override
  Stream<double> get changes async* {
    yield level;
    yield* _changes.stream;
  }

  @override
  Future<void> set(double value) async {
    sets.add(value);
    level = value;
    _changes.add(value);
  }

  void pressHardwareButton(double value) {
    level = value;
    _changes.add(value);
  }
}
