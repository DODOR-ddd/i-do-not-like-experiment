#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
SM4 block cipher, implemented strictly per GB/T 32907-2016.

- Block size 128-bit, key size 128-bit, 32-round (generalised) Feistel structure.
- Round function (Eq.1):  F(X0,X1,X2,X3,rk) = X0 ^ T(X1 ^ X2 ^ X3 ^ rk)
- Synthesis permutation T = L . tau:
    tau : 4 parallel S-boxes (Eq.2, Table 1)
    L   : B ^ rotl(B,2) ^ rotl(B,10) ^ rotl(B,18) ^ rotl(B,24)   (Eq.3)
- Encryption (Eq.4/5): X[i+4] = F(X[i..i+3], rk[i]), i = 0..31, then reverse R.
- Decryption (7.2): same structure, round keys used in reverse order rk31..rk0.
- Key schedule (Eq.6/7/8): K[i] = MK[i] ^ FK[i]; rk[i] = K[i] ^ T'(K[i+1]^K[i+2]^K[i+3]^CK[i])
    T' uses L': B ^ rotl(B,13) ^ rotl(B,23)
"""

import struct
import sys

M32 = 0xFFFFFFFF


def rotl(x, n):
    """32-bit circular left shift by n bits."""
    x &= M32
    return ((x << n) | (x >> (32 - n))) & M32


# ----------------------------- S-box (Table 1) -----------------------------
SBOX = bytes([
    # row\col 0    1    2    3    4    5    6    7    8    9    A    B    C    D    E    F
    0xD6,0x90,0xE9,0xFE,0xCC,0xE1,0x3D,0xB7,0x16,0xB6,0x14,0xC2,0x28,0xFB,0x2C,0x05,  # 0
    0x2B,0x67,0x9A,0x76,0x2A,0xBE,0x04,0xC3,0xAA,0x44,0x13,0x26,0x49,0x86,0x06,0x99,  # 1
    0x9C,0x42,0x50,0xF4,0x91,0xEF,0x98,0x7A,0x33,0x54,0x0B,0x43,0xED,0xCF,0xAC,0x62,  # 2
    0xE4,0xB3,0x1C,0xA9,0xC9,0x08,0xE8,0x95,0x80,0xDF,0x94,0xFA,0x75,0x8F,0x3F,0xA6,  # 3
    0x47,0x07,0xA7,0xFC,0xF3,0x73,0x17,0xBA,0x83,0x59,0x3C,0x19,0xE6,0x85,0x4F,0xA8,  # 4
    0x68,0x6B,0x81,0xB2,0x71,0x64,0xDA,0x8B,0xF8,0xEB,0x0F,0x4B,0x70,0x56,0x9D,0x35,  # 5
    0x1E,0x24,0x0E,0x5E,0x63,0x58,0xD1,0xA2,0x25,0x22,0x7C,0x3B,0x01,0x21,0x78,0x87,  # 6
    0xD4,0x00,0x46,0x57,0x9F,0xD3,0x27,0x52,0x4C,0x36,0x02,0xE7,0xA0,0xC4,0xC8,0x9E,  # 7
    0xEA,0xBF,0x8A,0xD2,0x40,0xC7,0x38,0xB5,0xA3,0xF7,0xF2,0xCE,0xF9,0x61,0x15,0xA1,  # 8
    0xE0,0xAE,0x5D,0xA4,0x9B,0x34,0x1A,0x55,0xAD,0x93,0x32,0x30,0xF5,0x8C,0xB1,0xE3,  # 9
    0x1D,0xF6,0xE2,0x2E,0x82,0x66,0xCA,0x60,0xC0,0x29,0x23,0xAB,0x0D,0x53,0x4E,0x6F,  # A
    0xD5,0xDB,0x37,0x45,0xDE,0xFD,0x8E,0x2F,0x03,0xFF,0x6A,0x72,0x6D,0x6C,0x5B,0x51,  # B
    0x8D,0x1B,0xAF,0x92,0xBB,0xDD,0xBC,0x7F,0x11,0xD9,0x5C,0x41,0x1F,0x10,0x5A,0xD8,  # C
    0x0A,0xC1,0x31,0x88,0xA5,0xCD,0x7B,0xBD,0x2D,0x74,0xD0,0x12,0xB8,0xE5,0xB4,0xB0,  # D
    0x89,0x69,0x97,0x4A,0x0C,0x96,0x77,0x7E,0x65,0xB9,0xF1,0x09,0xC5,0x6E,0xC6,0x84,  # E
    0x18,0xF0,0x7D,0xEC,0x3A,0xDC,0x4D,0x20,0x79,0xEE,0x5F,0x3E,0xD7,0xCB,0x39,0x48,  # F
])

# --------------------- FK / CK (7.3 b, c) ---------------------
FK = (0xA3B1BAC6, 0x56AA3350, 0x677D9197, 0xB27022DC)

# ck[i][j] = (4i + j) * 7 mod 256  ->  CK[i] as a big-endian word
CK = tuple(
    (((4 * i + 0) * 7) & 0xFF) << 24 | (((4 * i + 1) * 7) & 0xFF) << 16 |
    (((4 * i + 2) * 7) & 0xFF) << 8  | (((4 * i + 3) * 7) & 0xFF)
    for i in range(32)
)


def tau(A):
    """Non-linear transform tau: 4 parallel S-boxes (Eq.2)."""
    return ((SBOX[(A >> 24) & 0xFF] << 24) | (SBOX[(A >> 16) & 0xFF] << 16) |
            (SBOX[(A >>  8) & 0xFF] <<  8) |  SBOX[ A         & 0xFF])


def L(B):
    """Linear transform L for data rounds (Eq.3)."""
    return B ^ rotl(B, 2) ^ rotl(B, 10) ^ rotl(B, 18) ^ rotl(B, 24)


def L_prime(B):
    """Linear transform L' for key schedule (Eq.8)."""
    return B ^ rotl(B, 13) ^ rotl(B, 23)


