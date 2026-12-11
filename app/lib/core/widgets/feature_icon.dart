import 'package:flutter/widgets.dart';

import '../theme/app_icons.dart';

/// One icon per registry feature, used wherever a feature is named.
IconData featureIcon(String id) => switch (id) {
      'step_free_entrance' => AppIcons.wheelchair,
      'stairs' => AppIcons.steps,
      'ramp' => AppIcons.ramp,
      'door_clearance' => AppIcons.door,
      'accessible_wc' => AppIcons.toilet,
      'interior_circulation' => AppIcons.path,
      'accessible_parking' => AppIcons.parking,
      'accessible_seating' => AppIcons.seat,
      'quiet_hours' => AppIcons.quiet,
      _ => AppIcons.info,
    };
