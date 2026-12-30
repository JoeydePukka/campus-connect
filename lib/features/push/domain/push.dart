/// Whether this device shows notifications while the app is closed.
enum PushStatus {
  /// This browser or platform cannot.
  unsupported,

  /// iPhone and iPad: only after adding the site to the home screen.
  install,

  /// The reader refused in the browser. Only the browser's settings undo that.
  blocked,
  off,
  on,
}

/// Where a browser's push service delivers, and the keys to encrypt for it.
typedef PushSubscription = ({String endpoint, String p256dh, String auth});

/// The browser or phone.
abstract interface class PushDevice {
  Future<PushStatus> status();

  /// Whether the reader has already said yes, so that nothing will be asked.
  Future<bool> allowed();

  /// Shows the permission question. Call it first thing after a tap: browsers
  /// ignore it otherwise.
  Future<bool> ask();
  Future<PushSubscription> subscribe(String publicKey);
  Future<PushSubscription?> existing();
  Future<void> unsubscribe();
}

/// The server's list of devices to notify.
abstract interface class PushRepository {
  /// Null while the server cannot send.
  Future<String?> publicKey();
  Future<void> save(PushSubscription subscription);
  Future<void> remove(String endpoint);
}
