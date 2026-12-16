/// Release builds pass `--dart-define=OFFLINE=true`. The app then keeps its data
/// on the device and does not call Firebase or the API.
const bool kOffline = bool.fromEnvironment('OFFLINE');
