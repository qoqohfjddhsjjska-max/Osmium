from __future__ import annotations

import hashlib
import html
import os
import re
import sqlite3
import uuid
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse

import httpx
from fastapi import FastAPI, File, Header, HTTPException, UploadFile
from fastapi.responses import FileResponse, HTMLResponse
from pydantic import BaseModel, Field

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
SLIPS = DATA / "slips"
DATA.mkdir(exist_ok=True)
SLIPS.mkdir(exist_ok=True)
DB = DATA / "orders.sqlite3"
PROMPTPAY_ID = os.getenv("PROMPTPAY_ID", "")
PROMPTPAY_ID_TYPE = os.getenv("PROMPTPAY_ID_TYPE", "")
TRUEMONEY_RECEIVER = os.getenv("TRUEMONEY_RECEIVER", "")
TRUEMONEY_API_BASE = os.getenv("TRUEMONEY_API_BASE", "")
ADMIN_TOKEN = os.getenv("ADMIN_TOKEN", "")
ADMIN_EMAIL = os.getenv("ADMIN_EMAIL", "")

app = FastAPI(title="ZoneXz Osmium Box Admin API", version="0.1.0")


def db() -> sqlite3.Connection:
    connection = sqlite3.connect(DB)
    connection.row_factory = sqlite3.Row
    connection.execute("""CREATE TABLE IF NOT EXISTS orders (
      id TEXT PRIMARY KEY, game_id TEXT NOT NULL, game_title TEXT NOT NULL,
      device_id TEXT NOT NULL, device_name TEXT NOT NULL, hours INTEGER NOT NULL,
      hourly_rate INTEGER NOT NULL, total_baht INTEGER NOT NULL,
      payment_method TEXT NOT NULL, status TEXT NOT NULL,
      slip_path TEXT, provider_ref TEXT, message TEXT,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL
    )""")
    connection.commit()
    return connection


def now() -> str:
    return datetime.now(timezone.utc).isoformat()


def promptpay_payload(amount: int) -> str | None:
    """Build a PromptPay EMV payload. Receiver identity stays server-side."""
    if not PROMPTPAY_ID or not PROMPTPAY_ID_TYPE:
        return None
    value = re.sub(r"[^0-9]", "", PROMPTPAY_ID)
    if PROMPTPAY_ID_TYPE == "phone":
        if len(value) != 10 or not value.startswith("0"):
            raise HTTPException(500, "PROMPTPAY_ID_TYPE=phone ต้องเป็นเบอร์โทรไทย 10 หลัก")
        value = "0066" + value[1:]
        tag = "01"
    elif PROMPTPAY_ID_TYPE == "national_id":
        if len(value) != 13:
            raise HTTPException(500, "PromptPay national_id ต้องมี 13 หลัก")
        tag = "02"
    elif PROMPTPAY_ID_TYPE == "ewallet":
        tag = "03"
    else:
        raise HTTPException(500, "PROMPTPAY_ID_TYPE ต้องเป็น phone, national_id หรือ ewallet")
    merchant = "0016A000000677010111" + f"{tag}{len(value):02d}{value}"
    fields = "000201010212" + f"29{len(merchant):02d}{merchant}" + "5303764"
    fields += f"54{len(str(amount)):02d}{amount}5802TH" + "6304"
    # CRC-16/CCITT-FALSE required by the EMV QR format.
    crc = 0xFFFF
    for byte in fields.encode():
        crc ^= byte << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) & 0xFFFF if crc & 0x8000 else (crc << 1) & 0xFFFF
    return fields + f"{crc:04X}"


def row_json(row: sqlite3.Row) -> dict:
    result = dict(row)
    result["promptPayPayload"] = promptpay_payload(result["total_baht"]) if result["payment_method"] == "promptpay" else None
    result["slipUrl"] = f"/admin/slips/{result['id']}" if result.get("slip_path") else None
    return result


class OrderIn(BaseModel):
    gameId: str = Field(min_length=1, max_length=80)
    gameTitle: str = Field(min_length=1, max_length=160)
    deviceId: str = Field(min_length=1, max_length=160)
    deviceName: str = Field(min_length=1, max_length=160)
    hours: int = Field(ge=2, le=24)
    hourlyRate: int = Field(gt=0, le=10000)
    paymentMethod: str


