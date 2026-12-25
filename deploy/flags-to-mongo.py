#!/usr/bin/env python3
"""
Loads Container-Escape flags into the SUASecLab CTF MongoDB.
Schema matches github.com/SUASecLab/ethical-hacking-ctf
"""

import argparse
import hashlib
import hmac
import sys

FLAG_TYPE = "suasploitable"

STAGES = {
    "stage1": "Container Escape - Stage 1: dashboard foothold",
    "stage2": "Container Escape - Stage 2: command injection (container RCE)",
    "stage3": "Container Escape - Stage 3: container root (SUID bash)",
    "stage4": "Container Escape - Stage 4: escape via docker.sock",
    "stage5": "Container Escape - Stage 5: host root",
}


def make_token(secret, matrikel, stage):
    payload = f"{matrikel.strip()}:{stage}".encode("utf-8")
    return hmac.new(secret, payload, hashlib.sha256).hexdigest()[:16]


def parse_args():
    parser = argparse.ArgumentParser(
        description="Load Container-Escape flags into the SUASecLab CTF MongoDB."
    )
    parser.add_argument(
        "--matrikel", required=True, help="Student matriculation number"
    )
    parser.add_argument(
        "--secret-file", required=True, help="Path to instructor secret key file"
    )
    parser.add_argument(
        "--uri",
        default="mongodb://ctf:ctfpassword@localhost:27017/suaseclab",
        help="MongoDB connection URI",
    )
    parser.add_argument("--db", default="suaseclab", help="MongoDB database name")
    parser.add_argument(
        "--uuid", default="local-student", help="Student WorkAdventure UUID"
    )
    parser.add_argument(
        "--name", default="Kapil Agnihotri", help="Student display name"
    )
    parser.add_argument(
        "--email", default="k.agnihotri@stud.fh-sm.de", help="Student email"
    )
    return parser.parse_args()


def main():
    args = parse_args()

    try:
        from pymongo import MongoClient
    except ImportError:
        sys.exit("pymongo is not installed (run: pip install pymongo)")

    with open(args.secret_file, "rb") as f:
        secret = f.read().strip()
    if not secret:
        sys.exit("Error: secret key file is empty.")

    client = MongoClient(args.uri)
    db = client[args.db]

    # upsert each stage flag into the ctf collection
    tokens = {}
    flag_ids = []
    inserted = 0
    updated = 0

    for stage, desc in STAGES.items():
        token = make_token(secret, args.matrikel, stage)
        flag_id = f"{FLAG_TYPE}-{token}"
        tokens[stage] = token
        flag_ids.append(flag_id)

        res = db.ctf.update_one(
            {"flag": flag_id},
            {"$set": {"flag": flag_id, "type": FLAG_TYPE, "description": desc}},
            upsert=True,
        )
        if res.upserted_id is not None:
            inserted += 1
        elif res.modified_count:
            updated += 1

    print(f"ctf: {inserted} inserted, {updated} updated ({len(STAGES)} total)")

    # create or update the student record with all 5 flags assigned
    db.users.update_one(
        {"uuid": args.uuid},
        {
            "$set": {
                "uuid": args.uuid,
                "name": args.name,
                "email": args.email,
                "visitCardUrl": "",
                "tags": ["hacking"],
                "availableFlags": flag_ids,
            },
            "$setOnInsert": {"collectedFlags": []},
        },
        upsert=True,
    )
    print(f"users: assigned {len(flag_ids)} flags to '{args.uuid}'")

    print("\nTokens to submit in /ctf/ (type: SUASploitable):")
    for stage, token in tokens.items():
        print(f"  {stage}: {token}")


if __name__ == "__main__":
    main()