def T(A):
    """Synthesis permutation T = L(tau(A)) (6.2)."""
    return L(tau(A))


def T_prime(A):
    """T' = L'(tau(A)) for key expansion (7.3 a)."""
    return L_prime(tau(A))


def key_schedule(key16):
    """Expand 128-bit key into round keys rk[0..31] (Eq.6/7)."""
    MK = struct.unpack('>4I', key16)
    K = [MK[i] ^ FK[i] for i in range(4)]          # Eq.6
    rk = []
    for i in range(32):                            # Eq.7
        k = K[0] ^ T_prime(K[1] ^ K[2] ^ K[3] ^ CK[i])
        K = [K[1], K[2], K[3], k]
        rk.append(k)
    return rk


def feistel(block16, rk, trace=False):
    """Process one 16-byte block with the 32-round Feistel network (Eq.4/5)."""
    X = list(struct.unpack('>4I', block16))
    for i in range(32):
        x = X[0] ^ T(X[1] ^ X[2] ^ X[3] ^ rk[i])
        X = [X[1], X[2], X[3], x]
        if trace:
            print(f"  round {i:2d}: rk[{i}]={rk[i]:08X}  X[{i+4}]={x:08X}")
    # Reverse transform R: (Y0,Y1,Y2,Y3) = (X35,X34,X33,X32)
    return struct.pack('>4I', X[3], X[2], X[1], X[0])


class SM4:
    """SM4 with ECB mode + PKCS#7 padding for arbitrary-length messages."""

    def __init__(self, key: bytes):
        if len(key) != 16:
            raise ValueError("SM4 key must be exactly 16 bytes (128 bits)")
        self.rk_enc = key_schedule(key)
        self.rk_dec = self.rk_enc[::-1]            # 7.2: reversed round keys

    def encrypt_block(self, b: bytes) -> bytes:
        return feistel(b, self.rk_enc)

    def decrypt_block(self, b: bytes) -> bytes:
        return feistel(b, self.rk_dec)

    def encrypt(self, data: bytes) -> bytes:
        pad = 16 - len(data) % 16                  # PKCS#7
        data += bytes([pad]) * pad
        return b''.join(self.encrypt_block(data[i:i + 16])
                        for i in range(0, len(data), 16))

    def decrypt(self, data: bytes) -> bytes:
        if len(data) == 0 or len(data) % 16:
            raise ValueError("ciphertext length must be a positive multiple of 16")
        pt = b''.join(self.decrypt_block(data[i:i + 16])
                      for i in range(0, len(data), 16))
        pad = pt[-1]
        if not 1 <= pad <= 16 or pt[-pad:] != bytes([pad]) * pad:
            raise ValueError("bad PKCS#7 padding (wrong key or corrupted data?)")
        return pt[:-pad]


# ----------------------------- self-test -----------------------------
def selftest(verbose=False):
    """Verify against Appendix A of GB/T 32907-2016."""
    key = bytes.fromhex('0123456789ABCDEFFEDCBA9876543210')
    pt  = bytes.fromhex('0123456789ABCDEFFEDCBA9876543210')
    expected_ct = bytes.fromhex('681EDF34D206965E86B3E94F536E4246')

    cipher = SM4(key)
    rk = cipher.rk_enc
    ok_rk = (rk[0] == 0xF12186F9 and rk[1] == 0x41662B61 and rk[31] == 0x9124A012)
    print(f"[A.1] round keys  rk[0]={rk[0]:08X} rk[1]={rk[1]:08X} rk[31]={rk[31]:08X}"
          f"  {'OK' if ok_rk else 'FAIL'}")

    if verbose:
        print("[A.1] per-round trace (first 4 rounds + last):")
        # trace only first 4 rounds then finish silently
        X = list(struct.unpack('>4I', pt))
        for i in range(4):
            x = X[0] ^ T(X[1] ^ X[2] ^ X[3] ^ rk[i])
            print(f"  round {i:2d}: rk[{i}]={rk[i]:08X}  X[{i+4}]={x:08X}"
                  f"  (expect X[4]=27FAD345 ...)" if i == 0 else
                  f"  round {i:2d}: rk[{i}]={rk[i]:08X}  X[{i+4}]={x:08X}")
            X = [X[1], X[2], X[3], x]

    ct = cipher.encrypt_block(pt)
    ok1 = ct == expected_ct
    print(f"[A.1] ciphertext = {ct.hex().upper()}")
    print(f"[A.1] expected   = {expected_ct.hex().upper()}  {'OK' if ok1 else 'FAIL'}")

    pt_back = cipher.decrypt_block(ct)
    print(f"[A.1] decrypt(ciphertext) == plaintext: {'OK' if pt_back == pt else 'FAIL'}")
    return ok_rk and ok1 and pt_back == pt


