#!/usr/bin/env python3
"""Adds signer data (alg, key, certificate chain) to a manifest definition.

Usage: with_signer.py <manifest.json> <signer-chain.pem> <signer.key> <output.json>
Paths are made absolute, so the resulting file can live in any directory.
"""
import json
import os
import sys

src, chain, key, dst = sys.argv[1:5]

with open(src, encoding="utf-8") as f:
    manifest = json.load(f)

manifest["alg"] = "es256"
manifest["sign_cert"] = os.path.abspath(chain)
manifest["private_key"] = os.path.abspath(key)

with open(dst, "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2, ensure_ascii=False)
