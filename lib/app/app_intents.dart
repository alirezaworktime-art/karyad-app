import 'package:material_ui/material_ui.dart';

/// Requests from outside the widget tree, such as a tapped notification,
/// for the screens to act on.
class AppIntents extends ChangeNotifier {
  bool _readingRequested = false;

  /// Ask the home screen to open the odometer entry.
  void requestReading() {
    _readingRequested = true;
    notifyListeners();
  }

  /// Returns true once per request, so the sheet opens a single time.
  bool takeReadingRequest() {
    final requested = _readingRequested;
    _readingRequested = false;
    return requested;
  }
}