def long_test(n=1_000_000):
    """Appendix A.2: encrypt the same block n times with a fixed key."""
    key = bytes.fromhex('0123456789ABCDEFFEDCBA9876543210')
    x   = bytes.fromhex('0123456789ABCDEFFEDCBA9876543210')
    cipher = SM4(key)
    for _ in range(n):
        x = cipher.encrypt_block(x)
    expected = bytes.fromhex('595298C7C6FD271F0402F804C33D3F66')
    ok = x == expected
    print(f"[A.2] x (after {n} encryptions) = {x.hex().upper()}")
    print(f"[A.2] expected                = {expected.hex().upper()}  {'OK' if ok else 'FAIL'}")
    return ok


# ----------------------------- demo -----------------------------
def parse_key(s):
    """Accept a 32-hex-digit key, or ASCII padded with 0x00 to 128 bits."""
    s = s.strip()
    if len(s) == 32 and all(c in '0123456789abcdefABCDEF' for c in s):
        return bytes.fromhex(s)
    raw = s.encode('utf-8')
    if len(raw) > 16:
        raise ValueError('ASCII 密钥超过 16 字节')
    return raw.ljust(16, b'\x00')


if __name__ == '__main__':
    import argparse
    ap = argparse.ArgumentParser(
        description='SM4 分组密码（GB/T 32907—2016），ECB + PKCS#7。'
                    '加密/解密两种模式：enc 加密、dec 解密（缺省 enc）。'
                    '密钥/数据可用参数给出，或在交互/管道模式下输入。')
    ap.add_argument('mode', nargs='?', default='enc',
                    choices=['enc', 'dec', 'encrypt', 'decrypt', '加密', '解密'],
                    help='enc/encrypt/加密 或 dec/decrypt/解密（缺省 enc）')
    ap.add_argument('-k', '--key', help='密钥：32 位 hex，或 ASCII（不足 16 字节补 0x00）')
    ap.add_argument('-t', '--text', help='[enc] 待加密的明文字符串')
    ap.add_argument('-c', '--ciphertext', help='[dec] 待解密的密文（hex）')
    args = ap.parse_args()
    mode = 'dec' if args.mode.startswith(('d', '解')) else 'enc'
    interactive = sys.stdin.isatty()

    # ---- key: arg > interactive input > piped line (default "Feistel") ----
    if args.key:
        key_s = args.key
    elif interactive:
        key_s = input('请输入密钥（32 位 hex 或 ASCII，回车默认 Feistel）: ').strip() or 'Feistel'
    else:                                   # piped stdin: line1 = key, line2 = data
        key_s = (sys.stdin.readline() or '').strip() or 'Feistel'
    try:
        key = parse_key(key_s)
        sm4 = SM4(key)
    except ValueError as e:
        ap.error(f'密钥无效：{e}（应为 32 位 hex，或不超过 16 字节的 ASCII/UTF-8 字符串）')

    if mode == 'enc':
        # ---- plaintext: arg > interactive input > piped line ----
        if args.text is not None:
            msg_s = args.text
        elif interactive:
            msg_s = input('请输入明文（回车默认 "Hi, this is SM4 cipher"）: ')
        else:
            msg_s = (sys.stdin.readline() or '').strip() or 'Hi, this is SM4 cipher'
        msg = (msg_s or 'Hi, this is SM4 cipher').encode('utf-8')
        ct = sm4.encrypt(msg)
        print('SM4 加密（GB/T 32907—2016），ECB + PKCS#7')
        print(f'密钥: {key.hex().upper()}')
        print(f'明文: {msg.decode("utf-8")}')
        print(f'密文: {ct.hex().upper()}')
    else:
        # ---- ciphertext: arg > interactive input > piped line ----
        if args.ciphertext:
            ct_s = args.ciphertext
        elif interactive:
            ct_s = input('请输入密文（hex）: ').strip()
        else:
            ct_s = (sys.stdin.readline() or '').strip()
        if not ct_s:
            ap.error('dec 模式需要提供密文（-c 或输入）')
        try:
            pt = sm4.decrypt(bytes.fromhex(ct_s))
            print('SM4 解密（GB/T 32907—2016），ECB + PKCS#7')
            print(f'密钥: {key.hex().upper()}')
            print(f'密文: {ct_s.upper()}')
            print(f'明文: {pt.decode("utf-8")}')
        except ValueError as e:
            ap.error(f'解密失败：{e}（密钥错误或密文损坏/长度非 16 字节倍数？）')
