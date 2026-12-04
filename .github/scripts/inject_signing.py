#!/usr/bin/env python3
"""给 CI 现场生成的 Android 工程注入固定 release 签名。

Flutter 默认用 debug 签名（每个 runner 现场生成，随机 key），
导致每次打包签名不同、装不上旧版本。这里改成用仓库里的固定密钥：
app/android-keys/notecode-release.jks（alias notecode）。

在 app/ 目录下运行（working-directory: app）。
"""

import pathlib
import sys

KEYSTORE = "../android-keys/notecode-release.jks"
STORE_PASSWORD = "notecode2026"
KEY_ALIAS = "notecode"
KEY_PASSWORD = "notecode2026"

KTS_BLOCK = """    signingConfigs {
        create("release") {
            storeFile = rootProject.file("%s")
            storePassword = "%s"
            keyAlias = "%s"
            keyPassword = "%s"
        }
    }

""" % (KEYSTORE, STORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD)

GROOVY_BLOCK = """    signingConfigs {
        release {
            storeFile rootProject.file("%s")
            storePassword "%s"
            keyAlias "%s"
            keyPassword "%s"
        }
    }

""" % (KEYSTORE, STORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD)


def inject_kts(path: pathlib.Path) -> None:
    text = path.read_text(encoding="utf-8")
    if 'create("release")' in text:
        print("已经是 release 签名，跳过注入")
        return
    if "    buildTypes {" not in text:
        sys.exit("签名注入失败：build.gradle.kts 里没找到 buildTypes")
    text = text.replace("    buildTypes {", KTS_BLOCK + "    buildTypes {", 1)
    text = text.replace(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = signingConfigs.getByName("release")',
    )
    if 'signingConfigs.getByName("release")' not in text:
        sys.exit("签名注入失败：没找到 buildTypes 里的 debug 签名行")
    path.write_text(text, encoding="utf-8")
    print("已注入 release 签名（kotlin dsl）")


def inject_groovy(path: pathlib.Path) -> None:
    text = path.read_text(encoding="utf-8")
    if "signingConfigs {" in text:
        print("已经是 release 签名，跳过注入")
        return
    if "    buildTypes {" not in text:
        sys.exit("签名注入失败：build.gradle 里没找到 buildTypes")
    text = text.replace("    buildTypes {", GROOVY_BLOCK + "    buildTypes {", 1)
    text = text.replace(
        "signingConfig signingConfigs.debug",
        "signingConfig signingConfigs.release",
    )
    if "signingConfig signingConfigs.release" not in text:
        sys.exit("签名注入失败：没找到 buildTypes 里的 debug 签名行")
    path.write_text(text, encoding="utf-8")
    print("已注入 release 签名（groovy）")


def main() -> None:
    kts = pathlib.Path("android/app/build.gradle.kts")
    groovy = pathlib.Path("android/app/build.gradle")
    if kts.exists():
        inject_kts(kts)
    elif groovy.exists():
        inject_groovy(groovy)
    else:
        sys.exit("没找到 android/app/build.gradle(.kts)，签名注入失败")


if __name__ == "__main__":
    main()
