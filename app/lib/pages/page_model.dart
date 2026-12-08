import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../widgets/edge_swap.dart';

/// One tab of the app. It keeps its own small UI state and describes what it
/// currently looks like as an [EdgeLayout] (a snapshot, so the old controls
/// stay intact while they slide out).
abstract class PageModel extends ChangeNotifier {
  String get title;
  IconData get icon;
  EdgeLayout layout(BuildContext context);
}
