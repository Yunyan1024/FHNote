#!/usr/bin/env python3
"""校验 APK 用的是仓库里那把固定密钥，否则直接让 CI 失败。

为什么需要：Flutter 默认用 debug 签名（每个 runner 现场随机生成 key）。
一旦签名注入失效（模板变了、Flutter 改了工程结构），打包仍然“成功”，
但装出来的 App 签名和旧版不同，用户只能卸载重装——就是那个覆盖更新 bug。
所以这里把预期指纹写死，对不上就让构建红掉。

只用标准库，不依赖 apksigner / Android SDK。
用法：python3 verify_signing.py <apk> [预期SHA-256指纹]
"""

import hashlib
import struct
import sys

# 仓库固定密钥 app/android-keys/notecode-release.jks（alias notecode）的证书指纹。
# 换密钥时同步改这里，并接受“老用户要卸载一次”的代价。
EXPECTED_SHA256 = "CF:E4:99:10:21:2E:44:CA:96:51:DD:B0:0E:DE:34:54:7A:BF:87:23:96:3C:9A:92:71:28:D1:5C:79:E6:31:D1"

V2_BLOCK_ID = 0x7109871A  # APK Signature Scheme v2
V3_BLOCK_ID = 0xF05368C0  # APK Signature Scheme v3
SIG_BLOCK_MAGIC = b"APK Sig Block 42"


def _read_len_prefixed(buf, off):
    """读一个 u32 长度前缀 + 内容，返回 (内容, 下一个偏移)。"""
    if off + 4 > len(buf):
        raise ValueError("签名块结构被截断（读长度）")
    size = struct.unpack("<I", buf[off:off + 4])[0]
    start = off + 4
    end = start + size
    if end > len(buf):
        raise ValueError("签名块结构被截断（读内容）")
    return buf[start:end], end


def _first_cert(scheme_value):
    """从 v2/v3 方案值里取出签名者的第一张证书（DER 字节）。"""
    signers, _ = _read_len_prefixed(scheme_value, 0)
    signer, _ = _read_len_prefixed(signers, 0)
    signed_data, off = _read_len_prefixed(signer, 0)
    # signed_data 结构：digests | certificates | additional attributes
    _, off = _read_len_prefixed(signed_data, 0)          # digests
    certs, _ = _read_len_prefixed(signed_data, off)      # certificates
    cert, _ = _read_len_prefixed(certs, 0)
    return cert


def extract_fingerprint(apk_path):
    """返回 APK 签名证书的 SHA-256 指纹（冒号分隔大写）。"""
    with open(apk_path, "rb") as fh:
        data = fh.read()

    eocd = data.rfind(b"PK\x05\x06")
    if eocd < 0:
        raise SystemExit("不是有效的 APK / ZIP：找不到中央目录结尾")
    cd_offset = struct.unpack("<I", data[eocd + 16:eocd + 20])[0]

    magic_at = data.rfind(SIG_BLOCK_MAGIC, 0, cd_offset)
    if magic_at < 0:
        raise SystemExit("APK 没有签名块（未签名，或是只做了 v1 jar 签名）")
    block_size = struct.unpack("<Q", data[magic_at - 8:magic_at])[0]
    block_start = magic_at + 8 - block_size

    pairs = {}
    pos = block_start + 8
    while pos < magic_at - 8:
        length = struct.unpack("<Q", data[pos:pos + 8])[0]
        pair_id = struct.unpack("<I", data[pos + 8:pos + 12])[0]
        pairs[pair_id] = data[pos + 12:pos + 8 + length]
        pos += 8 + length

    for block_id in (V3_BLOCK_ID, V2_BLOCK_ID):
        if block_id in pairs:
            cert = _first_cert(pairs[block_id])
            digest = hashlib.sha256(cert).hexdigest().upper()
            return ":".join(digest[i:i + 2] for i in range(0, len(digest), 2))
    raise SystemExit("签名块里没有 v2/v3 签名方案")


def main():
    if len(sys.argv) < 2:
        raise SystemExit("用法：verify_signing.py <apk> [预期指纹]")
    apk = sys.argv[1]
    expected = (sys.argv[2] if len(sys.argv) > 2 else EXPECTED_SHA256).strip().upper()

    actual = extract_fingerprint(apk)
    print(f"APK 签名证书 SHA-256：{actual}")
    print(f"期望（固定密钥）     ：{expected}")

    if actual != expected:
        print("\n签名不一致！这个包装不上旧版本，用户只能卸载重装。")
        print("多半是 inject_signing.py 没生效（先看构建日志里有没有『已注入 release 签名』）。")
        raise SystemExit(1)

    print("\n签名一致，可以覆盖安装。")


if __name__ == "__main__":
    main()
