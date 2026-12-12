# ZoneXz Osmium box admin

โฟลเดอร์นี้เป็น backend ขั้นแรกสำหรับรับคำสั่งเช่า, สลิป PromptPay และลิงก์ซอง TrueMoney พร้อมหน้า admin ที่ `/admin` โดยใช้ SQLite และเก็บไฟล์สลิปใน `data/slips/`.

## ตั้งค่าใน server

คัดลอก `.env.example` เป็น `.env` แล้วกำหนด `PROMPTPAY_ID_TYPE` ให้ตรงกับ PromptPay ID จริงก่อนเปิดรับเงิน ค่า `PROMPTPAY_ID`, `TRUEMONEY_RECEIVER`, `ADMIN_TOKEN` และ API URL ต้องเป็น environment secret บน server ห้ามใส่ลง APK หรือ commit เข้า Git.

รันแบบ local ได้ด้วย `python -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt && uvicorn app:app --reload --port 8000` หรือใช้ Dockerfile. ตั้งค่าแอป Android ด้วย `--dart-define=OSMIUM_PAYMENT_API=https://โดเมน-backend`.

PromptPay QR เป็น payload ตามมาตรฐาน EMV และใช้ยอดของ order แต่การยืนยันว่าเงินเข้าจริงยังเป็นงานของผู้ดูแลตรวจสลิปใน admin. TrueMoney จะเรียก gateway ที่กำหนดใน `TRUEMONEY_API_BASE`; ควรใช้ gateway ที่คุณควบคุมเองและต้องป้องกันการเรียกซ้ำ/ธุรกรรม timeout ใน production.

ก่อน production ควรเพิ่ม authentication ที่แข็งแรง, HTTPS, object storage, database สำรอง, rate limit, virus scanning, transaction idempotency และระบบ admin สำหรับอนุมัติ/ปฏิเสธ order อย่างเป็นทางการ.
