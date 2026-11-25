import 'package:material_ui/material_ui.dart';

/// A page route that still returns a result when it is closed without one:
/// by the back button, Android's back gesture or iOS swipe-back.
///
/// A screen that wants to report "something changed" sets [pendingResult]
/// (see [setPendingResult]) instead of wrapping itself in
/// `PopScope(canPop: false)`, which would turn off iOS swipe-back.
class ResultPageRoute<T> extends MaterialPageRoute<T> {
  ResultPageRoute({required super.builder, this.pendingResult});

  /// What the route returns when it is popped without a result.
  T? pendingResult;

  @override
  T? get currentResult => pendingResult;
}

/// Sets the result the screen's route returns when it is closed without one.
/// Does nothing when the screen wasn't pushed with a [ResultPageRoute]
/// (e.g. in a test).
void setPendingResult<T>(BuildContext context, T result) {
  if (ModalRoute.of(context) case final ResultPageRoute<T> route) {
    route.pendingResult = result;
  }
}
