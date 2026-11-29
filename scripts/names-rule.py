#!/usr/bin/env python3
"""Print a gitleaks rule matching the names in $CUSTOMER_NAMES.

Names come from a secret, one per line; '#' lines and blanks are ignored.
Never prints the names anywhere except into the generated rule.
"""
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
    # Words joined by any whitespace, "-" or "_": "acme  corp", "acme-corp".
    return r"[\s_-]+".join(re2_escape(w) for w in name.split())


# Whole words, case-insensitive; "-" and "_" are separators, so "acme-prod" alerts.
EDGE = r"[^0-9A-Za-z]"
alts = "|".join(phrase(n) for n in names)
pattern = rf"(?im)(?:^|{EDGE})({alts})(?:{EDGE}|$)"
print('[[rules]]\nid = "customer-name"\ndescription = "Customer name"')
print("regex = " + json.dumps(pattern))
# Secret is the name itself, without the surrounding chars.
print("secretGroup = 1")
