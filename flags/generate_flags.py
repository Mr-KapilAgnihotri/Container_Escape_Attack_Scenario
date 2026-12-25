#!/usr/bin/env python3
"""
Flags generator and verifier for the SUASecLab scenario, it uses HMAC-SHA256(secret, "<matrikel>:<stage>")
Keep the secret key on the host only and never copy it into student's VM.
"""

import argparse
import hashlib
import hmac
import json
import os
import sys

STAGES = ("stage1", "stage2", "stage3", "stage4", "stage5")


def load_secret(filepath):
    with open(filepath, "rb") as f:
        data = f.read().strip()
    if not data:
        sys.exit("Error: secret key file is empty")
    return data


def compute_flag(secret, matrikel, stage):
    matrikel = matrikel.strip()
    if not matrikel:
        sys.exit("Error: empty matrikel number")
    payload = f"{matrikel}:{stage}".encode("utf-8")
    return hmac.new(secret, payload, hashlib.sha256).hexdigest()[:16]


def parse_stage(raw):
    s = raw.strip().lower()
    if s in ("1", "2", "3", "4", "5"):
        return "stage" + s
    if s in STAGES:
        return s
    sys.exit(f"Invalid stage '{raw}' (use 1-5 or stage1-stage5)")


def save_secret_file(filepath, content):
    fd = os.open(filepath, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        os.chmod(filepath, 0o600)
        f.write(content)


def build_parser():
    p = argparse.ArgumentParser(description="SUASecLab flag tool (HMAC-SHA256)")
    sub = p.add_subparsers(dest="cmd", required=True)

    p_key = sub.add_parser("key", help="generate JSON answer key for a student list")
    p_key.add_argument("--students", required=True, help="text file with one matrikel per line")
    p_key.add_argument("--secret-file", required=True, help="host secret key")
    p_key.add_argument("--out", default="flags.json", help="output json file (default: flags.json)")

    p_stu = sub.add_parser("student", help="generate flags.env for a single student")
    p_stu.add_argument("--matrikel", required=True)
    p_stu.add_argument("--secret-file", required=True)
    p_stu.add_argument("--out", default="", help="write env file here instead of stdout")
    p_stu.add_argument("--flags-txt", default="", help="also write raw flag list (one per line)")

    p_ver = sub.add_parser("verify", help="check a submitted flag")
    p_ver.add_argument("--matrikel", required=True)
    p_ver.add_argument("--stage", required=True, help="1-5 or stage1-stage5")
    p_ver.add_argument("--flag", required=True)
    p_ver.add_argument("--secret-file", required=True)

    return p


def main():
    args = build_parser().parse_args()
    secret = load_secret(args.secret_file)

    if args.cmd == "key":
        students = []
        with open(args.students, encoding="utf-8") as f:
            for line in f:
                entry = line.strip()
                if entry and not entry.startswith("#"):
                    students.append(entry)

        result = {}
        for m in students:
            result[m] = {}
            for st in STAGES:
                result[m][st] = compute_flag(secret, m, st)

        save_secret_file(args.out, json.dumps(result, indent=2) + "\n")
        print(f"Done: wrote flags for {len(students)} student(s) to {args.out}")
        return

    if args.cmd == "student":
        flags = []
        env_lines = []
        for st in STAGES:
            token = compute_flag(secret, args.matrikel, st)
            flags.append(token)
            env_lines.append(f"FLAG_{st.upper()}={token}")

        env_output = "\n".join(env_lines) + "\n"
        if args.out:
            save_secret_file(args.out, env_output)
            print(f"Wrote {args.out} for {args.matrikel} (copy to /opt/scenario/flags.env)")
        else:
            sys.stdout.write(env_output)

        if args.flags_txt:
            save_secret_file(args.flags_txt, "\n".join(flags) + "\n")
            print(f"Wrote flag list to {args.flags_txt}")
        return

    if args.cmd == "verify":
        stage = parse_stage(args.stage)
        expected = compute_flag(secret, args.matrikel, stage)
        given = args.flag.strip().lower()

        if hmac.compare_digest(expected, given):
            print(f"VALID ({args.matrikel}, {stage})")
            sys.exit(0)
        else:
            print(f"INVALID ({args.matrikel}, {stage})")
            sys.exit(1)


if __name__ == "__main__":
    main()
