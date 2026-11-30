# KaihongCpp 签名说明

当前 HAP 使用本地 SDK 证书链签名，profile 绑定 bundle-name `com.positive2007.cppide`。

## 当前 profile（v1.1.2 起）

- `cppide_profile_normal.json`：普通三方应用模板，`apl=normal`、`app-feature=hos_normal_app`、`app-distribution-type=os_integration`、空 ACL。
- `cppide_normal.p7b`：由 SDK 自带 profile 签名证书签发，有效期 2026-11-29 ~ 2036-11-20。
- `build-profile.json5` 指向 `sign/cppide_normal.p7b`。

`app-distribution-type` 保持 `os_integration` 的原因：这是 SDK 官方 `UnsgnedReleasedProfileTemplate.json` 和本机 DevEco 本地安装 profile 的取值；`app_gallery` 会进入应用市场可信来源校验，不适合本地 `bm install`。

## 重新签发 profile

```bash
JAVA_HOME="D:/Program Files/Huawei/DevEco Studio/jbr"
JAR="D:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/lib/hap-sign-tool.jar"
LIB="D:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/lib"

java -jar "$JAR" sign-profile \
  -mode localSign \
  -keyAlias "openharmony application profile release" \
  -keyPwd 123456 \
  -profileCertFile "$LIB/OpenHarmonyProfileRelease.pem" \
  -inFile "sign/cppide_profile_normal.json" \
  -signAlg SHA256withECDSA \
  -keystoreFile "$LIB/OpenHarmony.p12" \
  -keystorePwd 123456 \
  -outFile "sign/cppide_normal.p7b"
```

## 验证

```bash
java -jar "$JAR" verify-profile -inFile "sign/cppide_normal.p7b" -outFile /tmp/cpp_profile_verify.json
java -jar "$JAR" verify-app -inFile <hap> -outCertChain /tmp/cer.cer -outProfile /tmp/profile.p7b
```

## 换机器重签

1. DevEco Studio 打开工程 → File → Project Structure → Signing Configs → 自动签名
2. 或按上面命令重新签发 profile，然后把 `build-profile.json5` 的 cer/p12/keyPassword/storePassword 换成新机器自动签名生成的材料
3. `cppide_profile.json` 是旧的系统应用 profile，仅作历史备份，不要再使用
