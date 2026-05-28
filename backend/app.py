import json
import hashlib
import secrets
from datetime import datetime
from typing import Optional, Dict
from fastapi import FastAPI, Request, HTTPException, Depends, Header
from fastapi.responses import JSONResponse
import aiohttp
import asyncio
import uuid
import time

app = FastAPI(title="Shipping Credentials System API - Decentralized")

# ACA-Py API
ACA_PY_URL = "http://localhost:8021"

# بيانات Issuer الثابتة (لا تتغير)
ISSUER_DATA = {
    "did": "TrK8P4QuEn1j2eSR2dV8wt",
    "verkey": "Fdnij7RzDbiHKwmrDLULDnK9DTCrGj9pphEwMDtDXDH5",
    "schema_id": "TrK8P4QuEn1j2eSR2dV8wt:2:shipping-schema-final:1.0",
    "cred_def_id": "TrK8P4QuEn1j2eSR2dV8wt:3:CL:3184175:shipping-cred-def-final",
    "wallet_id": "a03ec5dc-c245-432d-8c98-fee08626b9e9",
    "wallet_name": "final-issuer-wallet",
    "wallet_key": "final-issuer-key",
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ3YWxsZXRfaWQiOiJhMDNlYzVkYy1jMjQ1LTQzMmQtOGM5OC1mZWUwODYyNmI5ZTkiLCJpYXQiOjE3NzkzMDM1NjJ9.5CKPvmIMenWiBRrek9ScO7liswrIpQZjdOAj0NnCXBU"
}

# ============================================================
# دوال مساعدة
# ============================================================
def generate_did(prefix="did:example"):
    random_suffix = secrets.token_hex(16)
    return f"{prefix}:{random_suffix}"

def generate_identity_hash(national_id: str) -> str:
    return hashlib.sha256(national_id.encode()).hexdigest()

async def create_sub_wallet(wallet_name: str, wallet_key: str, label: str):
    async with aiohttp.ClientSession() as session:
        async with session.post(
            f"{ACA_PY_URL}/multitenancy/wallet",
            json={
                "wallet_name": wallet_name,
                "wallet_key": wallet_key,
                "wallet_type": "askar",
                "key_management_mode": "managed",
                "label": label
            }
        ) as resp:
            return await resp.json()

# ============================================================
# API Endpoints - تسجيل المستخدمين (بدون تخزين في قاعدة بيانات)
# ============================================================

@app.post("/api/auth/register/holder")
async def api_register_holder(request: Request):
    """تسجيل Holder جديد - يخزن البيانات على الهاتف فقط"""
    data = await request.json()
    
    did = generate_did("did:holder")
    name = data.get("name")
    address = data.get("address")
    national_id = data.get("national_id")
    
    identity_hash = generate_identity_hash(national_id)
    
    wallet_name = f"holder-wallet-{did[-8:]}"
    wallet_key = f"holder-key-{did[-8:]}"
    
    wallet_data = await create_sub_wallet(wallet_name, wallet_key, f"Holder {name}")
    
    if "wallet_id" not in wallet_data:
        return JSONResponse(
            status_code=400,
            content={"status": "error", "message": "فشل إنشاء المحفظة"}
        )
    
    # لا نخزن أي شيء في قاعدة بيانات الخادم
    # كل البيانات تعاد إلى الهاتف لتخزينها محلياً
    return {
        "status": "success",
        "message": "تم تسجيل Holder بنجاح",
        "data": {
            "did": did,
            "name": name,
            "address": address,
            "identity_hash": identity_hash,
            "wallet_id": wallet_data["wallet_id"],
            "wallet_token": wallet_data["token"],
            "wallet_name": wallet_name,
            "wallet_key": wallet_key
        }
    }


@app.post("/api/auth/register/verifier")
async def api_register_verifier(request: Request):
    """تسجيل Verifier جديد - يخزن البيانات على الهاتف فقط"""
    data = await request.json()
    
    did = generate_did("did:verifier")
    name = data.get("name")
    address = data.get("address")
    national_id = data.get("national_id")
    
    wallet_name = f"verifier-wallet-{did[-8:]}"
    wallet_key = f"verifier-key-{did[-8:]}"
    
    wallet_data = await create_sub_wallet(wallet_name, wallet_key, f"Verifier {name}")
    
    if "wallet_id" not in wallet_data:
        return JSONResponse(
            status_code=400,
            content={"status": "error", "message": "فشل إنشاء المحفظة"}
        )
    
    identity_hash = generate_identity_hash(national_id)
    
    return {
        "status": "success",
        "message": "تم تسجيل Verifier بنجاح",
        "data": {
            "did": did,
            "name": name,
            "address": address,
            "identity_hash": identity_hash,
            "wallet_id": wallet_data["wallet_id"],
            "wallet_token": wallet_data["token"],
            "wallet_name": wallet_name,
            "wallet_key": wallet_key
        }
    }


