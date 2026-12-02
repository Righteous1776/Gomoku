# ECLIPSE 3.1 Astra — IPA 构建方案

当前状态：**方案已落地，未执行签名构建。** 原因有两个，都是硬约束：

1. 本机执行环境是 Linux（无 Xcode / 无 Swift 工具链），本地无法产出 IPA。
2. 仓库治理要求：**未经明确授权不得签名 IPA、不得改 main、不得发版。** 本方案只做未签名包（unsigned），签名步骤单列为待授权项。

## 一、版本变更点（相对 2.0.0 / Build 200）

| 项 | 2.0.0 | 3.1.0 Astra |
|---|---|---|
| `MARKETING_VERSION` | 2.0.0 | **3.1.0** |
| `CURRENT_PROJECT_VERSION` | 200 | **310** |
| Bundle ID | studio.zeo.gomoku | 不变 |
| 最低 iOS | 17.0 | 不变 |
| 模型 | Astra V9 314 树（根节点排序） | **astra-3.1-600trees-25f（叶子评估，实验）** |

改法：`project.yml` 的 `settings.base` 两个字段；`project.yml` 是 XcodeGen 的唯一真源，改完重新 `xcodegen generate`，不要手改 `.pbxproj`。

## 二、未签名构建（可在 macOS runner 上自动跑）

```bash
# 1) 生成工程
brew install xcodegen
xcodegen generate

# 2) 归档（关掉签名）
xcodebuild -project Gomoku.xcodeproj \
  -scheme Gomoku \
  -configuration Release \
  -sdk iphoneos \
  -archivePath build/Gomoku.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  archive

# 3) 组 IPA（未签名，仅供真机越狱/重签/校验结构）
mkdir -p build/Payload
cp -R build/Gomoku.xcarchive/Products/Applications/Gomoku.app build/Payload/
cd build && zip -qry ECLIPSE-3.1-Astra-unsigned.ipa Payload
```

产物：`ECLIPSE-3.1-Astra-unsigned.ipa`。**它不能直接装到普通 iPhone**，只能用于结构校验、重签、或给持有证书的人再签。

## 三、签名（**待授权，未执行**）

需要以下三件东西同时在手，且必须由你明确授权：

1. Apple Developer 证书（`.p12` + 密码）或 App Store Connect API Key；
2. 匹配 `studio.zeo.gomoku` 的 Provisioning Profile；
3. 导出用的 `ExportOptions.plist`（method: development / ad-hoc / app-store）。

授权后步骤：

```bash
xcodebuild -exportArchive \
  -archivePath build/Gomoku.xcarchive \
  -exportOptionsPlist ExportOptions.plist \
  -exportPath build/export
```

## 四、验收清单（构建后必须逐项核对）

| 项 | 期望 |
|---|---|
| `Info.plist` CFBundleShortVersionString | 3.1.0 |
| `Info.plist` CFBundleVersion | 310 |
| CFBundleIdentifier | studio.zeo.gomoku |
| 架构 | arm64 |
| 模型文件是否随包 | 若走 `.inc` 静态树则**不应**有独立模型文件；若走运行时加载则必须存在且 SHA 匹配 |
| 首屏可启动 | 真机/模拟器至少一次冷启动 |

## 五、风险提示（必须先读）

- **当前 3.1 的模型没有通过门禁**（AUC 0.669 < 0.75，对局 0.400 < 0.60）。把它打进 IPA 会把棋力**降到低于 2.0.0**。若目标是可玩的 3.1，必须先解决评估器；若目标只是打通构建链路，可以先用 2.0.0 的模型 + 3.1 的版本号出未签名包。
- 仓库里 `PACKAGE_SHA256SUMS.txt` 已过期（65 条里 22 条失配），不要用它校验构建输入。
- 本方案不修改 main、不打 tag、不发布。
