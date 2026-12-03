import 'package:flutter/foundation.dart';

import 'src/launch.dart';

/// Host of this process; tests replace it before calling [main].
@visibleForTesting
SetupHost setupHost = SetupHost.system();

/// Entry point of the setup UI, see [runSetup].
Future<void> main(List<String> args) => runSetup(args, setupHost);
