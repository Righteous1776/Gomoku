# ECLIPSE 3.1 Astra

**状态：研究检查点（research checkpoint），不是生产权重。**

本目录是 ECLIPSE 3.1 Astra 的第一个权重包。它按用户指定命名，但从工程状态上说，它**没有通过本项目自己设定的两道门禁**，发布前必须知道这一点：

| 门禁 | 阈值 | 实测 | 结果 |
|---|---|---|---|
| 离线价值 AUC（按对局切分、随机开局数据） | ≥ 0.75 | **0.669** | ✗ |
| 装成叶子评估后对打手写评估（40 局） | ≥ 0.60 | **0.400**（16–24） | ✗ |

混合评估（价值 + 手写各半）同样没过：0.425（17–23）。

## 这是什么

- 一个**局面价值模型**：输入 25 维威胁空间特征，输出"当前行棋方最终获胜"的概率。
- 600 棵 LightGBM 树、31 叶、学习率 0.03、`lambda_l2=2.0`，训练 600 轮。
- 训练数据：419 局随机开局自对弈（生产引擎 `gomoku_cli`，25 ms/手）、9,432 个局面，按对局切分训练/留出。

## 为什么叫 3.1 而不是直接用

因为它的角色变了。2.0 时代的 Astra 是**根节点排序器**（在 `arena_fix.cpp` 里只影响搜索顺序，叶子评估是手写函数）；3.1 Astra 是第一个**被设计成叶子评估**的 Astra 权重。这是架构上的换代，不是精度上的提升——精度上它目前还不如手写评估。

## 文件

| 文件 | 说明 | SHA-256 |
|---|---|---|
| `astra-3.1-600trees-25f.txt` | LightGBM 权重，`lgb.Booster(model_file=...)` 直接加载 | `3e88a33e75bd273e683efcf27ed0cd3742d7a57ddccc3cf97d2723ec53800144` |
| `astra-3.1-600trees-25f.inc` | 同权重导出的 C++ 静态树（36,600 节点），供引擎直接编译 | `45b3481e42de5c8d2a3392e53d5b99df922d4e44791d7288904a246257a63d65` |
| `build_threat_data.py` | 25 维特征构造（Python 权威定义） | — |
| `value_eval.hpp` | 25 维特征的 C++ 实现（与 Python 同序同义） | — |
| `THREAT25.md` | 特征顺序与定义 | — |
| `ASTRA_3.1_EVAL.md` | 离线与对局实测 | — |
| `VERSION.json` / `IPA_BUILD_PLAN.md` / `build-unsigned-ipa.yml` | 3.1 版本号与 IPA 构建方案 | — |

## 复现

```bash
# 1) 特征（需 419 局棋谱 rand_all.jsonl）
python3 build_threat_data.py rand_all.jsonl threat_all.jsonl
# 2) 训练 + 留出评估（按对局切分）
python3 train_value_balanced.py threat_all.jsonl astra-3.1.txt
# 3) 导出 C++ 静态树
python3 export_inc.py astra-3.1.txt value_model astra-3.1-600trees-25f.inc
# 4) 对局（需 arena_val 与手写评估对照）
./arena_val --pairs 20 --evalA 1 --evalB 0 --depth 3 --ms 20000 --seed 77
```

## 治理

本目录通过新分支提交，**未经授权不合并 main、不打 tag、不签名 IPA**。


## 集成审计（2026-12-03）

**应用版本仍为 Gomoku 2.0.0 / Build 200；ECLIPSE 3.1 是模型研究代际，不是应用版本。**
当前 project.yml 与 Engine/src/search.cpp 没有引用本目录的 3.1 权重或 value_eval.hpp，C ABI 也没有 3.1 模型选择入口。因此本目录 3.1 权重没有被 App 加载。恢复候选保留 Swift 原版、V9 Astra/Sol 及独立可选 R07-249 实验排序模型，均未被 3.1 叶子模型替代。

晋级门禁实测：
- 留出 AUC：0.6687，要求 ≥ 0.75（未通过）。
- 对手写评估的对局得分：0.400，要求 ≥ 0.60（未通过）。
- 已有对局：40 局；正式晋级门禁要求至少 200 局，即 100 组交换先后手配对（样本不足）。
- 运行时接入证据：未验证。
- Owner 晋级授权：未提供。

**因此本候选必须保持 research-only。** 自动工作流会执行权重 SHA、指标、运行时接入和授权检查；任何一项不满足都会跳过 IPA 构建。CI 显示 gate workflow 成功，只代表门禁完成检查，不代表模型通过。

### 恢复候选的追加硬门禁
清单字段、源码字符串及 dispatch 选项只能用于预检，不是独立的生产晋级证据。本分支禁止 3.1 打包；须另行实现真实运行时身份、战术与配对棋谱复核，并经 Owner 审查，才可通过单独 PR 解除硬门禁。