@app.post("/api/auth/login")
async def api_login(request: Request):
    """التحقق من DID (بدون تخزين جلسات)"""
    data = await request.json()
    did = data.get("did")
    role = data.get("role")
    
    if role == "issuer":
        if did == ISSUER_DATA["did"]:
            return {
                "status": "success",
                "role": "issuer",
                "message": "تم تسجيل الدخول بنجاح",
                "issuer_data": ISSUER_DATA
            }
        else:
            return JSONResponse(
                status_code=401,
                content={"status": "error", "message": "DID غير صحيح"}
            )
    
    elif role == "holder" or role == "verifier":
        # لا نخزن أي شيء في الخادم
        # الهاتف سيتحقق من DID المخزن محلياً
        return {
            "status": "success",
            "role": role,
            "message": "DID صالح (سيتم التحقق من الهاتف محلياً)"
        }
    
    return JSONResponse(
        status_code=400,
        content={"status": "error", "message": "دور غير معروف"}
    )


# ============================================================
# API Endpoints - Holder
# ============================================================

@app.post("/api/holder/accept-invitation")
async def api_holder_accept_invitation(request: Request):
    """قبول دعوة Issuer وإنشاء اتصال"""
    data = await request.json()
    holder_token = data.get("holder_token")
    holder_did = data.get("holder_did")
    
    async with aiohttp.ClientSession() as session:
        # Issuer ينشئ Invitation
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/create-invitation",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"},
            json={"handshake_protocols": ["https://didcomm.org/didexchange/1.0"], "services": ["did:example:123"]}
        ) as resp:
            invite = await resp.json()
            invi_msg_id = invite["invi_msg_id"]
            recipient_keys = invite["invitation"]["services"][0]["recipientKeys"]
        
        # Holder يستقبل الدعوة
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/receive-invitation",
            headers={"Authorization": f"Bearer {holder_token}"},
            json={
                "@type": "https://didcomm.org/out-of-band/1.1/invitation",
                "@id": invi_msg_id,
                "label": "Issuer",
                "handshake_protocols": ["https://didcomm.org/didexchange/1.0"],
                "services": [{
                    "id": "#inline",
                    "type": "did-communication",
                    "recipientKeys": recipient_keys,
                    "serviceEndpoint": "http://localhost:8020"
                }]
            }
        ) as resp:
            receive = await resp.json()
            holder_conn_id = receive.get("connection_id")
        
        if holder_conn_id:
            await session.post(
                f"{ACA_PY_URL}/didexchange/{holder_conn_id}/accept-invitation",
                headers={"Authorization": f"Bearer {holder_token}"}
            )
        
        await asyncio.sleep(2)
        
        # الحصول على connection_id من Issuer
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
        ) as resp:
            conns = await resp.json()
            issuer_conn_id = None
            for conn in conns.get("results", []):
                if conn.get("invitation_msg_id") == invi_msg_id:
                    issuer_conn_id = conn["connection_id"]
                    await session.post(
                        f"{ACA_PY_URL}/didexchange/{issuer_conn_id}/accept-request",
                        headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
                    )
                    break
        
        await asyncio.sleep(2)
        
        return {
            "status": "success",
            "message": "تم قبول الدعوة والاتصال مع Issuer",
            "has_connection": True
        }


