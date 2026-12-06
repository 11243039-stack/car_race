import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'common.dart';

/// Short story beats, shown once each.
class Story {
  static String get _n => Game.profile.displayName;

  static (String, String, String) get intro => (
    'intro',
    'From Truck Driver...',
    '$_n, you are a harbor delivery truck driver, famous for drifting through corners.\n\n'
        'One day a team manager sees you slide your truck through the container yard and invites you to race in Class C.\n\n'
        'Goal: win races, earn money for new cars, and take on world champion Rex Vortex.',
  );

  static (String, String, String) get classB => (
    'classB',
    'Class B Unlocked!',
    '$_n, your Class C Championship result has caught the eye of the world-class teams.\n\n'
        'You can now buy the Apex GT. In Class B, the flawless champion Rex Vortex is waiting.',
  );

  static (String, String, String) get champion => (
    'champion',
    'Tilt Rush Champion!',
    '$_n beat Rex Vortex!\n\nFrom delivery truck driver to world champion. Thanks for playing!',
  );

  static Future<void> showOnce(BuildContext context, (String, String, String) beat) async {
    final (id, title, body) = beat;
    if (Game.profile.seenStory.contains(id)) return;
    Game.profile.seenStory.add(id);
    Game.save();
    await showStory(context, title, body);
  }
}
