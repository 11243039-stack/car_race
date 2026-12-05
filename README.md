# PROJECT CIRCUIT RUSH

เกมแข่งรถ 2D มุมมองจากด้านบน สำหรับมือถือแนวนอน พัฒนาด้วย Flutter Web
เล่นบน iPhone ผ่าน Safari: https://11243039-stack.github.io/car_race/

## วิธีควบคุม

- รถเร่งเอง
- เอียงโทรศัพท์ซ้าย–ขวาเพื่อเลี้ยว
- ปุ่มขวา: กดค้างตอนเลี้ยว = ดริฟต์, กดตอนไม่เลี้ยว = เบรก
- ปุ่มซ้าย: Nitro
- คีย์บอร์ด (คอมพิวเตอร์): ← → เลี้ยว, Space เบรก/ดริฟต์, Shift Nitro

## สิ่งที่มีในต้นแบบ

- 3 สนาม: Harbor Yard Circuit, Coastal Highway, Desert Dunes (พื้นทราย)
- รถ 3 คัน: Hauler T1 (รถบรรทุก), Street Comet, Apex GT (Class B)
- Drift Score + Combo, Nitro (ชาร์จจากดริฟต์และไอเทมในสนาม), รถ AI 3 คัน
- Career (เงินรางวัล), Championship (3 สนาม สนามละ 2 รอบ คะแนน 10/6/3/1)
- โรงรถ: ซื้อรถ อัปเกรด 5 อย่าง (Engine, Tires, Nitro Tank, Drift Tuning, Body)
- ความคืบหน้าบันทึกในเบราว์เซอร์

## โครงสร้างโค้ด

| ไฟล์ | หน้าที่ |
| --- | --- |
| `lib/data/tracks.dart` | ข้อมูลสนาม: จุดพิกัด พื้นผิว สีธีม |
| `lib/data/cars.dart` | ค่าสถานะรถ อัปเกรด คู่แข่ง AI |
| `lib/game/track_geometry.dart` | สร้างเส้นสนามโค้งจากจุดพิกัด (Catmull-Rom) |
| `lib/game/race_sim.dart` | ฟิสิกส์รถ ดริฟต์ Nitro AI การชน นับรอบ |
| `lib/game/race_painter.dart` | วาดสนาม รถ แผนที่ย่อ |
| `lib/game/race_screen.dart` | หน้าแข่ง HUD ปุ่ม รับค่าการเอียง |
| `lib/ui/screens.dart` | เมนู Career Championship โรงรถ สรุปผล ตั้งค่า |
| `web/index.html` | ขอสิทธิ์เซนเซอร์และอ่านค่า devicemotion บน Safari |

## Build

```
flutter test
flutter build web --release --base-href /car_race/ --pwa-strategy=none
```

โหมดเดโม (AI ขับให้): เปิด `?demo=harbor` หรือ `coastal`, `desert` และเลือกรถด้วย `&car=truck|comet|apex`
