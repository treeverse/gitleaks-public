#!/usr/bin/env python3
import json
import os
import sys

RE2_SPECIAL = set(r"\.+*?()|[]{}^$")


def re2_escape(s):
    return "".join("\\" + c if c in RE2_SPECIAL else c for c in s)


names = [
    line.strip()
    for line in os.environ.get("CUSTOMER_NAMES", "").splitlines()
    if line.strip() and not line.strip().startswith("#")
]
if not names:
    sys.exit("CUSTOMER_NAMES is empty or missing")

def phrase(name):
    return r"[\s_-]+".join(re2_escape(w) for w in name.split())


EDGE = r"[^0-9A-Za-z]"
alts = "|".join(phrase(n) for n in names)
pattern = rf"(?im)(?:^|{EDGE})({alts})(?:{EDGE}|$)"
print('[[rules]]\nid = "customer-name"\ndescription = "Customer name"')
print("regex = " + json.dumps(pattern))
print("secretGroup = 1")
