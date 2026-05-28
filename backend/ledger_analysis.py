import re
from datetime import datetime

LOG_FILE = "acapy.log"

TIME_FORMAT = "%Y-%m-%d %H:%M:%S,%f"

with open(LOG_FILE, "r", encoding="utf-8", errors="ignore") as f:
    lines = f.readlines()

did_time = None
schema_time = None
cred_time = None
proof_times = []

did_start = None
did_end = None

send_time = None

for line in lines:

    # =========================================
    # DID Creation Timing
    # =========================================

    if 'POST /wallet/did/create HTTP/1.1" 200' in line:

        match = re.search(
            r'\[(.*?) \+\d+\]',
            line
        )

        if match:

            did_start = datetime.strptime(
                match.group(1),
                "%d/%b/%Y:%H:%M:%S"
            )

    if 'set as public DID' in line:

        match = re.search(
            r'(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),',
            line
        )

        if match:

            did_end = datetime.strptime(
                match.group(1),
                "%Y-%m-%d %H:%M:%S"
            )

    if did_start and did_end:

        did_time = abs(
            (did_end - did_start).total_seconds()
        )

    # =========================================
    # Schema Timing
    # =========================================

    if 'POST /schemas HTTP/1.1' in line:

        match = re.search(
            r'(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),(\d+).*?\[(.*?)\]',
            line
        )

        if match:

            log_time = datetime.strptime(
                match.group(1) + "," + match.group(2)[:3],
                TIME_FORMAT
            )

            request_time = datetime.strptime(
                match.group(3).split(" +")[0],
                "%d/%b/%Y:%H:%M:%S"
            )

            schema_time = abs(
                (log_time - request_time).total_seconds()
            )

    # =========================================
    # Credential Definition Timing
    # =========================================

    if 'POST /credential-definitions HTTP/1.1' in line:

        match = re.search(
            r'(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),(\d+).*?\[(.*?)\]',
            line
        )

        if match:

            log_time = datetime.strptime(
                match.group(1) + "," + match.group(2)[:3],
                TIME_FORMAT
            )

            request_time = datetime.strptime(
                match.group(3).split(" +")[0],
                "%d/%b/%Y:%H:%M:%S"
            )

            cred_time = abs(
                (log_time - request_time).total_seconds()
            )

    # =========================================
    # Proof Verification Timing
    # =========================================

    if 'send-presentation HTTP/1.1' in line:

        send_match = re.search(
            r'(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),(\d+)',
            line
        )

        if send_match:

            send_time = datetime.strptime(
                send_match.group(1) + "," + send_match.group(2)[:3],
                TIME_FORMAT
            )

    if 'verify-presentation HTTP/1.1' in line:

        verify_match = re.search(
            r'(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),(\d+)',
            line
        )

        if verify_match and send_time:

            verify_time = datetime.strptime(
                verify_match.group(1) + "," + verify_match.group(2)[:3],
                TIME_FORMAT
            )

            proof_time = abs(
                (verify_time - send_time).total_seconds()
            )

            proof_times.append(proof_time)

# =========================================
# PRINT RESULTS
# =========================================

print("\n========== SSI LEDGER TIMING RESULTS ==========\n")

# DID
print("[1] DID Registration Time:")

if did_time:
    print(f"    {did_time:.3f} seconds\n")
else:
    print("    DID timing not found\n")

# Schema
print("[2] Schema Registration Time:")

if schema_time:
    print(f"    {schema_time:.3f} seconds\n")
else:
    print("    Schema timing not found\n")

# Cred Def
print("[3] Credential Definition Registration Time:")

if cred_time:
    print(f"    {cred_time:.3f} seconds\n")
else:
    print("    Credential Definition timing not found\n")

# Proofs
print("[4] Individual Proof Verification Times:")

if proof_times:

    for i, t in enumerate(proof_times, 1):

        print(f"    Proof #{i}: {t:.3f} seconds")

    avg = sum(proof_times) / len(proof_times)

    print("\n[5] Average Proof Verification Time:")
    print(f"    {avg:.3f} seconds\n")

else:

    avg = 0
    print("    No proof timings found\n")

# Total
total = (
    (did_time or 0)
    + (schema_time or 0)
    + (cred_time or 0)
    + avg
)

print("[6] Total SSI + Ledger Processing Time:")
print(f"    {total:.3f} seconds")