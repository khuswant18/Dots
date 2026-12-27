#!/bin/bash
set -eu
cd "$(dirname "$0")"
key=Bluetooth-Island/Views/LocalKey.swift
umask 077
if [ ! -f "$key" ]; then
  secret=$(openssl rand -hex 32)
  printf 'let localKey = "%s"\n' "$secret" > "$key"
fi
