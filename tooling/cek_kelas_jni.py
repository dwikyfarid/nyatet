#!/usr/bin/env python3
"""Pastikan kelas Java yang dicari pustaka native OCR masih ada di APK.

R8 hanya jalan di build rilis dan bisa mengganti nama kelas yang dicari lewat
JNI. Akibatnya app mati saat membaca nota, padahal build debug baik-baik saja.

Pakai: python3 tooling/cek_kelas_jni.py app-release.apk [apk lain ...]
"""
import re
import struct
import sys
import zipfile

LIBS = {
    "lib/arm64-v8a/libonnxruntime4j_jni.so": rb"ai/onnxruntime/[A-Za-z0-9_$]+",
    "lib/arm64-v8a/libopencv_java4.so": rb"org/opencv/[a-z0-9_]+/[A-Za-z0-9_$]+",
}


def _uleb128(buf, pos):
    value = shift = 0
    while True:
        byte = buf[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, pos
        shift += 7


def defined_classes(dex):
    """Nama kelas (a/b/C) yang didefinisikan di satu berkas .dex."""
    strings_off, = struct.unpack_from("<I", dex, 60)
    types_off, = struct.unpack_from("<I", dex, 68)
    count, defs_off = struct.unpack_from("<2I", dex, 96)
    for i in range(count):
        type_idx, = struct.unpack_from("<I", dex, defs_off + 32 * i)
        string_idx, = struct.unpack_from("<I", dex, types_off + 4 * type_idx)
        data_off, = struct.unpack_from("<I", dex, strings_off + 4 * string_idx)
        _, start = _uleb128(dex, data_off)
        descriptor = dex[start:dex.index(0, start)].decode("utf-8", "replace")
        yield descriptor[1:-1]


def check(path):
    with zipfile.ZipFile(path) as apk:
        classes = set()
        for name in apk.namelist():
            if re.fullmatch(r"classes\d*\.dex", name):
                classes.update(defined_classes(apk.read(name)))
        ok = True
        for lib, pattern in LIBS.items():
            needed = {m.decode() for m in re.findall(pattern, apk.read(lib))}
            if not needed:
                print(f"::error::{path}: tidak ada nama kelas di {lib}; perbarui pola di skrip ini.")
                ok = False
            missing = sorted(needed - classes)
            if missing:
                print(f"::error::{path}: {lib} mencari kelas yang hilang: {', '.join(missing)}")
                ok = False
            else:
                print(f"{path}: {lib}: {len(needed)} kelas ada")
    return ok


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sys.exit(0 if all([check(p) for p in sys.argv[1:]]) else 1)