class VoucherIn(BaseModel):
    voucherUrl: str = Field(min_length=8, max_length=2048)


class AdminDecision(BaseModel):
    decision: str
    message: str = Field(default="", max_length=500)


@app.on_event("startup")
def startup() -> None:
    db().close()


@app.get("/health")
def health() -> dict:
    return {"ok": True, "service": "zonexz-osmium-box", "paymentConfigured": bool(PROMPTPAY_ID and PROMPTPAY_ID_TYPE and TRUEMONEY_RECEIVER)}


def require_admin(authorization: str | None) -> None:
    if not ADMIN_TOKEN or authorization != f"Bearer {ADMIN_TOKEN}":
        raise HTTPException(401, "admin authentication required")


@app.post("/api/orders")
def create_order(payload: OrderIn) -> dict:
    if payload.paymentMethod not in {"promptpay", "truemoney"}:
        raise HTTPException(400, "paymentMethod must be promptpay or truemoney")
    order_id = uuid.uuid4().hex
    timestamp = now()
    total = payload.hours * payload.hourlyRate
    connection = db()
    connection.execute("INSERT INTO orders VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", (
        order_id, payload.gameId, payload.gameTitle, payload.deviceId, payload.deviceName,
        payload.hours, payload.hourlyRate, total, payload.paymentMethod, "awaiting_payment",
        None, None, None, timestamp, timestamp,
    ))
    connection.commit()
    row = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    return {"ok": True, "data": row_json(row)}


@app.post("/api/orders/{order_id}/slip")
async def upload_slip(order_id: str, slip: UploadFile = File(...)) -> dict:
    connection = db()
    row = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    if not row:
        connection.close(); raise HTTPException(404, "order not found")
    if slip.content_type not in {"image/jpeg", "image/png", "image/webp"}:
        connection.close(); raise HTTPException(415, "only JPEG, PNG or WebP slips are accepted")
    content = await slip.read()
    if len(content) > 8 * 1024 * 1024:
        connection.close(); raise HTTPException(413, "slip is too large")
    suffix = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp"}[slip.content_type]
    destination = SLIPS / f"{order_id}{suffix}"
    destination.write_bytes(content)
    connection.execute("UPDATE orders SET slip_path = ?, status = ?, updated_at = ? WHERE id = ?", (str(destination), "awaiting_review", now(), order_id))
    connection.commit()
    updated = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    return {"ok": True, "data": row_json(updated)}


@app.post("/api/orders/{order_id}/confirm")
def confirm_promptpay(order_id: str) -> dict:
    connection = db()
    row = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    if not row:
        connection.close(); raise HTTPException(404, "order not found")
    if not row["slip_path"]:
        connection.close(); raise HTTPException(400, "slip is required")
    connection.execute("UPDATE orders SET status = ?, message = ?, updated_at = ? WHERE id = ?", ("awaiting_review", "ส่งสลิปเข้า ZoneXz admin แล้ว รอผู้ดูแลตรวจสอบ", now(), order_id))
    connection.commit()
    updated = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    return {"ok": True, "data": row_json(updated)}


@app.post("/api/orders/{order_id}/truemoney")
async def redeem_truemoney(order_id: str, payload: VoucherIn) -> dict:
    connection = db()
    row = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    if not row:
        connection.close(); raise HTTPException(404, "order not found")
    if not TRUEMONEY_API_BASE or not TRUEMONEY_RECEIVER:
        connection.close(); raise HTTPException(503, "TrueMoney backend is not configured")
    parsed = urlparse(payload.voucherUrl)
    voucher_id = parsed.path.rstrip("/").split("/")[-1]
    if not voucher_id:
        connection.close(); raise HTTPException(400, "invalid voucher URL")
    endpoint = f"{TRUEMONEY_API_BASE.rstrip('/')}/api/{TRUEMONEY_RECEIVER}/{voucher_id}"
    async with httpx.AsyncClient(timeout=20) as client:
        response = await client.get(endpoint)
    try:
        result = response.json()
    except ValueError:
        result = {}
    received = float(result.get("data", {}).get("amount", 0) or 0)
    if response.status_code >= 400 or received < row["total_baht"]:
        status = "invalid"
        message = f"ยอด TrueMoney ไม่พอ: ได้รับ {received:g} บาท ต้องการ {row['total_baht']} บาท"
    else:
        status = "paid"
        message = f"รับ TrueMoney {received:g} บาทแล้ว"
    reference = str(result.get("data", {}).get("voucher", voucher_id))
    connection.execute("UPDATE orders SET status = ?, provider_ref = ?, message = ?, updated_at = ? WHERE id = ?", (status, reference, message, now(), order_id))
    connection.commit()
    updated = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    return {"ok": True, "data": row_json(updated)}


