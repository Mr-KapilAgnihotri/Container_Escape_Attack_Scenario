#!/usr/bin/env python3
"""
flag generator and verifier

Each flag is HMAC-SHA256(secret, "<matrikel>:<stage>") ------------ 16 hex chars.
The secret file always stay on host and never touches the vm of students.

Examples:
  python3 flags/generate_flags.py key --students students.txt --secret-file flags/secret.key --out flags.json
  python3 flags/generate_flags.py student --matrikel 321152 --secret-file flags/secret.key --out deploy/flags.env --flags-txt deploy/flags.txt
  python3 flags/generate_flags.py verify --matrikel 321152 --stage 4 --flag <token> --secret-file flags/secret.key
"""

import argparse
import hashlib
import hmac
import json
import sys

STAGES = ["stage1", "stage2", "stage3", "stage4", "stage5"]


def normalize_stage(raw: str) -> str:
    value = raw.strip().lower()
    if value in {"1", "2", "3", "4", "5"}:
        return f"stage{value}"
    if value in STAGES:
        return value
    raise SystemExit(f"Invalid stage '{raw}'. Expected 1-5 or stage1-stage5.")


def make_flag(secret: bytes, matrikel: str, stage: str) -> str:
    msg = f"{matrikel.strip()}:{stage}".encode("utf-8")
    return hmac.new(secret, msg, hashlib.sha256).hexdigest()[:16]


def read_secret(path: str) -> bytes:
    with open(path, "rb") as fh:
        secret = fh.read().strip()
    if not secret:
        raise SystemExit("Secret key file is empty.")
    return secret


def cmd_key(args: argparse.Namespace) -> int:
    secret = read_secret(args.secret_file)
    with open(args.students, encoding="utf-8") as fh:
        students = [line.strip() for line in fh if line.strip() and not line.lstrip().startswith("#")]

    answer_key = {m: {s: make_flag(secret, m, s) for s in STAGES} for m in students}
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(answer_key, fh, indent=2)
        fh.write("\n")
    print(f"Wrote answer key for {len(students)} student(s) to {args.out}")
    return 0


def cmd_student(args: argparse.Namespace) -> int:
    secret = read_secret(args.secret_file)
    values = [(s, make_flag(secret, args.matrikel, s)) for s in STAGES]
    env_text = "\n".join(f"FLAG_{s.upper()}={val}" for s, val in values) + "\n"

    if args.out:
        with open(args.out, "w", encoding="utf-8") as fh:
            fh.write(env_text)
        print(f"Wrote {args.out} for matrikel {args.matrikel} (deploy to /opt/scenario/flags.env)")
    else:
        print(env_text, end="")

    if args.flags_txt:
        txt_body = "\n".join(val for _, val in values) + "\n"
        with open(args.flags_txt, "w", encoding="utf-8") as fh:
            fh.write(txt_body)
        print(f"Wrote SUASecLab flags list to {args.flags_txt}")
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    secret = read_secret(args.secret_file)
    stage = normalize_stage(args.stage)
    expected = make_flag(secret, args.matrikel, stage)
    submitted = args.flag.strip().lower()

    if hmac.compare_digest(expected, submitted):
        print(f"VALID   (matrikel={args.matrikel}, stage={stage})")
        return 0

    print(f"INVALID (matrikel={args.matrikel}, stage={stage})")
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(description="SUASecLab HMAC-SHA256 flag generator and verifier")
    sub = parser.add_subparsers(dest="mode", required=True)

    pk = sub.add_parser("key", help="Generate whole-class JSON answer key")
    pk.add_argument("--students", required=True, help="File with one matriculation number per line")
    pk.add_argument("--secret-file", required=True, help="Path to instructor secret key file")
    pk.add_argument("--out", default="flags.json", help="Output JSON path")
    pk.set_defaults(func=cmd_key)

    ps = sub.add_parser("student", help="Generate one student's launch-time flags.env")
    ps.add_argument("--matrikel", required=True, help="Student matriculation number")
    ps.add_argument("--secret-file", required=True, help="Path to instructor secret key file")
    ps.add_argument("--out", default="", help="Output flags.env path (prints to stdout if omitted)")
    ps.add_argument("--flags-txt", default="", help="Optional SUASecLab flags.txt output path")
    ps.set_defaults(func=cmd_student)

    pv = sub.add_parser("verify", help="Verify a student's submitted flag")
    pv.add_argument("--matrikel", required=True, help="Student matriculation number")
    pv.add_argument("--stage", required=True, help="Stage number (1-5 or stage1-stage5)")
    pv.add_argument("--flag", required=True, help="Submitted 16-char flag token")
    pv.add_argument("--secret-file", required=True, help="Path to instructor secret key file")
    pv.set_defaults(func=cmd_verify)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
