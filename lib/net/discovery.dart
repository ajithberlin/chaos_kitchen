// Platform-selecting facade: real UDP discovery on native builds, a no-op
// scanner on web (raw sockets are unavailable there).
export 'discovery_stub.dart' if (dart.library.io) 'discovery_io.dart';