@app.get("/api/admin/orders")
def admin_orders(authorization: str | None = Header(default=None)) -> dict:
    require_admin(authorization)
    connection = db()
    rows = connection.execute("SELECT * FROM orders ORDER BY created_at DESC LIMIT 200").fetchall()
    connection.close()
    return {"ok": True, "data": [row_json(row) for row in rows]}


@app.get("/api/admin/orders/{order_id}/slip")
def admin_slip(order_id: str, authorization: str | None = Header(default=None)) -> FileResponse:
    require_admin(authorization)
    connection = db()
    row = connection.execute("SELECT slip_path FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    if not row or not row["slip_path"] or not Path(row["slip_path"]).is_file():
        raise HTTPException(404, "slip not found")
    return FileResponse(row["slip_path"])


@app.post("/api/admin/orders/{order_id}/decision")
def admin_decision(order_id: str, payload: AdminDecision, authorization: str | None = Header(default=None)) -> dict:
    require_admin(authorization)
    if payload.decision not in {"approve", "reject"}:
        raise HTTPException(400, "decision must be approve or reject")
    status = "paid" if payload.decision == "approve" else "invalid"
    message = payload.message or ("ผู้ดูแลอนุมัติการชำระเงินแล้ว" if status == "paid" else "ผู้ดูแลปฏิเสธการชำระเงิน")
    connection = db()
    connection.execute("UPDATE orders SET status = ?, message = ?, updated_at = ? WHERE id = ?", (status, message, now(), order_id))
    connection.commit()
    row = connection.execute("SELECT * FROM orders WHERE id = ?", (order_id,)).fetchone()
    connection.close()
    if not row:
        raise HTTPException(404, "order not found")
    return {"ok": True, "data": row_json(row)}


@app.get("/admin", response_class=HTMLResponse)
def admin(token: str | None = None) -> str:
    if ADMIN_TOKEN and token != ADMIN_TOKEN:
        return HTMLResponse("<h1>ZoneXz Osmium box admin</h1><p>ใส่ ?token=ADMIN_TOKEN เพื่อเข้าสู่ระบบ</p>", status_code=401)
    connection = db()
    rows = connection.execute("SELECT * FROM orders ORDER BY created_at DESC LIMIT 200").fetchall()
    connection.close()
    items = "".join(f"<tr><td>{html.escape(row['id'])}</td><td>{html.escape(row['game_title'])}</td><td>{html.escape(row['device_name'])}</td><td>{row['hours']} ชม.</td><td>{row['total_baht']} บาท</td><td>{html.escape(row['payment_method'])}</td><td>{html.escape(row['status'])}</td><td>{'มีสลิป' if row['slip_path'] else '-'}</td></tr>" for row in rows)
    return f"<!doctype html><meta charset='utf-8'><title>ZoneXz Osmium box admin</title><style>body{{font-family:system-ui;margin:30px;background:#101827;color:#eef}}table{{width:100%;border-collapse:collapse}}td,th{{padding:10px;border-bottom:1px solid #334}}th{{text-align:left;color:#ffb347}}</style><h1>ZoneXz Osmium box admin</h1><p>ผู้ดูแล: {html.escape(ADMIN_EMAIL or '-')}</p><table><tr><th>Order</th><th>เกม</th><th>เครื่อง</th><th>เวลา</th><th>ยอด</th><th>ช่องทาง</th><th>สถานะ</th><th>สลิป</th></tr>{items}</table>"