@app.post("/api/holder/credentials")
async def api_get_holder_credentials(request: Request):
    """الحصول على شهادات Holder من محفظته"""
    data = await request.json()
    holder_token = data.get("holder_token")
    
    async with aiohttp.ClientSession() as session:
        async with session.get(
            f"{ACA_PY_URL}/credentials",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                creds_data = await resp.json()
                return {
                    "status": "success",
                    "credentials": creds_data.get("results", [])
                }
            else:
                return JSONResponse(
                    status_code=resp.status,
                    content={"status": "error", "message": "فشل الحصول على الشهادات"}
                )


@app.post("/api/holder/verification-requests")
async def api_get_verification_requests(request: Request):
    """الحصول على طلبات التحقق لـ Holder"""
    data = await request.json()
    holder_did = data.get("holder_did")
    
    # في النظام اللامركزي، طلبات التحقق تُخزن على جهاز Holder
    # هذا الـ endpoint يمكنه استرجاعها من ACA-Py إذا كانت مخزنة هناك
    # حالياً نعيد قائمة فارغة (سيتم إدارة الطلبات محلياً)
    
    return {
        "status": "success",
        "requests": []
    }




@app.post("/api/holder/respond-verification")
async def api_respond_verification(request: Request):
    """Holder يقبل أو يرفض طلب التحقق"""
    data = await request.json()
    request_id = data.get("request_id")
    response = data.get("response")
    holder_token = data.get("holder_token")
    holder_did = data.get("holder_did")
    shipping_name = data.get("shipping_name")
    identity_hash = data.get("identity_hash")
    
    if response == "reject":
        return {
            "status": "success",
            "accepted": False,
            "message": "تم رفض طلب التحقق"
        }
    
    async with aiohttp.ClientSession() as session:
        # 1. الحصول على طلب الإثبات باستخدام thread_id من التخزين المحلي
        # لهذا نحتاج إلى تمرير thread_id من التطبيق
        
        # 2. بدلاً من ذلك، نحصل على أحدث طلب إثبات
        async with session.get(
            f"{ACA_PY_URL}/present-proof-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            records = await resp.json()
            pres_ex_id = None
            thread_id = None
            for rec in records.get("results", []):
                if rec.get("state") == "request-received":
                    pres_ex_id = rec.get("pres_ex_id")
                    thread_id = rec.get("thread_id")
                    break
        
        if not pres_ex_id:
            return {
                "status": "error",
                "message": "لم يتم العثور على طلب إثبات"
            }
        
        # 3. الحصول على الشهادة
        async with session.get(
            f"{ACA_PY_URL}/credentials",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            creds_data = await resp.json()
            cred_id_in_wallet = None
            for cred in creds_data.get("results", []):
                attrs = cred.get("attrs", {})
                if attrs.get("shipping_name") == shipping_name:
                    cred_id_in_wallet = cred.get("referent")
                    break
        
        if not cred_id_in_wallet:
            return {
                "status": "error",
                "message": "الشهادة غير موجودة في المحفظة"
            }
        
        # 4. إرسال الإثبات
        async with session.post(
            f"{ACA_PY_URL}/present-proof-2.0/records/{pres_ex_id}/send-presentation",
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {holder_token}"
            },
            json={
                "indy": {
                    "requested_attributes": {
                        "attr_shipping_name": {
                            "cred_id": cred_id_in_wallet,
                            "revealed": True
                        }
                    },
                    "requested_predicates": {},
                    "self_attested_attributes": {}
                }
            }
        ) as resp:
            if resp.status != 200:
                error_text = await resp.text()
                return {
                    "status": "error",
                    "message": f"فشل إرسال الإثبات: {error_text}"
                }
            result = await resp.json()
    
    # إعادة thread_id و pres_ex_id
    proof_payload = {
        "request_id": request_id,
        "holder_did": holder_did,
        "shipping_name": shipping_name,
        "identity_hash": identity_hash,
        "pres_ex_id": pres_ex_id,
        "thread_id": thread_id
    }
    
    return {
        "status": "success",
        "accepted": True,
        "message": "✅ تم قبول الطلب وإنشاء ZKP",
        "proof": json.dumps(proof_payload),
        "pres_ex_id": pres_ex_id,
        "thread_id": thread_id
    }
    
    

@app.post("/api/holder/presentation-records")
async def api_get_presentation_records(request: Request):
    """الحصول على طلبات الإثبات لـ Holder"""
    data = await request.json()
    holder_token = data.get("holder_token")
    
    async with aiohttp.ClientSession() as session:
        async with session.get(
            f"{ACA_PY_URL}/present-proof-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                records = await resp.json()
                return {
                    "status": "success",
                    "records": records.get("results", [])
                }
            else:
                return {
                    "status": "error",
                    "message": f"فشل الحصول على السجلات: {resp.status}"
                }
                
 
 
 
@app.post("/api/holder/respond-verification-with-pres-ex-id")
async def api_respond_verification_with_pres_ex_id(request: Request):
    """Holder يقبل أو يرفض طلب التحقق مع pres_ex_id محدد"""
    data = await request.json()
    request_id = data.get("request_id")
    response = data.get("response")
    holder_token = data.get("holder_token")
    holder_did = data.get("holder_did")
    shipping_name = data.get("shipping_name")
    identity_hash = data.get("identity_hash")
    pres_ex_id = data.get("pres_ex_id")
    thread_id = data.get("thread_id")
    
    print(f"📬 respond-verification: shipping_name={shipping_name}, pres_ex_id={pres_ex_id}")
    
    if response == "reject":
        return {
            "status": "success",
            "accepted": False,
            "message": "تم رفض طلب التحقق"
        }
    
    async with aiohttp.ClientSession() as session:
        # الحصول على جميع شهادات Holder
        async with session.get(
            f"{ACA_PY_URL}/credentials",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            creds_data = await resp.json()
            print(f"📜 Holder credentials: {creds_data.get('results', [])}")
            
            cred_id_in_wallet = None
            
            # 1. البحث بالضبط عن shipping_name
            for cred in creds_data.get("results", []):
                attrs = cred.get("attrs", {})
                cred_shipping = attrs.get("shipping_name", "")
                print(f"  - Checking credential: {cred_shipping} vs {shipping_name}")
                if cred_shipping == shipping_name:
                    cred_id_in_wallet = cred.get("referent")
                    print(f"✅ Found exact match: {cred_id_in_wallet}")
                    break
            
            # 2. إذا لم نجد، جرب البحث الجزئي أو خذ أول شهادة
            if not cred_id_in_wallet and creds_data.get("results"):
                # خذ أول شهادة متاحة
                cred_id_in_wallet = creds_data["results"][0].get("referent")
                print(f"⚠️ Using first credential: {cred_id_in_wallet}")
        
        if not cred_id_in_wallet:
            return {
                "status": "error",
                "message": f"الشهادة غير موجودة في المحفظة. الشحنة: {shipping_name}"
            }
        
        # إرسال الإثبات
        async with session.post(
            f"{ACA_PY_URL}/present-proof-2.0/records/{pres_ex_id}/send-presentation",
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {holder_token}"
            },
            json={
                "indy": {
                    "requested_attributes": {
                        "attr_shipping_name": {
                            "cred_id": cred_id_in_wallet,
                            "revealed": True
                        }
                    },
                    "requested_predicates": {},
                    "self_attested_attributes": {}
                }
            }
        ) as resp:
            if resp.status != 200:
                error_text = await resp.text()
                print(f"❌ Send presentation error: {error_text}")
                return {
                    "status": "error",
                    "message": f"فشل إرسال الإثبات: {error_text}"
                }
            result = await resp.json()
            print(f"✅ Presentation sent successfully")
    
    proof_payload = {
        "request_id": request_id,
        "holder_did": holder_did,
        "shipping_name": shipping_name,
        "identity_hash": identity_hash,
        "pres_ex_id": pres_ex_id,
        "thread_id": thread_id
    }
    
    return {
        "status": "success",
        "accepted": True,
        "message": "✅ تم قبول الطلب وإنشاء ZKP",
        "proof": json.dumps(proof_payload),
        "pres_ex_id": pres_ex_id,
        "thread_id": thread_id
    } 
                   
# ============================================================
# API Endpoints - Verifier
# ============================================================


@app.post("/api/verifier/credentials")
async def api_get_verifier_credentials(request: Request):
    """
    الحصول على الشحنات المخصصة للمندوب
    في النظام اللامركزي، هذه البيانات تُخزن على جهاز Verifier نفسه
    الخادم فقط يمرر الطلب إلى ACA-Py للحصول على الاتصالات النشطة
    """
    data = await request.json()
    verifier_token = data.get("verifier_token")
    verifier_did = data.get("verifier_did")
    
    async with aiohttp.ClientSession() as session:
        # الحصول على اتصالات Verifier النشطة
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {verifier_token}"}
        ) as resp:
            if resp.status == 200:
                connections = await resp.json()
                return {
                    "status": "success",
                    "connections": connections.get("results", [])
                }
            else:
                return {
                    "status": "error",
                    "message": "فشل الحصول على الاتصالات"
                }




@app.post("/api/verifier/request-verification")
async def api_request_verification(request: Request):
    """
    إرسال طلب تحقق مباشر إلى Holder عبر DIDComm
    """
    data = await request.json()
    verifier_token = data.get("verifier_token")
    verifier_did = data.get("verifier_did")
    shipping_name = data.get("shipping_name")
    holder_did = data.get("holder_did")
    holder_token = data.get("holder_token")
    
    print(f"📦 shipping_name received: '{shipping_name}'") 
    
    if not holder_token:
        return {
            "status": "error",
            "message": "لم يتم العثور على توكن Holder"
        }
    
    async with aiohttp.ClientSession() as session:
        # ============================================================
        # الخطوة 1: Verifier ينشئ Invitation
        # ============================================================
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/create-invitation",
            headers={"Authorization": f"Bearer {verifier_token}"},
            json={
                "handshake_protocols": ["https://didcomm.org/didexchange/1.0"],
                "services": ["did:example:123"],
                "goal": f"Request verification for {shipping_name}",
                "goal_code": "request-proof"
            }
        ) as resp:
            invite = await resp.json()
            invi_msg_id = invite.get("invi_msg_id")
            recipient_keys = invite.get("invitation", {}).get("services", [{}])[0].get("recipientKeys", [])
        
        print(f"✅ Invitation created: {invi_msg_id}")
        
        # ============================================================
        # الخطوة 2: Holder يستقبل الدعوة تلقائياً
        # ============================================================
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/receive-invitation",
            headers={"Authorization": f"Bearer {holder_token}"},
            json={
                "@type": "https://didcomm.org/out-of-band/1.1/invitation",
                "@id": invi_msg_id,
                "label": "Verifier",
                "handshake_protocols": ["https://didcomm.org/didexchange/1.0"],
                "services": [{
                    "id": "#inline",
                    "type": "did-communication",
                    "recipientKeys": recipient_keys,
                    "serviceEndpoint": "http://localhost:8020"
                }]
            }
        ) as resp:
            receive = await resp.json()
            holder_conn_id = receive.get("connection_id")
        
        print(f"✅ Holder received invitation: {holder_conn_id}")
        
        # ============================================================
        # الخطوة 3: Holder يقبل الدعوة تلقائياً
        # ============================================================
        if holder_conn_id:
            await session.post(
                f"{ACA_PY_URL}/didexchange/{holder_conn_id}/accept-invitation",
                headers={"Authorization": f"Bearer {holder_token}"}
            )
            print(f"✅ Holder accepted invitation")
        
        await asyncio.sleep(2)
        
        # ============================================================
        # الخطوة 4: Verifier يقبل الطلب (يكمل الاتصال)
        # ============================================================
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {verifier_token}"}
        ) as resp:
            conns = await resp.json()
            connection_id = None
            for conn in conns.get("results", []):
                if conn.get("invitation_msg_id") == invi_msg_id:
                    connection_id = conn.get("connection_id")
                    await session.post(
                        f"{ACA_PY_URL}/didexchange/{connection_id}/accept-request",
                        headers={"Authorization": f"Bearer {verifier_token}"}
                    )
                    print(f"✅ Verifier accepted request")
                    break
        
        await asyncio.sleep(2)
        
        if not connection_id:
            return {
                "status": "error",
                "message": "لا يمكن إنشاء اتصال مع Holder"
            }
        
        # ============================================================
        # الخطوة 5: التحقق من أن Holder لديه cred_ex_id لطلب الإثبات
        # ============================================================
        async with session.get(
            f"{ACA_PY_URL}/present-proof-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            records = await resp.json()
            print(f"📋 Holder present-proof records: {records}")
        
        # ============================================================
        # الخطوة 6: إرسال طلب الإثبات
        # ============================================================
        async with session.post(
            f"{ACA_PY_URL}/present-proof-2.0/send-request",
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {verifier_token}"
            },
            json={
                "connection_id": connection_id,
                "presentation_request": {
                    "indy": {
                        "name": f"Proof of Shipping: {shipping_name}",
                        "version": "1.0",
                        "requested_attributes": {
                            "attr_shipping_name": {
                                "name": "shipping_name",
                                "restrictions": [{"cred_def_id": ISSUER_DATA["cred_def_id"]}]
                            }
                        },
                        "requested_predicates": {}
                    }
                }
            }
        ) as resp:
            if resp.status != 200:
                error_text = await resp.text()
                print(f"❌ Send request error: {error_text}")
                return {
                    "status": "error",
                    "message": f"فشل إنشاء طلب الإثبات: {error_text}"
                }
            proof_request = await resp.json()
            pres_ex_id = proof_request.get("pres_ex_id")
            thread_id = proof_request.get("thread_id")
            print(f"✅ Proof request sent: pres_ex_id={pres_ex_id}")
        
        # ============================================================
        # الخطوة 7: التحقق مرة أخرى من أن Holder استلم الطلب
        # ============================================================
        await asyncio.sleep(2)
        
        async with session.get(
            f"{ACA_PY_URL}/present-proof-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            records = await resp.json()
            print(f"📋 Holder records after send: {records}")
            
            # البحث عن record مع thread_id
            holder_pres_ex_id = None
            for rec in records.get("results", []):
                if rec.get("thread_id") == thread_id:
                    holder_pres_ex_id = rec.get("pres_ex_id")
                    print(f"✅ Found holder pres_ex_id: {holder_pres_ex_id}")
                    break
    
    request_id = str(uuid.uuid4())
    
    return {
        "status": "success",
        "message": "تم إنشاء طلب التحقق",
        "data": {
            "request_id": request_id,
            "verifier_did": verifier_did,
            "holder_did": holder_did,
            "shipping_name": shipping_name,
            "pres_ex_id": pres_ex_id,
            "thread_id": thread_id,
            "connection_id": connection_id
        }
    }   
    



@app.post("/api/verifier/verify-proof")
async def api_verify_proof(request: Request):
    data = await request.json()
    proof = data.get("proof")
    verifier_token = data.get("verifier_token")
    real_holder_hash = data.get("real_holder_hash")  # ✅ الهاش الحقيقي لـ Holder من  
    
    proof_data = json.loads(proof) if isinstance(proof, str) else proof
    thread_id = proof_data.get("thread_id")
    shipping_name = proof_data.get("shipping_name", "غير معروف")
    holder_did = proof_data.get("holder_did", "غير معروف")
    proof_hash = proof_data.get("identity_hash", "")  # ✅ الهاش من الإثبات (قد يكون خطأ)
    
    print(f"🔍 Verifying proof: shipping={shipping_name}")
    print(f"🔍 Proof hash: {proof_hash[:30]}...")
    print(f"🔍 Real holder hash: {real_holder_hash[:30] if real_holder_hash else 'None'}...")
    
    if not thread_id:
        return {
            "verified": False, 
            "message": "لم يتم العثور على thread_id", 
            "shipping_name": shipping_name, 
            "holder_did": holder_did
        }
    
    async with aiohttp.ClientSession() as session:
        async with session.get(
            f"{ACA_PY_URL}/present-proof-2.0/records",
            headers={"Authorization": f"Bearer {verifier_token}"}
        ) as resp:
            records = await resp.json()
            pres_ex_id = None
            for rec in records.get("results", []):
                if rec.get("thread_id") == thread_id:
                    pres_ex_id = rec.get("pres_ex_id")
                    break
        
        if not pres_ex_id:
            return {
                "verified": False, 
                "message": "لم يتم العثور على طلب إثبات", 
                "shipping_name": shipping_name, 
                "holder_did": holder_did
            }
        
        async with session.post(
            f"{ACA_PY_URL}/present-proof-2.0/records/{pres_ex_id}/verify-presentation",
            headers={"Authorization": f"Bearer {verifier_token}"}
        ) as resp:
            if resp.status != 200:
                error_text = await resp.text()
                return {
                    "verified": False, 
                    "message": f"فشل التحقق: {error_text}", 
                    "shipping_name": shipping_name, 
                    "holder_did": holder_did
                }
            
            result = await resp.json()
            acapy_verified = result.get("verified") == "true"
            
            # ✅ التحقق من تطابق الهاش مع الهاش الحقيقي
            is_hash_valid = False
            if real_holder_hash and proof_hash:
                is_hash_valid = (proof_hash == real_holder_hash)
                print(f"🔍 Hash comparison: {is_hash_valid}")
            
            # ✅ النتيجة النهائية: يجب أن يكون الإثبات صحيحاً والهاش متطابقاً
            if acapy_verified and is_hash_valid:
                verified = True
                message = "✅ تم التحقق بنجاح! العميل يستحق الشحنة"
            elif acapy_verified and not is_hash_valid:
                verified = False
                message = "❌ فشل التحقق: هاش الهوية غير صحيح (لا يطابق هوية Holder)"
            else:
                verified = False
                message = "❌ فشل التحقق: الإثبات غير صالح"
            
            print(f"🔍 Final verification: {verified}")
            
            return {
                "verified": verified,
                "message": message,
                "shipping_name": shipping_name,
                "holder_did": holder_did,
                "timestamp": datetime.utcnow().isoformat()
            }
            
                    

@app.post("/api/verifier/verification-logs")
async def api_get_verification_logs(request: Request):
    """
    الحصول على سجل التحقق
    في النظام اللامركزي، السجل يُخزن على جهاز Verifier
    """
    data = await request.json()
    verifier_did = data.get("verifier_did")
    
    # لا نخزن أي شيء على الخادم
    # التطبيق يدير السجل محلياً
    return {
        "status": "success",
        "logs": []
    }


# دالة مساعدة للحصول على التوكن من DID (بدون تخزين)
async def get_token_from_did(did: str) -> str:
    """هذه الدالة تحتاج إلى تطبيق على التطبيق نفسه"""
    # في النظام اللامركزي، التوكن يُخزن على الجهاز
    # هذه الدالة يجب أن تُستدعى من التطبيق مباشرة
    return None


@app.post("/api/verifier/add-shipment")
async def api_add_shipment_to_verifier(request: Request):
    """
    إضافة شحنة جديدة إلى قائمة Verifier
    هذا الـ endpoint يُستدعى من Issuer عند إصدار شهادة جديدة
    """
    data = await request.json()
    verifier_did = data.get("verifier_did")
    holder_did = data.get("holder_did")
    shipping_name = data.get("shipping_name")
    shipping_type = data.get("shipping_type")
    holder_identity_hash = data.get("holder_identity_hash")
    
    # لا نخزن أي شيء على الخادم
    # نعيد البيانات إلى التطبيق ليخزنها محلياً
    return {
        "status": "success",
        "message": "تم إضافة الشحنة إلى Verifier",
        "shipment": {
            "holder_did": holder_did,
            "shipping_name": shipping_name,
            "shipping_type": shipping_type,
            "holder_identity_hash": holder_identity_hash,
            "status": "pending",
            "created_at": datetime.utcnow().isoformat()
        }
    }
    
    
# ============================================================
# API Endpoints - Issuer
# ============================================================

@app.post("/api/issuer/credentials")
async def api_get_issuer_credentials(request: Request):
    """الحصول على بيانات Issuer"""
    return {
        "status": "success",
        "issuer_data": ISSUER_DATA
    }


@app.post("/api/issuer/holders")
async def api_get_holders(request: Request):
    """الحصول على قائمة Holders (لإصدار الشهادة)"""
    # في النظام اللامركزي، Issuer يحتاج إلى معرفة Holders من خلال طرق أخرى
    # هذا الـ endpoint يمكنه إرجاع Holders المسجلين في ACA-Py
    
    async with aiohttp.ClientSession() as session:
        async with session.get(
            f"{ACA_PY_URL}/multitenancy/wallets",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
        ) as resp:
            if resp.status == 200:
                wallets = await resp.json()
                holders = []
                for wallet in wallets.get("results", []):
                    if wallet.get("settings", {}).get("default_label", "").startswith("Holder"):
                        holders.append({
                            "wallet_id": wallet.get("wallet_id"),
                            "name": wallet.get("settings", {}).get("default_label", ""),
                            "wallet_token": "مطلوب من Holder تقديمه"
                        })
                return {
                    "status": "success",
                    "holders": holders
                }
    
    return {
        "status": "success",
        "holders": []
    }


@app.post("/api/issuer/issue")
async def api_issue_credential(request: Request):
    data = await request.json()
    print(f"📦 Received issue request: {data}")  
    holder_token = data.get("holder_token")
    holder_did = data.get("holder_did")
    holder_identity_hash = data.get("holder_identity_hash")  # الهاش الحقيقي لـ Holder
    verifier_did = data.get("verifier_did")
    shipping_name = data.get("shipping_name")
    shipping_type = data.get("shipping_type")
    issuer_identity_hash = data.get("issuer_identity_hash")  # الهاش الذي أدخله Issuer (قد يكون خطأ)

    #  استخدم الهاش الذي أدخله Issuer إذا كان موجوداً، وإلا استخدم الهاش الحقيقي
    final_identity_hash = issuer_identity_hash if issuer_identity_hash else holder_identity_hash
    
    print(f"📦 Issuing credential: shipping={shipping_name}")
    print(f"📦 Holder real hash: {holder_identity_hash[:20] if holder_identity_hash else 'None'}...")
    print(f"📦 Issuer entered hash: {issuer_identity_hash[:20] if issuer_identity_hash else 'None'}...")
    print(f"📦 Final hash used: {final_identity_hash[:20] if final_identity_hash else 'None'}...")
    
    async with aiohttp.ClientSession() as session:
        # تنظيف الاتصالات القديمة
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                for conn in (await resp.json()).get("results", []):
                    try:
                        await session.post(
                            f"{ACA_PY_URL}/didexchange/{conn['connection_id']}/reject",
                            headers={"Authorization": f"Bearer {holder_token}"},
                            json={"reason": "Reset"}
                        )
                    except:
                        pass
        
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
        ) as resp:
            if resp.status == 200:
                for conn in (await resp.json()).get("results", []):
                    try:
                        await session.post(
                            f"{ACA_PY_URL}/didexchange/{conn['connection_id']}/reject",
                            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"},
                            json={"reason": "Reset"}
                        )
                    except:
                        pass
        
        await asyncio.sleep(2)
        
        # إنشاء دعوة جديدة
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/create-invitation",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"},
            json={"handshake_protocols": ["https://didcomm.org/didexchange/1.0"], "services": ["did:example:123"]}
        ) as resp:
            invite = await resp.json()
            invi_msg_id = invite["invi_msg_id"]
            recipient_keys = invite["invitation"]["services"][0]["recipientKeys"]
        
        # Holder يستقبل الدعوة
        async with session.post(
            f"{ACA_PY_URL}/out-of-band/receive-invitation",
            headers={"Authorization": f"Bearer {holder_token}"},
            json={
                "@type": "https://didcomm.org/out-of-band/1.1/invitation",
                "@id": invi_msg_id,
                "label": "Issuer",
                "handshake_protocols": ["https://didcomm.org/didexchange/1.0"],
                "services": [{
                    "id": "#inline",
                    "type": "did-communication",
                    "recipientKeys": recipient_keys,
                    "serviceEndpoint": "http://localhost:8020"
                }]
            }
        ) as resp:
            receive = await resp.json()
            holder_conn_id = receive.get("connection_id")
        
        if holder_conn_id:
            await session.post(
                f"{ACA_PY_URL}/didexchange/{holder_conn_id}/accept-invitation",
                headers={"Authorization": f"Bearer {holder_token}"}
            )
        
        await asyncio.sleep(2)
        
        # الحصول على connection_id من Issuer
        async with session.get(
            f"{ACA_PY_URL}/connections",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
        ) as resp:
            conns = await resp.json()
            issuer_conn_id = None
            for conn in conns.get("results", []):
                if conn.get("invitation_msg_id") == invi_msg_id:
                    issuer_conn_id = conn["connection_id"]
                    await session.post(
                        f"{ACA_PY_URL}/didexchange/{issuer_conn_id}/accept-request",
                        headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"}
                    )
                    break
        
        await asyncio.sleep(2)
        
        # إصدار الشهادة
        async with session.post(
            f"{ACA_PY_URL}/issue-credential-2.0/send-offer",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"},
            json={
                "connection_id": issuer_conn_id,
                "filter": {"indy": {"cred_def_id": ISSUER_DATA["cred_def_id"]}},
                    "credential_preview": {
                        "@type": "issue-credential/2.0/credential-preview",
                        "attributes": [
                            {"name": "shipping_name", "value": shipping_name},
                            {"name": "shipping_type", "value": shipping_type},
                            {"name": "identity_hash", "value": final_identity_hash}  # ✅ هذا هو المهم
                        ]
                    }
            }
        ) as resp:
            if resp.status != 200:
                raise HTTPException(status_code=400, detail=f"Send offer failed: {await resp.text()}")
            result = await resp.json()
            cred_ex_id = result.get("cred_ex_id")
            thread_id = result.get("thread_id")
        
        await asyncio.sleep(3)
        
        # Holder يرسل Request
        async with session.get(
            f"{ACA_PY_URL}/issue-credential-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                records = await resp.json()
                holder_cred_ex_id = None
                for rec in records.get("results", []):
                    cred_record = rec.get("cred_ex_record", rec)
                    if cred_record.get("thread_id") == thread_id:
                        holder_cred_ex_id = cred_record.get("cred_ex_id")
                        break
                
                if holder_cred_ex_id:
                    await session.post(
                        f"{ACA_PY_URL}/issue-credential-2.0/records/{holder_cred_ex_id}/send-request",
                        headers={"Authorization": f"Bearer {holder_token}"}
                    )
        
        await asyncio.sleep(3)
        
        # Issuer يصدر Issue
        async with session.post(
            f"{ACA_PY_URL}/issue-credential-2.0/records/{cred_ex_id}/issue",
            headers={"Authorization": f"Bearer {ISSUER_DATA['token']}"},
            json={}
        ) as resp:
            if resp.status != 200:
                print(f"⚠️ Issue error: {await resp.text()}")
        
        await asyncio.sleep(3)
        
        # Holder يخزن Store
        async with session.get(
            f"{ACA_PY_URL}/issue-credential-2.0/records",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                records = await resp.json()
                for rec in records.get("results", []):
                    cred_record = rec.get("cred_ex_record", rec)
                    if cred_record.get("thread_id") == thread_id:
                        holder_cred_ex_id = cred_record.get("cred_ex_id")
                        await session.post(
                            f"{ACA_PY_URL}/issue-credential-2.0/records/{holder_cred_ex_id}/store",
                            headers={"Authorization": f"Bearer {holder_token}"},
                            json={}
                        )
                        break
        
        # الحصول على credential_id
        await asyncio.sleep(3)
        
        cred_referent = None
        async with session.get(
            f"{ACA_PY_URL}/credentials",
            headers={"Authorization": f"Bearer {holder_token}"}
        ) as resp:
            if resp.status == 200:
                creds_data = await resp.json()
                for cred in creds_data.get("results", []):
                    attrs = cred.get("attrs", {})
                    if attrs.get("shipping_name") == shipping_name:
                        cred_referent = cred.get("referent")
                        break
        
        if not cred_referent:
            cred_referent = cred_ex_id
    
    # ✅ إرسال إشعار إلى Verifier (دون تخزين على الخادم)
    shipment_data = {
        "holder_did": holder_did,
        "shipping_name": shipping_name,
        "shipping_type": shipping_type,
        "holder_identity_hash": holder_identity_hash,
        "credential_id": cred_referent,
        "status": "pending",
        "created_at": datetime.utcnow().isoformat()
    }
    
    # محاولة إرسال إشعار إلى Verifier (اختياري)
    # في النظام اللامركزي، التطبيق يدير هذا بنفسه
    
    return {
        "status": "success",
        "message": "تم إصدار الشهادة بنجاح",
        "credential_id": cred_referent,
        "cred_ex_id": cred_ex_id,
        "shipping_name": shipping_name,
        "shipping_type": shipping_type,
        "identity_hash_used": final_identity_hash,
        "original_holder_hash": holder_identity_hash,
        "shipment": shipment_data  #  إضافة بيانات الشحنة للرد
    }
    

# ============================================================
# تشغيل الخادم
# ============================================================
if __name__ == "__main__":
    print("="*60)
    print("🚀 Shipping Credentials System API - Decentralized")
    print("="*60)
    print("📱 Base URL: http://localhost:8000")
    print("📋 API Endpoints:")
    print("   POST /api/auth/register/holder - تسجيل Holder")
    print("   POST /api/auth/register/verifier - تسجيل Verifier")
    print("   POST /api/auth/login - تسجيل الدخول")
    print("   POST /api/holder/accept-invitation - قبول دعوة Issuer")
    print("   POST /api/holder/credentials - عرض الشهادات")
    print("   POST /api/holder/respond-verification - الرد على طلب التحقق")
    print("   POST /api/verifier/request-verification - طلب تحقق")
    print("   POST /api/verifier/verify-proof - التحقق من ZKP")
    print("   POST /api/issuer/issue - إصدار شهادة")
    print("="*60)
    
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
    
    
    
