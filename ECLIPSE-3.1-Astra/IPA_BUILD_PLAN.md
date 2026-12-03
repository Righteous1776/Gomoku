# ECLIPSE 3.1 Astra — IPA 构建与晋级门禁

当前状态：**BLOCKED / RESEARCH ONLY。当前不生成 ECLIPSE 3.1 IPA。**

截至 2026-12-03，Gomoku App 仍是 **2.0.0 / Build 200**。ECLIPSE 3.1 是独立模型研究代际；模型文件尚未接入实际搜索路径，且现有 AUC 与对局成绩低于项目门槛。仅把应用 MARKETING_VERSION 改成 3.1.0 会制造“应用已经使用 3.1 Astra”的错误暗示，因此该分支已恢复 project.yml 的 2.0.0 / 200。

## 当前阻断项

| 门禁 | 要求 | 现有证据 | 状态 |
|---|---:|---:|---|
| 留出 AUC | ≥ 0.75 | 0.6687 | BLOCKED |
| 对局得分 | ≥ 0.60 | 0.400（40 局） | BLOCKED |
| 交换先后手配对样本 | ≥ 200 局 / 100 对 | 40 局 | BLOCKED |
| 权重 SHA-256 | 与 MANIFEST 一致 | 由 CI 复核 | NOT VERIFIED HERE |
| 运行时接入 | Xcode 项目、搜索调用、C ABI 与身份遥测均接通 | 当前未接入 | BLOCKED |
| Owner 晋级授权 | 手动工作流显式授权且清单记录授权 | false | BLOCKED |

## 工作流行为

权威工作流：.github/workflows/build-unsigned-ipa.yml

1. Ubuntu 门禁先校验 JSON 清单、真实权重 SHA-256、AUC、对局样本数、运行时源码接入和 Owner 授权。
2. 任何检查未通过，promotion_ready=false，macOS IPA job 会被跳过，不会产出或上传 IPA。
3. 当前独立运行时与配对验证器尚未实现，新增硬阻断 independent_promotion_evidence；即使清单和 dispatch 声称通过，也不生成 3.1 IPA。必须通过独立审查的后续 PR 才能解除。
4. 即使未来产生 unsigned IPA，它也不是签名发布包，不能直接安装到普通未修改的 iPhone。

## 晋级前必须完成

- 改用更合适的搜索分值标签与 VCF/强制战术特征，重新训练并保留独立留出集。
- 在固定引擎、规则、设备和算力预算下完成至少 100 组交换先后手配对对局，并复核战术回归。
- 让模型真实进入 Engine 搜索评估路径，增加明确的 C ABI 选择/身份读取，并由 iOS 调用层正确选择；不得用 JSON 标签冒充实际加载。
- 运行 C++、Python、XCTest 与模型身份/权重摘要检查。
- 由 Owner 对模型晋级作出单独授权。

**禁止事项：** 不将此候选伪装成生产模型；不覆盖 V9 权重；不修改 main；不签名、不打 tag、不发布。