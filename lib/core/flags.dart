/// Opens every practical scenario without a purchase. Set for preview builds
/// (`--dart-define=UNLOCK_ALL=true`) until in-app purchases exist.
const bool kUnlockAll = bool.fromEnvironment('UNLOCK_ALL');
