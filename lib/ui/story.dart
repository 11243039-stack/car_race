import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'common.dart';

/// Short story beats, shown once each.
class Story {
  static const intro = (
    'intro',
    'จากคนขับรถบรรทุก',
    'คุณคือคนขับรถบรรทุกส่งของประจำท่าเรือ ที่ขึ้นชื่อเรื่องฝีมือดริฟต์เข้าโค้ง\n\n'
        'วันหนึ่งผู้จัดการทีมแข่งเห็นคุณเหวี่ยงรถบรรทุกผ่านลานตู้คอนเทนเนอร์ และชวนลงสนาม Class C\n\n'
        'เป้าหมาย: ชนะเพื่อหาเงินซื้อรถใหม่ และไปให้ถึงแชมป์โลก Rex Vortex',
  );

  static const classB = (
    'classB',
    'ปลดล็อก Class B!',
    'ผลงานใน Championship Class C ทำให้ทีมระดับโลกจับตามองคุณ\n\n'
        'ตอนนี้ซื้อ Apex GT ได้แล้ว และใน Class B แชมป์ผู้ไม่เคยพลาดอย่าง Rex Vortex กำลังรออยู่',
  );

  static const champion = (
    'champion',
    'แชมป์ Circuit Rush!',
    'คุณเอาชนะ Rex Vortex ได้!\n\nจากคนขับรถบรรทุกส่งของ สู่แชมป์ระดับโลก ขอบคุณที่เล่นครับ',
  );

  static Future<void> showOnce(BuildContext context, (String, String, String) beat) async {
    final (id, title, body) = beat;
    if (Game.profile.seenStory.contains(id)) return;
    Game.profile.seenStory.add(id);
    Game.save();
    await showStory(context, title, body);
  }
}
