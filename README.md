# TILT RUSH

เกมแข่งรถ 2D มุมมองจากด้านบน สำหรับมือถือแนวนอน พัฒนาด้วย Flutter Web
เล่นบน iPhone ผ่าน Safari: https://11243039-stack.github.io/car_race/

## วิธีควบคุม

| การกระทำ | วิธีควบคุม | เซนเซอร์ |
| --- | --- | --- |
| เลี้ยว | เอียงมือถือแบบพวงมาลัย (เลี้ยวสุดที่ 14° ปรับได้) | Accelerometer |
| เร่ง | อัตโนมัติ | – |
| เบรก / ดริฟต์ | ปุ่มขวา: กดค้างตอนเลี้ยว = ดริฟต์, กดตอนวิ่งตรง = เบรก · หรือสะบัดขอบบนของเครื่องเข้าหาตัวตอนเลี้ยว | Gyroscope |
| Nitro | ปุ่มซ้าย หรือเขย่าเครื่อง | Accelerometer |
| หมุนดูรถในโรงรถ | หันตัวไปรอบๆ | เข็มทิศ |

- จุดตั้งตรงของการเอียงตั้งเองตอนนับถอยหลัง 3-2-1
- ระบบช่วยเลี้ยว: วางเครื่องตรง รถค่อยๆ กลับมาตามแนวถนน
- ปรับความไวได้ระหว่างแข่ง (เมนูหยุดเกม → Softer / Sharper)
- ปุ่มเลี้ยว ◀ ▶ เปิดได้ใน Settings (ขึ้นเองถ้าเครื่องไม่มีเซนเซอร์)
- คีย์บอร์ด (คอมพิวเตอร์): ← → เลี้ยว, Space เบรก/ดริฟต์, Shift Nitro

## สิ่งที่มีในต้นแบบ

- 3 สนาม: Harbor Yard Circuit, Coastal Highway, Desert Dunes (พื้นทราย)
- รถ 3 คัน: Hauler T1 (รถบรรทุก), Street Comet, Apex GT (Class B)
- Drift Score + Combo, Nitro (ชาร์จจากดริฟต์และไอเทมในสนาม), รถ AI 3 คัน
- Career (เงินรางวัล), Championship (3 สนาม สนามละ 2 รอบ คะแนน 10/6/3/1)
- โรงรถ: ซื้อรถ อัปเกรด 5 อย่าง (Engine, Tires, Nitro Tank, Drift Tuning, Body)
- ผู้เล่นตั้งชื่อคนขับเองตอนเริ่มเล่นครั้งแรก (เปลี่ยนได้ใน Settings) ชื่อขึ้นในตารางอันดับและเรื่องราว
- เรื่องราวสั้นๆ ตอนปลดล็อกคลาส · หน้า How to Play
- เสียงสังเคราะห์ (ไม่ใช้ไฟล์เสียง) เลือกเสียงเครื่องยนต์ได้ 6 แบบ
- สถิติรอบที่เร็วที่สุดของแต่ละสนาม และเหรียญทอง/เงิน/ทองแดงตามเวลาต่อรอบ
- กล้อง 3 แบบ (หมุนตามถนน / หมุนตามรถ / ไม่หมุน)
- จอไม่ดับระหว่างแข่ง · หยุดเกมเองเมื่อออกจากแอป
- ความคืบหน้าบันทึกในเบราว์เซอร์

## โครงสร้างโค้ด

| ไฟล์ | หน้าที่ |
| --- | --- |
| `lib/data/tracks.dart` | ข้อมูลสนาม: จุดพิกัด พื้นผิว สีธีม |
| `lib/data/cars.dart` | ค่าสถานะรถ อัปเกรด คู่แข่ง AI |
| `lib/data/profile.dart` | ข้อมูลผู้เล่นและการตั้งค่าที่บันทึกไว้ |
| `lib/game/track_geometry.dart` | สร้างเส้นสนามโค้งจากจุดพิกัด (Catmull-Rom) |
| `lib/game/race_sim.dart` | ฟิสิกส์รถ ดริฟต์ Nitro AI การชน นับรอบ ระบบช่วยเลี้ยว |
| `lib/game/steering.dart` | แปลงค่าการเอียงเป็นการเลี้ยว (dead zone, มุมเลี้ยวสุด, ตั้งจุดตรง) |
| `lib/game/race_painter.dart` | วาดสนาม รถ กล้อง แผนที่ย่อ |
| `lib/game/effects.dart` | ควัน ฝุ่น ประกายไฟ เปลวไฟ Nitro |
| `lib/game/race_screen.dart` | หน้าแข่ง HUD ปุ่ม รับค่าเซนเซอร์ เสียง |
| `lib/platform/browser.dart` | เชื่อมกับ JavaScript: เซนเซอร์ เต็มจอ กันจอดับ บันทึกข้อมูล |
| `lib/platform/sound.dart` | เรียกใช้เสียงสังเคราะห์ |
| `lib/ui/screens.dart` | เมนู Career Championship โรงรถ สรุปผล ตั้งค่า |
| `lib/ui/tutorial.dart` | หน้า How to Play |
| `web/index.html` | ขอสิทธิ์เซนเซอร์ อ่านค่า devicemotion / deviceorientation ตรวจจับท่าเขย่าและสะบัด เสียง Web Audio กันจอดับ |

## Build

```
flutter test
flutter build web --release --base-href /car_race/ --pwa-strategy=none
```

ลิงก์สำหรับทดสอบและถ่ายภาพหน้าจอ:
- `?demo=harbor` (หรือ `coastal`, `desert`) และ `&car=truck|comet|apex`: AI ขับให้
- `?guide=0` ถึง `4`: หน้า How to Play แต่ละหน้า
- `?screen=menu|career|championship|garage|settings`: เปิดหน้านั้นโดยตรง
