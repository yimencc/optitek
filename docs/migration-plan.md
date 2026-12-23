# OptitekProject 整合方案（Optitek × ProdSimuForOptitek）

> 初版扫描：2026-12-15；**修订：2026-12-16**（按确认的根目录 `OptitekProject`、浅目录、Python 3.13、外部环境更新）  
> 范围：`H:\Huawei Drive\003-Workspace\optitek`、`H:\Huawei Drive\003-Workspace\ProdSimuForOptitek` 及其 Python / 系统环境  
> 状态：**Phase 0–4 已完成**。CI/发布 workflow、CHANGELOG、旧环境清理、旧目录归档已完成（见 5.5）；已按用户指定将 monorepo 推送到原仓库 `https://github.com/yimencc/optitek`（`main` + `optitek-v0.2.0` + `prodsimu-v0.1.0`）；CI 与两个 Release workflow 均成功，Release 已发布 wheel/sdist/constraints；原仓库 URL 复用为 monorepo，不再另建仓库/归档。
>
> 相关官方资料：[Python 版本支持状态](https://devguide.python.org/versions/)、[Python 3.10.22 / 3.10 终止支持公告](https://blog.python.org/2026/10/python-31022-31117/)、[uv Workspaces](https://docs.astral.sh/uv/concepts/projects/workspaces/)、[uv 项目设置（constraint-dependencies）](https://docs.astral.sh/uv/reference/settings/)、[pyproject license 规范](https://packaging.python.org/en/latest/guides/writing-pyproject-toml/#license)。

---

## 0. 结论摘要

建议建立一个 **`OptitekProject` 单体仓库（monorepo）**，用 **uv workspace** 统一管理两个子项目。**两个子项目直接放在根目录下，不再使用 `packages/`、`apps/` 两层，也不在子项目内再套 `src/`**：

- **`optitek-lib/`**：库本身（包名仍为 `optitek`），保留原 `optitek` Git 历史；Python 包位于 `OptitekProject/optitek-lib/optitek/`；独立打包、独立版本、可单独发布。
- **`optitek-sim/`**：生产模拟应用（已确认选 D），Python 包位于 `OptitekProject/optitek-sim/prodsimu/`；只依赖 `optitek` 的公开 API，可单独构建 wheel 并做“干净环境安装验证”。
- **环境一分为二、职责明确**：
  - **开发环境**：uv workspace，两个包 editable 安装，跑 pytest / 本地调试。
  - **生产模拟环境**：独立干净 venv，只安装构建好的 wheel（绝不能 editable / 源码直连），用于验证真实第三方安装路径。
- **环境放在 `C:\Users\chenc\envs\`，不放在 `H:\Huawei Drive\` 同步目录内**；代码与 `uv.lock` 放仓库。
- **Python 目标：3.13**（兼容范围 `>=3.12,<3.14`；`.python-version` 固定 3.13）。当前 3.10 已于 2026-10-01 结束安全支持；系统默认 3.14 又不在现有固定依赖的支持范围内。
- **迁移时先保留现有依赖版本**（通过 uv 约束锁定 numpy 2.2.6 / scipy 1.15.3 / scikit-image 0.25.2 等），不要在同一变更里混入依赖升级；升级依赖另开里程碑。
- **生产安装同样受锁文件约束**：开发由 `uv sync` 使用 `uv.lock`；生产 venv 通过 `uv export` 从同一锁文件导出 constraints，再安装本地 wheel（`uv pip install --constraint ...`），避免 `uv pip` 脱离锁文件解析到新版依赖。
- **库版本从 0.1.0 提升到 0.2.0**，避免与旧 GitHub 安装的 0.1.0 内容冲突；生产应用依赖 `optitek>=0.2.0,<0.3`。

当前最需要先解决的 4 个问题：

1. **生产模拟环境是“旧代码”**：`.venv_prod` 安装的是 GitHub 提交 `23911c9` 的 0.1.0（`io.py` 仅 67 字节），而本地工作树已经是 456 字节的新版本；它既没装 scikit-image，也没有新的 6 个函数。新代码一旦引入 `skimage`，旧生产环境会直接 `ModuleNotFoundError`。
2. **开发环境能跑不代表生产能跑**：conda `optitek` 环境是 editable 安装，直接指向当前工作树，掩盖了打包/发布/依赖声明问题。
3. **两个项目环境都不可直接搬进大项目**：`optitek\venv` 已损坏（无解释器/无 `pyvenv.cfg`）；`.venv_prod` 强依赖 `optics` 环境且内容过期。
4. **系统默认 Python 3.14 是陷阱**：`python` 命令解析到 3.14.10；现有 numpy/scipy/scikit-image 的固定版本只声明支持到 3.13。

**验证情况**：Phase 0–4 已完成。Phase 0 备份/快照/bundle 与 Phase 1/2 历史/应用见 5.1–5.3；Phase 3 已实际创建 Python 3.13.18 外部开发/生产环境、生成并锁定 19 个包、14 个测试通过、构建 `optitek 0.2.0` / `prodsimu 0.1.0` wheel，并在干净生产 venv 中完成 `--verify-install` 与旧 0.1.0 拒绝检查（见 5.4）；Phase 4 已添加 CI/Release、清理旧环境、归档旧目录，并推送到 `yimencc/optitek`（见 5.5）。早期原型（`prototype/`，旧布局）的验证记录保留在附录 B。

---

## 1. 扫描结果

### 1.1 两个项目现状

| 维度 | `optitek`（库） | `ProdSimuForOptitek`（生产模拟应用） |
|---|---|---|
| 定位 | 光学研究基础工具库（第三方库） | 该库的生产部署模拟/消费方 |
| 代码 | `optitek/__init__.py`（空）、`optitek/io.py`（numpy + skimage 导入；6 个 `NotImplementedError` 桩函数） | 仅 `main.py`：`from optitek import io`，`pass` |
| Git | 有；`main` = `origin/main` = `23911c9`，共 4 个提交 | **无 Git 仓库** |
| 工作树 | **脏**：见 1.2 | 无版本控制；仅 `main.py` + `.venv_prod` |
| 当前开发环境 | conda env **`optitek`**（Python 3.10.22），editable 安装指向本地工作树；32 个 dist，依赖齐全 | `.venv_prod`（Python 3.10.20，venv），从 GitHub 提交 `23911c9` 安装旧 `optitek 0.1.0` |
| 生产/消费环境 | — | `.venv_prod` 仅 4 个包：`optitek`、`numpy`、`pip`、`setuptools`；无 skimage/scipy/PIL |
| 打包 | `setuptools`；`license = {text="MIT"}`（已弃用）；`requires-python = ">=3.8"`（与实际依赖不符）；28 个精确 `==` 依赖（混入构建/IPython 栈） | 不是包，无 `pyproject.toml`；不可 wheel 安装 |
| 测试 | 无 | 无 |
| 文档 | 极简 README；`optitek备忘.md`、`文件输出指令.md`、`todo.txt`、`tode.txt`（拼写错误） | 无 |
| 主要风险 | 版本/依赖/打包元数据与实际不符；无 CI；工作树脏 | 旧代码、旧依赖、强绑定 `optics` 环境；无法复现当前库 |

### 1.2 `optitek` 的 Git 状态（迁移前必须冻结）

`git status --porcelain=v2` 的结果：

- 已暂存（index）：
  - 新增 `optitek备忘.md`
  - 新增 `文件输出指令.md`
  - 删除 `tode.txt`（拼写错误的旧文件）
- 仅工作树修改（未暂存）：
  - `optitek/io.py`：新增 `from skimage.io import imread, imsave` 与 6 个桩函数，当前 456 字节
  - `pyproject.toml`：从 `dependencies = ["numpy"]` 改为 28 个精确 `==` 锁定
- 未跟踪：`todo.txt`
- `HEAD` = `23911c9e9ed6d6d3e4d14cdc792d842cf3c07af9`；`main` 与 `origin/main` 同步（+0/-0），但本地工作树明显领先于远端。

> 结论：扫描时“新库”从未被提交/发布；生产模拟自然只能装到旧 0.1.0。**Phase 0 已完成快照提交 `f84e718`**（见 5.1）；下表为扫描时的历史状态，迁移后的 Git 状态为 clean、`main` 领先 `origin/main` 1 个提交、未推送。

### 1.3 环境清单（已核实）

| 环境 / 路径 | Python | 类型与来源 | 关键事实 | 处置 |
|---|---|---|---|---|
| 系统 `C:\Program Files\Python314\python.exe` | **3.14.10** | Windows CPython，PATH 默认；`py` 启动器只认它 | 用户 site 里有 numpy 2.5.5/scipy 1.18.1 等无关新包，并有指向 `Solidworks\src` 的 `.pth`；无 skimage/optitek；**不是本项目环境** | 保留给其他工作；本项目不用 |
| Miniconda base `C:\Users\chenc\miniconda3` | 3.10.19 | Miniconda；conda **不在 PATH**；`auto_activate_base: false` | 仅 pip/setuptools；无项目包 | 保留；管理 conda 用全路径 |
| conda env `optics` | 3.10.20 | 通用光学环境（pytest、jupyter、numpy 1.26.4、scipy 1.15.2、skimage 0.25.2 等 122 个 dist） | **没有 optitek**；是 `.venv_prod` 的 base（`pyvenv.cfg home`） | 保留，勿装本项目 pins |
| conda env `optitek` | **3.10.22** | 项目开发环境；`pip install -e`；32 个 dist | editable finder 指向 `H:\...\optitek\optitek`，能导入当前 456 字节 `io.py`；当前唯一“完整可用”的开发环境 | 迁移验收后退役；不要与 uv 环境长期并存 |
| `ProdSimuForOptitek\.venv_prod` | 3.10.20 | venv；`home=...\envs\optics`；`include-system-site-packages=false` | `optitek 0.1.0` 来自 `https://github.com/yimencc/optitek.git` 提交 `23911c9e...`；`io.py` 67 字节旧版；仅 numpy；import 时有 `numpy version info` 打印副作用 | **过期，替换后删除** |
| `optitek\venv` | 无 | 不完整目录（2026-11-07/08） | 无 `pyvenv.cfg`；`Scripts` 为空；`optitek-0.1.0.dist-info` 缺 METADATA/RECORD/WHEEL；numpy 的 dist-info 为空、wheel 为 0 字节 | **已损坏，确认后删除** |
| `003-Workspace\site-packages` | — | **不是环境**，是历史代码目录（`cccode`、`FPM_code`、`TIE_Simulation`；约 26MB） | 不在上述任何环境的 `sys.path` 中；目录名容易误导 | 保留内容作归档；移出仓库/工作区根，勿加入 PYTHONPATH |
| `C:\Users\chenc\miniconda3\envs\-p` | 无 | 空目录（2026-05-09），不在 `environments.txt` | 无用途 | 可清理 |
| uv `C:\Users\chenc\.local\bin\uv.exe` | — | uv **0.13.9**，在 PATH | 仅管理了 CPython **3.14.10**；网络可达（本会话下载 3.12.16 成功，但 PyPI 大包较慢）；无 `uv.toml` | 保留；安装 3.13 作为项目解释器 |

环境依赖关系（关键）：

```text
optitek conda env (3.10.22)
  └─ editable finder → H:\...\optitek\optitek\io.py (当前工作树，456B)
       ↑ 开发环境“看起来正常”，但绕过了打包与依赖声明

ProdSimuForOptitek\.venv_prod (3.10.20)
  ├─ pyvenv.cfg.home → C:\Users\chenc\miniconda3\envs\optics (3.10.20)
  │    ↑ 删除/改动 optics 会影响该 venv
  └─ site-packages\optitek (0.1.0, GitHub 23911c9, io.py 67B, 仅依赖 numpy)
       ↑ 生产模拟并未测试当前库
```

### 1.4 关键发现与影响

| 编号 | 发现 | 证据 | 影响 |
|---|---|---|---|
| F1 | 生产模拟装的是旧代码 | `.venv_prod\...\optitek-0.1.0.dist-info\direct_url.json` 指向 GitHub `23911c9`；旧 `io.py` 67B = `HEAD` blob；当前工作树 456B | 生产验收无效，且新代码导入 `skimage` 时旧环境会失败 |
| F2 | 版本号与内容冲突 | 旧 0.1.0 与即将发布的新 0.1.0 内容不同 | 缓存/依赖解析无法区分；必须 bump 版本 |
| F3 | 依赖声明漂移 | 旧 METADATA：`Requires-Dist: numpy`；当前 pyproject：28 个 `==`；新 io 导入 skimage | 要么漏依赖（导入失败），要么把 build/IPython 等塞入运行时 |
| F4 | Python 版本基线错误 | `requires-python >=3.8`，但固定依赖 numpy 2.2.6 / scipy 1.15.3 / skimage 0.25.2 等要求 `>=3.10`，且 classifiers 只到 3.13；系统 `python` 是 3.14.10 | 3.8/3.9 装不上；3.14 不在支持范围；用户很容易误用系统 Python |
| F5 | 3.10 已 EOL | 2026-10-01 终止安全支持，3.10.22 是最终版（[官方](https://blog.python.org/2026/10/python-31022-31117/)） | 新生产环境不应继续以 3.10 为基线 |
| F6 | 开发/生产环境职责重叠且不可移植 | conda optitek 是 editable；`.venv_prod` 依赖 `optics`；项目内还残留坏 `venv` | 环境不可复制、不可复现；容易“开发能跑、部署失败” |
| F7 | 仓库脏且 ProdSimu 无历史 | 见 1.2；ProdSimu 无 `.git` | 直接搬移会丢改动/无法回滚；生产应用无版本可追溯 |
| F8 | 环境放在云同步目录 | 项目位于 `H:\Huawei Drive\`；坏 `venv` 出现 0 字节/缺失文件、时间戳重置 | 不能排除同步/拷贝中断导致损坏；无论如何不应把环境与缓存放同步区 |
| F9 | 打包/元数据细节 | 构建成功但出现 `project.license` TOML table 弃用警告（2027-02-18 截止）；build-isolation 会联网拉未固定版本的 setuptools/wheel | 需要按 PEP 639 修正；构建可复现性需约束 |
| F10 | 名称/入口陷阱 | 根目录 `site-packages` 不是环境；conda 不在 PATH；`tode.txt` 拼写错误；备忘里写的 `venv_dev`/`venv_prod` 与实际目录不一致 | 容易误操作/误删；文档需统一 |

### 1.5 当前构建验证（只读副本）

把当前工作树复制到工作区临时目录，用 conda `optitek`（3.10.22）执行 `python -m build --wheel --no-isolation`：

- 结果：**成功**生成 `optitek-0.1.0-py3-none-any.whl`。
- 唯一警告：`SetuptoolsDeprecationWarning: project.license as a TOML table is deprecated`（需改为 SPDX 字符串；2027-02-18 后将不再支持）。
- 构建产物元数据：`Requires-Python: >=3.8`；28 个精确 `Requires-Dist`；`License-File: LICENSE`。
- 默认隔离构建会联网创建临时 venv 并安装 `setuptools>=61`/`wheel`；在离线或网络慢的环境下不稳定。

---

## 2. 目标架构

### 2.1 设计原则

1. **单仓库、单锁文件、两个独立包**：`optitek` 是库，`prodsimu` 是消费方；依赖方向只能是 `prodsimu → optitek`，库不得反向依赖应用。
2. **库保持“第三方库”属性**：自身有清晰元数据、最小运行时依赖、`src` 布局、独立版本和 wheel；可以被单独安装/发布，不依赖 monorepo 路径。
3. **开发环境与生产模拟环境分离**：开发 editable 便于改代码；生产只装 wheel，验证“别人拿到 wheel 能否跑”。
4. **环境与源码分离**：代码和锁文件进 Git/Huawei Drive；环境、缓存、构建产物放在 `C:\Users\chenc\envs\` 或 `artifacts\`，不提交、不同步。
5. **先冻结、再搬迁、后升级**：先保存脏工作树与历史；迁移期间保持依赖版本不变；Python/依赖升级作为可单独验收的后续步骤。
6. **验收必须能识别旧代码**：生产模拟必须有一个检查，能区分“当前 0.2.0 wheel”与“旧 GitHub 0.1.0”。

### 2.2 目标目录

根目录固定：`H:\Huawei Drive\003-Workspace\OptitekProject`。  
布局原则：**子项目直接放根下**（不设 `packages/`、`apps/`），**Python 包也直接放子项目根下**（不套 `src/`）。应用目录已确认选 **D：`optitek-sim/`**；候选对比见 2.2.1。

```text
OptitekProject/
├─ .github/
│  └─ workflows/ci.yml               # 3.13 主 / 3.12 兼容；测试、构建、干净安装验证
├─ .gitignore                         # 忽略 .venv*、artifacts、缓存、egg-info 等
├─ .python-version                    # 3.13（uv 解释器选择）
├─ LICENSE                            # 根协议（MIT）
├─ README.md                          # 项目总览 + 快速开始 + 环境说明
├─ pyproject.toml                     # uv 虚拟工作区根（不发包）：members、dev 组、约束、pytest 配置
├─ uv.lock                            # 提交；锁定整个工作区依赖
├─ docs/
│  ├─ architecture.md
│  ├─ environments.md
│  ├─ migration-plan.md
│  ├─ development-notes.md            # 由 optitek备忘.md 整理
│  └─ roadmap.md                      # 由 todo.txt 整理
├─ optitek-lib/                           # 库子项目（原 optitek 仓库迁入，保留 Git 历史）
│  ├─ LICENSE
│  ├─ README.md
│  ├─ pyproject.toml
│  ├─ optitek-lib/                        # Python 包（浅布局，不套 src/）
│  │  ├─ __init__.py                  # 暴露 __version__ = "0.2.0"
│  │  └─ io.py
│  └─ tests/
│     └─ test_io.py
├─ optitek-sim/                       # 应用子项目（已选 D；Python 包名仍为 prodsimu）
│  ├─ README.md
│  ├─ pyproject.toml                  # 包名 prodsimu；依赖 optitek；console script
│  ├─ main.py                         # 兼容入口 shim，转调 prodsimu.cli:main
│  ├─ prodsimu/                       # Python 包（与库同样的浅布局）
│  │  ├─ __init__.py
│  │  ├─ __main__.py
│  │  └─ cli.py                       # smoke + --verify-install
│  └─ tests/
│     ├─ test_smoke.py
│     └─ fixtures/stale_optitek/      # 最小旧式 0.1.0，仅用于 -StaleCheck
├─ scripts/
│  ├─ use-env.ps1                     # 点源设置 UV_PROJECT_ENVIRONMENT
│  ├─ run.ps1                         # 统一 uv run 入口（外部 env）
│  ├─ bootstrap.ps1                   # 建/同步开发环境 + 跑测试
│  ├─ build-wheels.ps1                # 构建两个 wheel/sdist
│  └─ verify-prod.ps1                 # 干净环境装 wheel + 验收（含旧版拒绝）
└─ artifacts/                         # 不提交；wheel、wheelhouse、验收日志
```

#### 2.2.1 应用目录名候选（已确认选 D：`optitek-sim`）

应用目录与 Python 包名（`prodsimu`）可以不同；**包名与命令始终是 `prodsimu`**，只有源码目录名变化。候选：

| 选项 | 应用目录 | 优点 | 代价/注意 |
|---|---|---|---|
| A. `prodsimu` | `OptitekProject/prodsimu/` | 最短；与包名/命令一致，最省记忆；与库 `optitek-lib/optitek` 的浅布局一致 | 子项目根与 Python 包同名（`prodsimu/prodsimu`）；在仓库根直接运行裸 `python` 时可能看到同名命名空间目录，正常用 uv/已安装环境不受影响 |
| **B. `prodsimu-app`** | `OptitekProject/prodsimu-app/` | 目录名明确表示“应用”；目录与 Python 包分开 | 稍长；命令仍是 `prodsimu` |
| **C. `prod-sim`** | `OptitekProject/prod-sim/` | 语义直白（production simulation）、短 | kebab-case，与命令 `prodsimu` 不一致 |
| **D. `optitek-sim`（已选）** | `OptitekProject/optitek-sim/` | 与库名 `optitek` 强关联，一眼看出是 optitek 的模拟应用 | 弱化原 `ProSimu` 名称；命令仍为 `prodsimu` |

> 已确认选 **D：`optitek-sim`**。`prodsimu` 包名、console script、import 名保持不变；下文路径均已按 `optitek-sim/` 更新。

说明：

- 根 `pyproject.toml` **不发布任何包**（virtual workspace root，无 `[project]`）。原型已验证该模式在 uv 0.13.9 下可用。
- 为满足“目录不要放太深”，**不采用 `src/` 布局**：库的 Python 包是 `OptitekProject/optitek-lib/optitek/`，应用的 Python 包是 `OptitekProject/optitek-sim/prodsimu/`。这样从项目根到 Python 包只有两层，也比之前 `packages/optitek/src/optitek` 少两层。代价是直接 `import` 的隔离性弱于 src 布局；若以后更重视隔离，可再把库迁到 `src/`（会多一层），当前按浅布局执行。
- `optitek` 的 `pyproject.toml` 用 `[tool.setuptools] packages = ["optitek"]`；应用用 `packages = ["prodsimu"]`。`tests/` 不进 wheel。
- 应用保留原 `main.py` 作为薄 shim；正式入口是 `python -m prodsimu` 和 console script `prodsimu`。
- 不再需要每个子项目各自的环境目录；统一由根 workspace 管理。生产模拟仍是独立环境（见 2.4）。

### 2.3 Git 与历史策略

- **新建根仓库** `OptitekProject` 作为唯一事实来源；不采用 git submodule（否则仍不是“一个大项目”，锁文件/CI 也会分裂）。
- **保留 `optitek` 历史**：先在工作树做快照提交，再用 `git subtree add --prefix=optitek H:\...\optitek main` 导入；已在临时仓库验证 `git subtree` 可用（Git 2.53）。
- **原 `ProdSimuForOptitek` 没有 Git 历史**：作为新的应用子项目 `optitek-sim/` 接入，首个根提交即其初始版本。
- **复用旧 `optitek` GitHub 仓库（用户确认）**：`https://github.com/yimencc/optitek` 继续作为新 monorepo 的远端；`main` 从旧 `23911c9` 快进到 monorepo 提交，历史完整保留；不另建 `OptitekProject` 仓库、不归档旧仓库。旧的未加 subdirectory 的 `git+...` 安装链接现在指向 monorepo 根，应改用 release wheel 或 `@optitek-v0.2.0#subdirectory=optitek-lib`。
- **标签**：库与应用独立版本，建议 `optitek-v0.2.0`、`prodsimu-v0.1.0`；发布时从根仓库构建对应 wheel，并附在 GitHub Release。
- **历史回滚点**：迁移前的 `git bundle`、工作树备份和旧仓库/旧环境至少保留到新流程验收通过。

### 2.4 环境架构：开发环境 vs 生产模拟环境

| | 开发环境（dev） | 生产模拟环境（prod-sim） |
|---|---|---|
| 目的 | 改代码、跑测试、IDE 补全 | 模拟第三方用户：只装 wheel，验证发布物 |
| 内容 | workspace 两个包 editable + dev 依赖 | `optitek` / `prodsimu` 两个 wheel + 运行时依赖（含 scikit-image） |
| 解释器 | uv 管理的 CPython 3.13 | 独立 venv，基于 uv 管理的 CPython 3.13 |
| 位置（推荐） | `C:\Users\chenc\envs\optitek-project` | `C:\Users\chenc\envs\optitek-prod-sim` |
| 能否看到源码 | 是（editable） | **否**；`optitek.__file__` 必须在生产 venv 的 `site-packages` 下 |
| 验收 | `uv run pytest` | `prodsimu --verify-install` + 旧版拒绝测试 |
| 生命周期 | 随开发重建；不同步 | 每次验收可清空重建；不提交、不同步 |

关键命令（在根目录执行；脚本会封装同样逻辑）：

```powershell
# 开发环境：把环境放到 C: 并用 uv workspace 同步
$env:UV_PROJECT_ENVIRONMENT = 'C:\Users\chenc\envs\optitek-project'
uv python install 3.13
uv sync --all-packages --locked
uv run pytest

# 生产模拟：干净 venv + 仅从 artifacts\dist 安装 wheel
$prod = 'C:\Users\chenc\envs\optitek-prod-sim'
uv venv --python 3.13 $prod
$py = Join-Path $prod 'Scripts\python.exe'
uv export --frozen --no-dev --no-emit-workspace --no-hashes --output-file artifacts\dist\constraints.txt
uv pip install --python $py `
  --constraint artifacts\dist\constraints.txt `
  .\artifacts\dist\optitek-0.2.0-py3-none-any.whl `
  .\artifacts\dist\prodsimu-0.1.0-py3-none-any.whl
& $py -m prodsimu --verify-install
```

说明：

- **`UV_PROJECT_ENVIRONMENT` 是 uv 唯一的环境路径配置入口**（没有 pyproject 配置项），而且是**进程级**的：`bootstrap.ps1` 退出后变量即失效，直接运行 `uv run` 会在仓库里另建 `.venv`，与 IDE 指向的外部环境形成“双环境”。请统一使用 `scripts\bootstrap.ps1` / `scripts\run.ps1`，或在当前会话先执行 `. .\scripts\use-env.ps1`；环境目录已存在时，IDE 直接指向 `C:\Users\chenc\envs\optitek-project\Scripts\python.exe`。若你更希望手动 `uv run` 直接可用，可改用仓库内 `.venv`（见下一条）。
- 若你觉得外部环境不方便，也可退化为仓库内 `.venv` / `.venv-prod`（仍用同一 `uv.lock`），但必须 `.gitignore`，且最好从华为云同步中排除；**不推荐**把环境放同步目录（见 F8）。
- 生产 venv 的 `pyvenv.cfg` 会指向 uv 管理的 CPython（`%APPDATA%\uv\python`）；它比旧 `.venv_prod` 依赖共享 `optics` 环境更独立，但仍不是“自带解释器”的绿色包。若需离线交付，应同时打包 Python 运行时或目标机安装同版本 Python。
- 生产安装**显式传入两个本地 wheel 路径**，避免 PyPI 上如果恰好存在同名 `optitek` 包时被误选；同时用 `--constraint` 传入由 `uv export` 从 `uv.lock` 导出的约束，使运行时依赖也落在锁定的版本上（否则 `uv pip` 会忽略 workspace 锁，重新解析到新版 numpy/scipy/skimage）。要完全离线，可先在 `artifacts\wheelhouse` 准备依赖 wheel，再用 `--no-index --find-links artifacts\wheelhouse` 并传入本地 wheel 路径；这一步可作为后续加固项。

### 2.5 不纳入本次整合的内容

- `003-Workspace\site-packages`：历史研究代码（`cccode`/`FPM_code`/`TIE_Simulation`），不是环境，也不被这两个项目引用；保留归档，后续可改名/移出。
- 旧的 `optitek\venv`、`.venv_prod`、conda `optitek`：在验收通过后清理，不迁入。
- conda `optics`、base、系统 Python 3.14：保留给其他工作；本项目不修改/不依赖。
- `optitek.io` 的真实读写算法、ProdSimu 的业务模拟逻辑：本次是整合与迁移，建议保持功能代码不变（仅补包装/入口/验收）；功能实现另开任务。

---

## 3. 环境治理方案

### 3.1 Python 版本：3.13（兼容 3.12）

- **当前 3.10 不可作为新生产基线**：2026-10-01 已 EOL；即使 conda 环境还能跑，也不再获得安全更新。
- **系统 3.14 不适合本项目**：核心科学栈（numpy 2.2.6 / scipy 1.15.3 / scikit-image 0.25.2）的元数据 classifiers 只声明 3.10–3.13；3.14 上可能没有验证过的 wheel/行为。系统 Python 还混有其他项目的包和 `.pth`（Solidworks），不应被本项目污染或依赖。
- **推荐目标：Python 3.13**（3.13.18 可由 uv 获取；支持到 2029-10）。现有依赖栈（numpy 2.2.6 / scipy 1.15.3 / scikit-image 0.25.2 / pillow 12.3.0 / ...）均声明支持 3.13。
- **兼容范围**：两个包写 `requires-python = ">=3.12,<3.14"`，`.python-version` 固定 `3.13`；CI 测试 3.13（主）与 3.12（兼容）。这样既给库留 3.12 消费者空间，也与原型验证的 3.12.16 基线衔接。
- **回退方案**：如果落地时发现某个固定版本在 3.13 的 wheel/行为有问题，先降到 3.12（仍受支持至 2028-10）；不建议回到 3.10。验收门禁见 6.1。
- **不要**修改系统默认 Python 3.14；通过 `uv run` / 显式 venv 路径 / IDE 解释器选择来避免误用。`conda` 当前不在 PATH；如仍需使用 conda，建议 `conda init powershell` 或使用全路径，但本项目推荐 uv。

### 3.2 依赖策略：声明最小直接依赖，锁定环境

当前 `pyproject.toml` 把 28 个包精确锁定为运行时依赖，其中包含：

- 构建/开发工具：`build`、`pyproject-hooks`、`tomli`、`ipython`、`jedi`、`prompt-toolkit`、`stack-data`、`asttokens`、`pure-eval`、`executing`、`decorator`、`traitlets`、`matplotlib-inline`、`Pygments`、`wcwidth`、`parso`、`colorama`、`exceptiongroup`、`typing-extensions` 等（多数是 IPython 传递依赖）。
- 运行时实际需要的：`numpy`、`scikit-image`（及其传递依赖 `scipy`、`networkx`、`pillow`、`imageio`、`tifffile`、`lazy-loader`、`packaging`）。

**新结构：**

| 位置 | 内容 |
|---|---|
| `optitek` 的 `[project].dependencies` | 只写直接运行时依赖：`numpy>=2.2,<3`、`scikit-image>=0.25,<1`（以后若直接 import scipy/tifffile/PIL，再显式添加） |
| 根 `[dependency-groups].dev` | `pytest>=9,<10`、`build>=1.5,<2`、`setuptools>=77,<85`（供离线 `--no-build-isolation` 构建）；如继续用 IPython，可加 `ipython>=8.39,<9`（按需，不塞进运行时） |
| 根 `[tool.uv].constraint-dependencies` | 迁移期锁定当前验证过的运行时版本，避免把依赖升级混入整合 |
| `uv.lock` | 提交；固定整个工作区的精确版本与 hash。开发由 `uv sync` 直接使用；生产由 `uv export` 导出 constraints 后安装 |
| `[build-system]` | `setuptools>=77`（PEP 639 支持）；不再需要手写 `wheel` 依赖 |

**迁移期约束（保持与当前环境一致）**，可放在根 `pyproject.toml`：

```toml
[tool.uv]
constraint-dependencies = [
  "numpy==2.2.6",
  "scipy==1.15.3",
  "scikit-image==0.25.2",
  "pillow==12.3.0",
  "tifffile==2025.5.10",
  "imageio==2.38.0",
  "networkx==3.4.2",
  "lazy-loader==0.6",
  "packaging==26.3",
]
```

- 约束只影响本工作区解析，**不会写进发布 wheel 的 `Requires-Dist`**；库的元数据保持宽松范围，方便第三方消费者。
- 原型为了验证结构，使用宽松范围 + 自动解析，在 3.12 上锁到了较新的 `numpy 2.5.5 / scipy 1.18.1 / scikit-image 0.26.0`。这不是本次推荐的迁移默认值：**先约束到现有版本，行为可对照；依赖升级单独做**。若你明确想“趁整合一起升级到最新”，去掉 constraints 重锁并增加验收即可，但需单独评估。
- 开发依赖版本无需与旧环境一致：旧环境里没有 pytest；新环境装 pytest 9.x 即可。
- **构建策略（重要）**：`uv build` 默认仍会创建隔离构建环境并从索引拉取 `setuptools>=77`；因此“默认 `uv build`”需要网络/缓存。若要走已验证的离线构建路径：把 `setuptools>=77,<85` 放进 dev 组，在 `uv sync` 后的项目环境中使用 `uv build --all-packages --no-build-isolation`；生产构建脚本按此执行。另一种做法是保留默认隔离构建，并通过 `[tool.uv] build-constraint-dependencies` 固定构建后端版本（仍需网络/缓存）。不要在没有 setuptools 的干净 dev 环境中使用 `--no-build-isolation`。
- 原型用 `uv_build`（uv 自带，不需要额外拉 setuptools）执行 `uv build --no-build-isolation` 成功；审查阶段又以 conda 的 setuptools 84 + 离线 `--no-build-isolation` 构建了 `optitek 0.2.0`，元数据正确（`License-Expression: MIT`、`Requires-Python: <3.14,>=3.12`、`Requires-Dist: numpy<3,>=2.2`、`scikit-image<1,>=0.25`）。正式方案默认 setuptools，构建脚本用 `--no-build-isolation`。

### 3.3 元数据修正

| 项 | 当前 | 建议 |
|---|---|---|
| 版本 | `0.1.0`（与已发布旧代码冲突） | `optitek` 升为 **`0.2.0`**；`prodsimu` 为 `0.1.0` |
| `requires-python` | `>=3.8` | `>=3.12,<3.14`（目标 3.13） |
| `license` | `license = {text = "MIT"}`（弃用） | `license = "MIT"` + `license-files = ["LICENSE"]`（setuptools>=77；审查阶段已用 setuptools 84 离线构建 0.2.0 验证无警告） |
| 包布局 | 扁平 `optitek-lib/optitek/`，显式 `packages=["optitek"]` | **保持扁平浅布局**（不套 `src/`）：库 `OptitekProject/optitek-lib/optitek/`；应用 `OptitekProject/optitek-sim/prodsimu/` |
| README | 极简 | 库 README 写清安装/依赖/版本；根 README 写套件结构 |
| `__version__` | 无 | `__init__.py` 暴露 `__version__ = "0.2.0"`；测试/验收校验元数据与属性一致 |
| 应用入口 | `main.py` 空脚本 | `prodsimu` 包 + `__main__.py` + console script；保留 `main.py` shim |

**关于版本 bump 的必要性**：旧 `.venv_prod` 已安装 `optitek 0.1.0`（GitHub 旧提交），当前工作树也是 0.1.0 但内容不同。若继续用 0.1.0，任何缓存、锁文件、依赖检查都无法区分；生产验收也容易“装到旧包但版本相同”。提升到 0.2.0 并从应用侧依赖 `>=0.2.0,<0.3` 是最小、最清晰的修复。

### 3.4 旧环境处置表

| 旧对象 | 处置时机 | 动作 | 新对应 |
|---|---|---|---|
| conda env `optitek`（3.10.22） | 新开发/生产验收通过后 | 退役；可先保留几天作回退，再 `conda env remove -n optitek` | 开发 uv env `optitek-project` |
| `ProdSimuForOptitek\.venv_prod` | 新生产验收通过后 | 删除；此前可保留作旧版对照 | 生产模拟 uv env `optitek-prod-sim`（wheel-only） |
| `optitek\venv` | 备份确认后即可 | 删除（无解释器/不完整，无法修复） | 无 |
| `optitek.egg-info`、`__pycache__` | 迁移时 | 清理，不提交 | 构建产物由 `uv build` 生成 |
| conda env `optics` | 保留 | 不动；不往里装本项目 pins | 无（通用环境） |
| conda base / 系统 Python 3.14 / uv 自带的 3.14.10 | 保留 | 不动；本项目显式使用 3.13 | 无 |
| `003-Workspace\site-packages` | 不在本次范围 | 保留内容；后续改名/移出并检查其他项目引用 | 无 |
| `envs\-p` | 可清理 | 空目录，删除 | 无 |
| 旧 GitHub 仓库 `yimencc/optitek` | 新仓库上线后 | 归档；保留历史；README 指向新仓库 | 新根仓库 `OptitekProject` |

**顺序要求**：先备份/冻结 → 新环境构建并验收 → 生产模拟验收 → 再删旧环境/旧目录。不要在验收前删除 `optics`、旧 `.venv_prod` 或旧 conda `optitek`。

### 3.5 云同步与系统环境注意事项

- 项目代码位于 `H:\Huawei Drive\`，环境/缓存不要放进去；推荐直接放 `C:\Users\chenc\envs\`。
- 由于代码仓库本身也在同步目录，执行 Git 迁移前先确认华为云同步完成；不要在两台机器上同时改写仓库或搬移目录，避免同步冲突/半同步状态。
- 旧 `optitek\venv` 的 0 字节 wheel/空目录与同步/拷贝中断特征一致；即使根因不完全是同步，环境不进同步区也是稳妥做法。
- `conda` 不在 PATH，`auto_activate_base: false`；不要依赖“打开终端就自动有正确 Python”。统一使用 `uv run` / `scripts\*.ps1` / 显式 venv 路径。
- 若仍需 conda 做其他事：用 `C:\Users\chenc\miniconda3\Scripts\conda.exe` 全路径，或执行 `conda init powershell`；但不要用 base/optics 的环境来跑本项目。
- IDE（VS Code/PyCharm）指向 `C:\Users\chenc\envs\optitek-project\Scripts\python.exe`；不要指向系统 3.14 或旧 conda `optitek`。

---

## 4. 代码与配置改造

### 4.1 根 `pyproject.toml`（虚拟工作区）

```toml
# OptitekProject workspace root — nothing is published from here.
[tool.uv.workspace]
members = ["optitek", "optitek-sim"]   # 最终目标；Phase 1 实际为 ["optitek"]，Phase 2 加入 optitek-sim

[dependency-groups]
dev = ["pytest>=9,<10", "build>=1.5,<2", "setuptools>=77,<85"]

[tool.uv]
# 迁移期保持现有运行时版本；升级依赖时另开任务。
constraint-dependencies = [
  "numpy==2.2.6",
  "scipy==1.15.3",
  "scikit-image==0.25.2",
  "pillow==12.3.0",
  "tifffile==2025.5.10",
  "imageio==2.38.0",
  "networkx==3.4.2",
  "lazy-loader==0.6",
  "packaging==26.3",
]

[tool.pytest.ini_options]
testpaths = ["optitek-lib/tests", "optitek-sim/tests"]   # Phase 1 实际仅 optitek-lib/tests；Phase 2 追加
addopts = "-ra"
```

- 原型验证：虚拟根（无 `[project]`）+ workspace members + root dev group + pytest 配置可用。
- 如某些工具/CI 要求根是普通项目，可把根改成仅含元数据的 meta-package（`name="optitek-project"`, `version="0.0.0"`, 无源码），不影响 workspace；当前不必要。
- **构建后端选择**：本方案示例沿用原项目的 `setuptools>=77`（兼容性最好，外部 `pip`/CI 都能构建）。原型为规避受限沙箱下的构建缓存问题，实际使用了 uv 自带的 `uv_build`（`requires = ["uv_build>=0.13.9,<0.14.0"]`，`build-backend = "uv_build"`）并成功构建；若你希望构建阶段尽量少联网、且能接受构建机带 uv 0.13.x，可改用 `uv_build`。两种后端都已实际构建成功，发布元数据（Requires-Dist / Requires-Python / License-Expression）正确；选择一种即可，不要混用。采用 setuptools 时，离线构建依赖 dev 组里的 setuptools 并加 `--no-build-isolation`（见 3.2）。

### 4.2 `optitek-lib/pyproject.toml`

```toml
[build-system]
requires = ["setuptools>=77"]
build-backend = "setuptools.build_meta"

[project]
name = "optitek"
version = "0.2.0"
description = "Basic toolkit for optics research"
readme = "README.md"
license = "MIT"
license-files = ["LICENSE"]
authors = [{ name = "Chen Chao", email = "chenchaobg@163.com" }]
requires-python = ">=3.12,<3.14"
dependencies = [
  "numpy>=2.2,<3",
  "scikit-image>=0.25,<1",
]

[tool.setuptools]
# 浅布局：项目根下直接是 Python 包 optitek/；tests/ 不进 wheel
packages = ["optitek"]
```

`io.py` 保持现有实现/桩不变（本次不实现业务），但：

- 保留 `from skimage.io import imread, imsave` 与 6 个函数；
- 保持“import 时无副作用”：把原有打印放在 `if __name__ == "__main__":` 内（旧生产版是在 import 时直接打印，这是要避免的行为）；
- `__init__.py` 暴露 `__version__`。
- 复用原型测试时，注意原型里的 `test_io.py` / `test_smoke.py` 硬编码了 `0.1.0`；正式版本改为 **0.2.0** 后应同步修改，或改为从包 `__version__`/元数据动态取值。

### 4.3 `optitek-sim/pyproject.toml`

```toml
[build-system]
requires = ["setuptools>=77"]
build-backend = "setuptools.build_meta"

[project]
name = "prodsimu"
version = "0.1.0"
description = "Production simulation application built on optitek"
readme = "README.md"
requires-python = ">=3.12,<3.14"
dependencies = ["optitek>=0.2.0,<0.3"]

[project.scripts]
prodsimu = "prodsimu.cli:main"

[tool.uv.sources]
optitek = { workspace = true }

[tool.setuptools]
# 浅布局：项目根下直接是 Python 包 prodsimu/；tests/ 不进 wheel
packages = ["prodsimu"]
```

- **关键点**：`[tool.uv.sources]` 只用于开发解析；构建出的 `prodsimu` wheel 元数据必须是 `Requires-Dist: optitek>=0.2.0,<0.3`，不能包含路径/workspace/editable 引用。原型已验证（`prodsimu` wheel 的 `Requires-Dist: optitek>=0.1.0`，无路径源）。
- 建议保留 `optitek-sim/main.py` 作为兼容入口：

```python
from prodsimu.cli import main

if __name__ == "__main__":
    raise SystemExit(main())
```

- 注意：`main.py` 位于 Python 包目录之外（应用子项目根下），**不会进入 wheel**，只保留“源码目录里 `python main.py`”的旧习惯；安装后的生产/第三方环境统一用 `prodsimu` 或 `python -m prodsimu`。生产验收也以安装后的命令为准，不依赖 `main.py`。
- `prodsimu.cli` 建议提供两种模式（原型已有实现，可简化）：
  - 默认 `python -m prodsimu`：导入 `optitek.io`，检查新 API 是否存在，调用当前桩并打印位置/版本（迁移期护栏）。
  - `--verify-install`：**生产验收专用**，要求：
    - `optitek`、`optitek.io`、`prodsimu` 的 `__file__` 都在当前 venv 的 `site-packages` 下；
    - 两个 distribution 元数据存在，且不是 editable（`direct_url.json` 中无 editable）；
    - `optitek.__version__` 与已安装元数据一致，`prodsimu.__version__` 与已安装元数据一致；
    - `optitek.io` 具备预期的 6 个函数（旧 0.1.0 没有这些函数，因此必然失败）。
- `build-wheels.ps1` 负责校验 wheel 的 `Requires-Dist` / `Requires-Python` / `License-Expression`；`--verify-install` 负责校验运行时来源与版本。两者互补，都需要在验收中执行。
- 迁移期默认 smoke 可以调用桩并预期 `NotImplementedError`；**实现 io 后应改为真实读写测试**，不要把“永远抛 NotImplementedError”固化成长期断言。

### 4.4 脚本

| 脚本 | 职责 |
|---|---|
| `scripts\use-env.ps1` | 供 `. .\scripts\use-env.ps1` 点源使用：设置当前会话的 `UV_PROJECT_ENVIRONMENT`（默认 `%USERPROFILE%\envs\optitek-project`，可用 `-EnvDir` 覆盖） |
| `scripts\run.ps1` | 统一执行入口：设置 `UV_PROJECT_ENVIRONMENT` 后转发给 `uv run`（例如 `.\scripts\run.ps1 pytest -q`），避免手动 `uv run` 落进仓库 `.venv` |
| `scripts\bootstrap.ps1` | 参数 `-PythonVersion 3.13`、`-EnvDir`（默认外部 env）；`uv python install`；`uv sync --all-packages --locked`；`uv run pytest`；打印解释器路径/版本；若发现仓库内存在 `.venv` 而使用外部 env，给出警告 |
| `scripts\build-wheels.ps1` | 设置项目 env；用 dev 组里的 setuptools 执行 `uv build --all-packages --no-build-isolation --python <dev env python> --out-dir artifacts\dist --clear`；执行 `uv export --frozen --no-dev --no-emit-workspace --no-hashes --output-file artifacts\dist\constraints.txt` 供生产使用（wheel 元数据用独立脚本/验收命令核对） |
| `scripts\verify-prod.ps1` | 参数 `-PythonVersion 3.13`、`-EnvDir`（默认 `%USERPROFILE%\envs\optitek-prod-sim`）、`-DevEnvDir`、`-OutDir`、`-Recreate`、`-StaleCheck`；先调用 `build-wheels.ps1`；仅当显式 `-Recreate` 且路径通过安全校验时清空 EnvDir；`uv venv`；**以显式路径 + `--constraint artifacts\dist\constraints.txt`** 安装两个本地 wheel；在 `artifacts/`（中性目录）中运行 `prodsimu --verify-install`；输出路径/依赖版本；`-StaleCheck` 时构建旧式 0.1.0 fixture 到临时 venv 并断言验收失败；成功时显式 `exit 0` |

要点：

- 脚本必须显式设置 `UV_PROJECT_ENVIRONMENT`（开发）或使用 `--python`/显式 env（生产），避免落到默认系统 Python 3.14 或错误 `.venv`。由于该变量只对当前进程有效，手动命令行请用 `use-env.ps1` 或 `run.ps1`；否则 `uv run` 会新建仓库内 `.venv`，与外部 env 形成双环境。
- 脚本默认路径建议从 `$env:USERPROFILE` 推导（如 `Join-Path $env:USERPROFILE 'envs\optitek-project'`），当前机器即 `C:\Users\chenc\envs\...`；换机/换账户时只需改参数，不要把用户名硬编码进仓库。
- 生产脚本只在显式 `-Recreate` 时清空 `EnvDir`；`EnvDir` 必须通过安全校验（绝对路径、位于用户 env 根或 `RUNNER_TEMP` 之下、不是根目录/用户目录/仓库根）后才允许删除。
- 若网络慢，可在会话中设置 `UV_DEFAULT_INDEX` / 代理指向可用镜像；这类配置只放本机环境，不进仓库。
- 生产安装的运行时依赖按 `uv export` 的 constraints 解析；完全离线的 wheelhouse 模式可在后续加固，当前脚本未实现 `-Wheelhouse`。
- **旧版拒绝纳入自动化**：`verify-prod.ps1 -StaleCheck` 在临时 venv 中安装旧式 0.1.0（可用固定旧提交，或用 `optitek-sim/tests/fixtures/stale_optitek` 的最小旧式包模拟），再安装新 `prodsimu` wheel（`--no-deps`），断言 `prodsimu --verify-install` 退出码非 0 且提示缺少 API/版本。真实旧 0.1.0 的拒绝已在本会话手工验证；CI 至少跑 fixture 版本。

### 4.5 CI（建议）

GitHub Actions 示例（仓库上线后启用；**CI 调用仓库脚本**，避免 CI 与本地两套命令漂移）：

```yaml
name: ci
on: [push, pull_request]

jobs:
  test:
    strategy:
      fail-fast: false
      matrix:
        python-version: ["3.13", "3.12"]
    runs-on: windows-latest
    env:
      # 如直接调用 uv 命令，用它指定矩阵版本；脚本参数也会覆盖
      UV_PYTHON: ${{ matrix.python-version }}
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v6
        with:
          version: "0.13.9"
          enable-cache: true
      - run: pwsh -File scripts\bootstrap.ps1 -PythonVersion ${{ matrix.python-version }}
      - run: pwsh -File scripts\build-wheels.ps1

  prod-verify:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v6
        with:
          version: "0.13.9"
      - run: pwsh -File scripts\verify-prod.ps1 -PythonVersion 3.13 -EnvDir "$env:RUNNER_TEMP\optitek-prod-sim" -Recreate -StaleCheck
```

- CI 直接调用 `bootstrap.ps1` / `build-wheels.ps1` / `verify-prod.ps1`，所以脚本本身在每次 CI 被验证；`bootstrap.ps1 -PythonVersion` 负责切换 3.12/3.13（否则会一直按 `.python-version` 用 3.13）。`verify-prod.ps1` 在临时 env 中装本地 wheel + lock 导出的 constraints，并跑 `-StaleCheck`。
- 示例仅在 `windows-latest` 运行（与当前部署一致）。库是纯 Python、依赖均有跨平台 wheel；若未来需要 Linux 部署，再加 `ubuntu-latest` 矩阵并验证，当前不声称已跨平台验证。
- 发布 job 可另加：打 tag 时构建并上传 `optitek`/`prodsimu` wheel、sdist 到 GitHub Release；若发布到 PyPI/私有索引，使用 Trusted Publishing/令牌。
- 备注：以上 action 版本与 uv 版本在落地时按当前可用版本调整；`setup-uv` 版本号仅示例。

### 4.6 文档与杂项整理

- `optitek备忘.md` → `docs/development-notes.md`（更新环境章节：uv、外部 env、开发/生产流程；删除 `venv_dev`/`venv_prod` 旧说法）。
- `todo.txt` → `docs/roadmap.md`（或合并进 README 的 Roadmap）。
- `文件输出指令.md`：不是项目技术文档，移出仓库/归档到本地笔记；不要进入库发布包。
- `tode.txt`：删除（拼写错误，已在暂存区删除）。
- 根 `README.md`：套件定位、结构、快速开始、环境要求、发布/验收、旧仓库迁移说明。
- `docs/environments.md`：记录环境路径、Python 版本、uv 版本、UV_PROJECT_ENVIRONMENT、旧环境处置、故障排查（3.14 误用、conda 不在 PATH、旧 0.1.0 怎么识别）。
- `.gitignore`：`.venv*`、`artifacts/`、`dist/`、`build/`、`*.egg-info/`、`__pycache__/`、`.pytest_cache/`、`_uv-cache*/` 等；确保不忽略 `uv.lock`。
- 旧版拒绝 fixture：`optitek-sim/tests/fixtures/stale_optitek/`（最小旧式 0.1.0：无 `__version__`、无 6 个函数），由 `verify-prod.ps1 -StaleCheck` 使用；不要把它打进正式 wheel。

### 4.7 发布与消费方式

- **推荐**：库发布 wheel/sdist（GitHub Release 或私有/PyPI）；生产模拟从 `artifacts\dist` 或 Release 安装指定版本 wheel。
- 发布目标建议先定 **GitHub Release**（内部/个人使用足够）；审查时查询 PyPI 上 `optitek`、`prodsimu` 均未占用（404），若要走 PyPI，发布前再次确认名称并配置 Trusted Publishing；私有索引亦可。无论哪种，生产验收都以 wheel + lock 导出的 constraints 为准。
- 不再把裸 `pip install git+https://github.com/yimencc/optitek.git` 当作生产安装方式；现在该 URL 指向 monorepo 根。如必须 Git 安装，使用固定 tag + 子目录：
  ```text
  pip install "git+https://github.com/yimencc/optitek.git@optitek-v0.2.0#subdirectory=optitek-lib"
  ```
  但生产验收仍以 wheel 为准。
- 标签：`optitek-v0.2.0`、`prodsimu-v0.1.0`；版本由包内 `version` 管理，tag 与之对应。
- 远端使用既有 `https://github.com/yimencc/optitek`（用户确认）；不新建仓库、不归档。建议在该仓库启用 `main` 分支保护（PR/CI）、明确 release tag 权限；`release.yml` 监听 `optitek-v*` / `prodsimu-v*`。

---

## 5. 迁移步骤

> 以下命令以 PowerShell 为例。**在正常用户终端执行**，不要在受限/临时环境中做删除操作。`H:` 路径含空格，均已加引号。  
> 预计：备份/冻结 0.5h；仓库搭建/搬移 1–2h；环境与生产验收 0.5–1h；CI/发布/清理 1–2h。

### Phase 0：备份与冻结（必须）

```powershell
$ws   = 'H:\Huawei Drive\003-Workspace'
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
# 备份先落本地 C:（不依赖云同步）；需要时再复制一份到 004-Archives
$backup = "C:\Users\chenc\Backups\optitek-pre-monorepo-$stamp"
New-Item -ItemType Directory -Path $backup -Force | Out-Null

# 1) 代码备份（排除环境与产物；robocopy 返回 0–7 均为成功）
robocopy "$ws\optitek" "$backup\optitek" /E /XD venv .git __pycache__ optitek.egg-info
robocopy "$ws\ProdSimuForOptitek" "$backup\ProdSimuForOptitek" /E /XD .venv_prod

# 2) 环境清单备份（可复现当前环境）
& 'C:\Users\chenc\miniconda3\envs\optitek\python.exe' -m pip freeze > "$backup\env-optitek-freeze.txt"
& "$ws\ProdSimuForOptitek\.venv_prod\Scripts\python.exe" -m pip freeze > "$backup\env-prod-freeze.txt"
```

冻结 `optitek` 工作树：

```powershell
Set-Location "$ws\optitek"
git status --short
git diff HEAD --stat
git add -A
git commit -m "chore: snapshot working tree before monorepo migration"
git status --short          # 应为空
git bundle create "$backup\optitek-history.bundle" --all
git bundle verify "$backup\optitek-history.bundle"
git clone "$backup\optitek-history.bundle" "$backup\bundle-verify"   # 验证备份可克隆

# 可选：把快照推到旧仓库的一个备份分支，便于远端留档
# git push origin HEAD:refs/heads/pre-monorepo-snapshot
```

说明：

- 这一步会把暂存/未暂存的文档、删除 `tode.txt`、新增 `todo.txt` 都收进快照提交；之后在 monorepo 里再整理文档。若你希望 `文件输出指令.md` 完全不进快照，可先把它移出仓库再 `git add -A`（之后 Phase 1 的 `git rm` 跳过该文件）。
- `git bundle` 是完整历史备份；已用 `bundle verify` + 试克隆确认可恢复。它和工作树备份都在本地 `C:\Users\chenc\Backups\`（不依赖 H: 云同步）；需要长期归档时再复制到 `004-Archives`。
- 旧 `ProdSimuForOptitek` 无 Git，备份目录就是它的“历史起点”。

**回退点**：到此为止，原工作树内容与原环境未被改动；只在 `optitek` 仓库新增了快照提交，并有完整备份/bundle。任何后续问题都可保留旧目录继续工作。

### 5.1 Phase 0 执行记录（2026-12-16 完成）

- **备份目录**：`C:\Users\chenc\Backups\optitek-pre-monorepo-20261216-143458`
  - `optitek/`：9 个工作文件（排除 `venv`、`.git`、`__pycache__`、`optitek.egg-info`）；
  - `ProdSimuForOptitek/`：1 个文件（排除 `.venv_prod`）；
  - 环境清单：`env-optitek-freeze.txt`（29 行）、`env-prod-freeze.txt`（2 行，证实旧生产为 `optitek@23911c9` + numpy 2.2.6）；
  - 快照前证据：`git-status-before-snapshot.txt`、`working-tree-before-snapshot.diff`（10,947 字节）、`git-head-before-snapshot.txt`、`git-log-before-snapshot.txt`；
  - 备份总大小约 0.05 MB；源/备份文件数均为 9 与 1，关键文件（`io.py` 456B、`pyproject.toml` 1147B、`main.py` 66B）已核对。
- **快照提交**：`optitek` 仓库 `main` 新增 `f84e718e89fe856fad4c78c4b591259a9c0640a2`（`chore: snapshot working tree before monorepo migration`），父提交 `23911c9`；5 files changed, 319 insertions(+), 2 deletions(-)；现工作树干净，`main...origin/main [ahead 1]`，**未推送远端**。
  - 注：首次 `git commit` 因旧 `COMMIT_EDITMSG` 状态报 Permission denied；删除该临时消息文件后重试成功，提交内容与工作树一致（快照后 `git status` 干净）。
- **历史 bundle**：`C:\Users\chenc\Backups\optitek-pre-monorepo-20261216-143458\optitek-history.bundle`（10,293 字节，SHA256 `6CFFC37972C4E699542EC7E2F2243972788B554ABF89B13DB41A2CA1CFB9507F`）。
  - `git bundle verify`：OK，记录完整历史（4 refs：`main`、`origin/main`、`origin/HEAD`、`HEAD`）；
  - 试克隆到 `bundle-verify/`：成功，`git log` 显示 `f84e718` → `23911c9` → `25f8240` → `54c4d01` → `6d61c18`，`git status` 干净；关键文件（`io.py` 456B、notes、todo、`文件输出指令.md`）存在。
- **（Phase 0 完成时）尚未执行**：Phase 1 根目录 `OptitekProject`、subtree 导入、应用目录 `optitek-sim/`、新环境/依赖安装、旧环境清理、远端推送/归档。原项目工作树内容与原环境未被改动。**Phase 1 已于 2026-12-23 完成，见 5.2。**

### 5.2 Phase 1 执行记录（2026-12-23 完成）

- **根仓库**：`H:\Huawei Drive\003-Workspace\OptitekProject`，当前提交链：
  - `a0b4cd6` `chore: initialize OptitekProject workspace`（根配置/文档/脚本；12 files）
  - `38be368` `Add 'optitek/' from commit 'f84e718...'`（subtree 合并；带原 4 提交 + 快照提交）
  - `1b4da27` `refactor(optitek): adopt shallow layout and workspace packaging`（文档归位、包元数据、测试）
  - 后续 `docs: record Phase 1 completion` 提交本记录并更新 `docs/migration-plan.md`。
- **导入结果**：`optitek-lib/optitek/io.py`、`optitek-lib/pyproject.toml` 等位于 `OptitekProject/optitek-lib/`；原 4 个提交 + 快照 `f84e718` 完整保留，无嵌套 `.git`；`optitek` 历史可通过 `git log -- optitek` 查看。
- **文档整理**：
  - `optitek-lib/optitek备忘.md` → `docs/development-notes.md`（顶部加归档说明，指向新环境/迁移文档）；
  - `optitek-lib/todo.txt` → `docs/roadmap.md`（顶部加当前 0.2.0 状态）；
  - `optitek-lib/文件输出指令.md` 从当前树移除（快照历史与备份中仍保留）；
  - 删除 `optitek-lib/.gitignore`，统一使用根 `.gitignore`；根 `.gitignore` 覆盖 `.venv*`、`artifacts/`、`__pycache__/`、`*.egg-info/` 等，且不忽略 `uv.lock`。
- **库改造**：
  - `optitek-lib/pyproject.toml`：版本 **0.2.0**；`requires-python = ">=3.12,<3.14"`；`license = "MIT"` + `license-files`；直接依赖 `numpy>=2.2,<3`、`scikit-image>=0.25,<1`；setuptools 浅布局 `packages = ["optitek"]`；
  - `optitek-lib/optitek/__init__.py`：`__version__ = "0.2.0"`；
  - `optitek-lib/README.md` 更新；新增 `optitek-lib/tests/test_io.py`（9 个测试，覆盖版本、6 个桩、导入、import 无副作用）；
  - 根 `pyproject.toml`：virtual workspace（Phase 1 仅 `members = ["optitek"]`；Phase 2 加 `optitek-sim`）、dev 组、迁移期 constraints、pytest 配置；
  - 新增 `scripts/use-env.ps1`、`run.ps1`、`bootstrap.ps1`、`build-wheels.ps1`；`verify-prod.ps1` 待 Phase 2/3。
- **文档/配置**：根 `README.md`、`docs/architecture.md`、`docs/environments.md`、`.python-version`（3.13）、`LICENSE`；`docs/migration-plan.md` 随本记录更新。
- **验证**（未创建新环境）：
  - `pyproject.toml` / `optitek-lib/pyproject.toml` 用 Python `tomllib` 解析通过；
  - `py_compile` 通过（`io.py`、`__init__.py`、`test_io.py`）；
  - 用现有 `conda optitek` 的 Python + `PYTHONPATH=OptitekProject/optitek` 导入：版本 0.2.0，`__file__` 指向新仓库，6 个桩均在；
  - 用现有 `envs\optics` 的 pytest + `envs\optitek` 的 numpy/scipy/skimage（PYTHONPATH 混合）跑 `optitek-lib/tests`：**9 passed**。这不是完整 uv 3.13 环境验收，Phase 3 会重跑。
  - 两次提交首次均因 H: 上旧 `.git/COMMIT_EDITMSG` 权限报错；删除该临时文件后重试成功（同 Phase 0）。Git 操作建议在华为云同步空闲时进行。
- **（Phase 1 完成时）未执行**：`optitek-sim/` 应用、`uv.lock`/Python 3.13 环境、生产 wheel 验收、旧环境清理、远端推送/归档。`ProdSimuForOptitek` 与旧 `.venv_prod` 保持原样。**Phase 2 已于 2026-12-23 完成，见 5.3。**

### 5.3 Phase 2 执行记录（2026-12-23 完成）

- **应用子项目**：`H:\Huawei Drive\003-Workspace\OptitekProject\optitek-sim\`
  - `prodsimu/`：`__init__.py`（`__version__ = "0.1.0"`）、`__main__.py`、`cli.py`；
  - `pyproject.toml`：`name = "prodsimu"`、`version = "0.1.0"`、`requires-python = ">=3.12,<3.14"`、`dependencies = ["optitek>=0.2.0,<0.3"]`、console script `prodsimu = "prodsimu.cli:main"`、`[tool.uv.sources] optitek = { workspace = true }`、setuptools 浅布局 `packages = ["prodsimu"]`；
  - `main.py`：仅源码兼容 shim（不进入 wheel）；`README.md`。
- **CLI**：默认 smoke（调用 6 个桩并打印 `SMOKE OK`）；`--verify-install` 检查 `optitek`/`optitek.io`/`prodsimu` 的 `site-packages` 来源、非 editable、两包元数据存在、`optitek.__version__` 与 `prodsimu.__version__` 均匹配已安装元数据、6 个 API 存在。源码/editable 环境下按设计失败。
- **测试与 fixture**：
  - `optitek-sim/tests/test_smoke.py`（5 个测试：版本、smoke、console script 声明、源码模式拒绝 `--verify-install`、stale fixture 形状）；
  - `optitek-sim/tests/fixtures/stale_optitek/`：最小旧式 `optitek 0.1.0`（无 `__version__`、无 io API、无运行时依赖），供 Phase 3 `-StaleCheck` 使用，不进入 wheel。
- **workspace 更新**：根 `pyproject.toml` 的 `members = ["optitek", "optitek-sim"]`、`testpaths = ["optitek-lib/tests", "optitek-sim/tests"]`；根 README、`docs/architecture.md`、`docs/environments.md` 更新到 Phase 2 状态。
- **提交**：`0bacdbd` `feat(optitek-sim): add production simulation application`（15 files, +430/-15）；后续 `docs: record Phase 2 completion` 提交本记录与 `docs/migration-plan.md`。
- **验证（未创建新环境）**：
  - 4 个相关 `pyproject.toml`（根、库、应用、stale fixture）均通过 `tomllib` 解析；
  - 应用/库/fixture 的 Python 文件 `py_compile` 通过；
  - 用现有 `conda optitek` + `PYTHONPATH` 指向新库/应用，`python -m prodsimu` 输出 `prodsimu 0.1.0`、`optitek version: 0.2.0`、`SMOKE OK`；`python main.py` 同样可运行；
  - 源码模式下 `python -m prodsimu --verify-install` 正确返回 1，并列出“不在 site-packages/editable/元数据缺失/版本不一致”等原因；
  - 用现有 `envs\optics` pytest + `envs\optitek` 依赖（PYTHONPATH 混合）运行库 + 应用测试：**14 passed**（9 + 5）。这不是完整 uv 3.13 环境验收，Phase 3 会重跑。
- **未执行**：`scripts\verify-prod.ps1`（Phase 3 添加并执行）、`uv.lock`、Python 3.13 外部环境、wheel 构建与干净生产验收、旧环境清理、远端推送/归档。`ProdSimuForOptitek` 与旧 `.venv_prod` 保持原样。

### 5.4 Phase 3 执行记录（2026-12-23 完成）

- **Python 3.13**：`uv python install 3.13` → CPython **3.13.18**（uv-managed，位于 `C:\Users\chenc\AppData\Roaming\uv\python\`）。
- **开发环境**：`C:\Users\chenc\envs\optitek-project`（Python 3.13.18）；`uv sync --all-packages` 解析 19 个包，耗时约 4m53s（首次下载 numpy/scipy/scikit-image 等）；19 个包全部符合镜像/约束，其中 `numpy 2.2.6`、`scipy 1.15.3`、`scikit-image 0.25.2`、`pillow 12.3.0` 等与迁移约束一致。
- **锁文件**：`uv.lock`（最终 41,046 字节，SHA256 `2334C863F0FCCA28871DF512173065C8358AD725CD410738D0A68CB5A366D382`；库目录改名后已重新生成并更新 editable 路径），包含 `imageio/lazy-loader/networkx/numpy/packaging/pillow/scikit-image/scipy/tifffile` 的约束版本与 dev 组（pytest/build/setuptools）；已提交。
- **测试**：`scripts\run.ps1 pytest -q` → **14 passed**（库 9 + 应用 5）。
  - 首次 `bootstrap.ps1` 出现 1 个失败：应用 smoke 子进程从仓库根运行时，当时的 `optitek/` 子项目目录作为命名空间包遮住了 editable 库，导致 `optitek.__version__` 缺失；先把测试子进程 cwd 改为 `optitek-sim/`，随后把库子项目目录重命名为 `optitek-lib/` 彻底消除冲突（见下）。生产 wheel 环境不受影响。
  - 另外，未设置 `UV_PROJECT_ENVIRONMENT` 的裸 `uv run prodsimu` 曾在仓库内创建 `.venv`；已删除，并改用 `scripts\run.ps1` / `use-env.ps1`。
- **构建**：`scripts\build-wheels.ps1` 需要显式 `--python <dev env>`（否则 `uv build --no-build-isolation` 未命中 dev 环境的 setuptools）；已修正脚本。产物：`optitek-0.2.0-py3-none-any.whl`（2,945B）、`prodsimu-0.1.0-py3-none-any.whl`（5,100B）、对应 sdist、`constraints.txt`（646B）。
- **wheel 元数据**：
  - `optitek`：`License-Expression: MIT`、`Requires-Python: <3.14,>=3.12`、`Requires-Dist: numpy<3,>=2.2`、`scikit-image<1,>=0.25`；
  - `prodsimu`：`Requires-Python: <3.14,>=3.12`、`Requires-Dist: optitek<0.3,>=0.2.0`（无路径/editable 源）。
- **生产验收**：新增并执行 `scripts\verify-prod.ps1 -Recreate -StaleCheck`，退出码 **0**：
  - 生产环境：`C:\Users\chenc\envs\optitek-prod-sim`（Python 3.13.18，干净 venv）；
  - 仅从 `artifacts\dist` 安装两个本地 wheel + lock 导出的 constraints；安装 11 个包；
  - `prodsimu --verify-install` → `INSTALL VERIFIED`；`optitek.__file__` / `prodsimu.__file__` 均位于 prod venv 的 `site-packages`；实际版本 `numpy 2.2.6 / scipy 1.15.3 / skimage 0.25.2` 与 lock 一致；
  - stale fixture（旧式 `optitek 0.1.0`）在临时 venv 中被拒绝：`INSTALL VERIFICATION FAILED`，缺少 6 个 API、无 `__version__`；日志 `artifacts\stale-check.log`；
  - 完整日志 `artifacts\verify-prod.log`。
- **未执行 / 保持原样**：Phase 4 的 CI/发布、旧环境清理、旧仓库归档、远端推送均未做。旧 conda `optitek`、旧 `.venv_prod`、坏 `optitek\venv` 均未动；`ProdSimuForOptitek` 未动；根仓库仍无远端。
- **提交**：`6e5613a` `feat(phase3): lock workspace and add production verification`（8 files, +512/-14；含 `uv.lock`、`scripts\verify-prod.ps1`、`build-wheels.ps1` 修正、测试 cwd 修正、README/docs 更新）；后续 `docs: record Phase 3 completion` 提交本记录与 `docs/migration-plan.md`。
- **Phase 3 结构修正（命名空间冲突）**：`git mv optitek optitek-lib`，包名/版本/历史不变；根 `pyproject.toml` 的 `members`、`testpaths`、`uv.lock` 中的 editable 路径同步更新；`uv lock` 重新生成（19 packages）；实测仓库根 `python -c "import optitek"` 与 `python -m prodsimu` 均正常、14 tests passed、`verify-prod.ps1 -Recreate -StaleCheck` 仍退出 0。提交：`7c7c259` `refactor(phase3): rename library subproject to optitek-lib`（13 files, +19/-22）。Phase 1/2 记录中的路径已按最终布局写成 `optitek-lib/`；历史提交 `38be368` 的消息仍是 `Add 'optitek/'`，由 `7c7c259` 完成重命名。

### 5.5 Phase 4 执行记录（2026-12-23 完成）

- **CI / 发布自动化**：
  - `.github/workflows/ci.yml`：`test` 矩阵（Python 3.13/3.12）调用 `scripts\bootstrap.ps1` + `scripts\build-wheels.ps1`；`prod-verify` job 调用 `scripts\verify-prod.ps1 -Recreate -StaleCheck`；
  - `.github/workflows/release.yml`：tag `optitek-v*` / `prodsimu-v*` 触发构建、生产验收并发布 wheel/sdist/constraints 到 GitHub Release；
  - `CHANGELOG.md`：记录 `optitek 0.2.0`、`prodsimu 0.1.0`、发布产物与 tag 策略；
  - 两个 workflow YAML 已用 PyYAML 解析通过；提交 `d79aeb9` `chore(phase4): add CI/release workflows and changelog`。
- **旧环境清理**：
  - conda env `optitek`（3.10.22）：`conda env remove` 因 Anaconda 频道 ToS 提示失败；**未接受任何 ToS**，直接删除环境目录 `C:\Users\chenc\miniconda3\envs\optitek`（约 419MB）。conda 现在只列 base + `optics`；
  - `C:\Users\chenc\miniconda3\envs\-p` 空目录：已删除；
  - `ProdSimuForOptitek\.venv_prod`：已删除；`optitek\venv`（坏环境）：已删除；
  - 保留：conda `optics`、base、系统 Python 3.14、uv 自带 3.14.10、`003-Workspace\site-packages`（未动，仍为历史代码目录）。
- **旧目录归档**：`003-Workspace\optitek`、`003-Workspace\ProdSimuForOptitek` 已移动到：
  `H:\Huawei Drive\004-Archives\optitek-pre-monorepo-20261216-143458\`（`optitek/` 与 `ProdSimuForOptitek/`）。`003-Workspace` 下现只剩 `OptitekProject`、方案文件、其他项目及 `site-packages`。
- **清理后验证**：
  - 根仓库 `git status` clean；
  - `scripts\run.ps1 pytest -q`：**14 passed**；
  - `C:\Users\chenc\envs\optitek-prod-sim\Scripts\python.exe -m prodsimu --verify-install`：**INSTALL VERIFIED**；
  - dev/prod 环境均仍为 Python 3.13.18；旧源目录移除未影响新仓库。
- **远端 / 标签 / 仓库（已完成）**：
  - 用户指定复用原仓库 `https://github.com/yimencc/optitek`（其默认分支为 `main`，公开仓库）；`origin` 已从临时的 `OptitekProject.git` 改回该 URL；不再新建、不归档原仓库；
  - 直接绕过失效代理推送成功：`23911c9..747f3e4 main -> main`（fast-forward，旧历史保留）；`optitek-v0.2.0`、`prodsimu-v0.1.0` 标签已推送；
  - 远端 `main` / tags 经 `git ls-remote` 核对：`refs/heads/main` = `747f3e4`，两个 tag 均指向 `747f3e4`；
  - 推送后 GitHub Actions 结果：CI run `51274149191`（main）**success**；Release run `51274170840`（optitek-v0.2.0）、`51274171314`（prodsimu-v0.1.0）**success**；两个 GitHub Release 已创建，各含 5 个资产（两个 wheel、两个 sdist、constraints.txt）；后续文档提交 `acd2536` 已推送，其 CI 运行在验收时点进行中（代码与 `747f3e4` 相同、仅文档差异）；
  - Release 链接：`https://github.com/yimencc/optitek/releases/tag/optitek-v0.2.0`、`https://github.com/yimencc/optitek/releases/tag/prodsimu-v0.1.0`；
  - 原仓库 URL 的旧 `git+...` 安装链接现在指向 monorepo 根；README/CHANGELOG 已注明改用 release wheel 或 `@optitek-v0.2.0#subdirectory=optitek-lib`。


### Phase 1：建立根仓库并导入 `optitek` 历史

```powershell
$root = "$ws\OptitekProject"
New-Item -ItemType Directory -Path $root -Force | Out-Null
git -C $root init -b main

# 在 $root 放置根配置、README、docs、scripts、.gitignore、.python-version 等
# （按第 4 节；可先放最小骨架，后续提交补全）
Set-Location $root
git add .
git commit -m "chore: initialize OptitekProject workspace"

# 导入 optitek 历史到 optitek（已验证）
git subtree add --prefix=optitek "$ws\optitek" main
```

整理库布局：

```powershell
Set-Location $root

# 文档归位
New-Item -ItemType Directory -Path .\docs -Force | Out-Null
git mv .\optitek\optitek备忘.md .\docs\development-notes.md
git mv .\optitek\todo.txt .\docs\roadmap.md
# 文件输出指令.md：二选一
# A) 移出代码仓库（推荐；快照历史里仍可找回）：
git rm .\optitek\文件输出指令.md
# B) 若作为内部笔记保留：
# New-Item -ItemType Directory -Path .\docs\notes -Force | Out-Null
# git mv .\optitek\文件输出指令.md .\docs\notes\file-output-instructions.md
git rm .\optitek\.gitignore   # 统一用根 .gitignore；如库内有特殊规则请合并

# 说明：原库已是浅布局（optitek-lib/optitek/），无需再移动包目录。
# 更新 pyproject / README / 测试（按第 4 节）
git add -A
git commit -m "refactor(optitek): adopt shallow layout and workspace packaging"
```

**验收**：`git log --oneline --all` 能看到原 4 个提交 + 快照提交 + subtree 合并提交 + refactor 提交；`optitek` 内有历史；`git status` 干净；无嵌套 `.git`。**Phase 1 已按此完成，见 5.2。**

### Phase 2：接入应用（目录 `optitek-sim/`，包名 `prodsimu/`）

- 在应用子项目 `optitek-sim/` 创建 `pyproject.toml`、`README.md`、`main.py` shim、`prodsimu/...`（Python 包）、`tests/...`。
- 把原 `main.py` 的导入意图保留到 `prodsimu.cli`；验收逻辑参考第 4.3（原型 `prototype/apps/prodsimu` 可直接借鉴）。
- 该目录不导入旧 `.venv_prod`；不复制旧代码（旧代码只有 3 行）。
- 根 `pyproject.toml` 的 workspace members 此时包含两个包；`uv.lock` 重新生成并提交。

**验收**：目标树符合 2.2；`prodsimu` 包名/入口/依赖声明齐全。**Phase 2 已按此完成，见 5.3。**

### Phase 3：搭建新环境与生产验收（已完成，见 5.4）

```powershell
Set-Location "$ws\OptitekProject"
$env:UV_PROJECT_ENVIRONMENT = 'C:\Users\chenc\envs\optitek-project'

uv python install 3.13
uv sync --all-packages
uv run pytest
uv run python -V          # 应为 3.13.x
```

构建与生产验收：

```powershell
uv build --all-packages --out-dir artifacts\dist --clear --no-build-isolation
uv export --frozen --no-dev --no-emit-workspace --no-hashes --output-file artifacts\dist\constraints.txt

$prod = 'C:\Users\chenc\envs\optitek-prod-sim'
if ($prod -notlike 'C:\Users\chenc\envs\optitek-*') { throw "Refusing unexpected EnvDir: $prod" }
if (Test-Path -LiteralPath $prod) { Remove-Item -LiteralPath $prod -Recurse -Force }
uv venv --python 3.13 $prod
$py = Join-Path $prod 'Scripts\python.exe'
uv pip install --python $py `
  --constraint artifacts\dist\constraints.txt `
  .\artifacts\dist\optitek-0.2.0-py3-none-any.whl `
  .\artifacts\dist\prodsimu-0.1.0-py3-none-any.whl
& $py -m prodsimu --verify-install
& $py -c "import optitek; print(optitek.__file__)"
& $py -c "import numpy, scipy, skimage; print('numpy', numpy.__version__, 'scipy', scipy.__version__, 'skimage', skimage.__version__)"
```

**验收**：

- `optitek.__file__` 指向 `C:\Users\chenc\envs\optitek-prod-sim\Lib\site-packages\...`，不是 `H:` 源码。
- `prodsimu --verify-install` 返回 0；`Requires-Dist` 与 `Requires-Python` 符合 4.2/4.3；打印出的 numpy/scipy/scikit-image 版本与 `uv.lock`/constraints 一致（验证 constraints 生效）。
- **负向测试**：`verify-prod.ps1 -StaleCheck`（或手工在临时 venv 放入旧 `.venv_prod` 的 `optitek` 包，再装新 `prodsimu`）必须失败；原型已以 0.1.0 旧代码验证会失败（见附录 B）。
- 记录 `uv run pytest`、构建、安装、验收的输出到 `artifacts\reports\`（可选）。

**结果**：Phase 3 已按上述验收标准完成，实际执行使用 `scripts\bootstrap.ps1`、`scripts\build-wheels.ps1`、`scripts\verify-prod.ps1 -Recreate -StaleCheck`；成功退出码 0，证据与偏差记录见 5.4。生产验收在 `artifacts/` 中性目录运行 CLI；库子项目目录已改名为 `optitek-lib/`，根目录不再有 `optitek/` 命名空间冲突。

### Phase 4：CI、发布与清理

1. 推送新根仓库到 GitHub `OptitekProject`（或你选定的远端），启用 CI；打 tag 并发布 wheel/sdist。
2. 旧 `optitek` 仓库归档；推送 `pre-monorepo` 分支（可选）；README 指向新仓库。
3. 保留旧环境观察几天；确认无回退需求后执行：
   - 先清理 `optitek.egg-info`、`__pycache__`、`envs\-p`；
   - **先删除/退役 conda `optitek`**（它的 editable finder 指向即将移走的旧源目录；先移目录会留下“半可用”环境）：
     ```powershell
     & 'C:\Users\chenc\miniconda3\Scripts\conda.exe' env remove -n optitek -y
     ```
   - 删除旧 `optitek\venv`（或随旧仓库整体归档）；
   - 删除旧 `ProdSimuForOptitek\.venv_prod`；
   - 将旧 `optitek`、`ProdSimuForOptitek` 目录移到归档/删除（**在确认新仓库与备份可用之后**）；
   - `003-Workspace\site-packages` 暂不动；确认其他项目无引用后再改名/移出。
4. 更新所有外部入口：IDE 解释器、快捷方式、个人脚本、旧 README 中的 `git+https`/conda 激活命令。
5. 若旧仓库/旧环境需要保留作历史参照，放到 `004-Archives` 或本地备份，不要留在工作区根，避免误 import/误用。

---

## 6. 验收清单

### 6.1 迁移验收门禁

> 当前状态：Phase 0–4 的构建、环境、生产验收、历史迁移、CI/发布 workflow、清理归档与远端推送已完成（证据见 5.1–5.5 与 6.2）；GitHub Actions 的 CI/Release 运行结果以 GitHub 页面为准。

- [ ] **历史与备份**：`optitek-history.bundle` 可克隆（已 `bundle verify` + 试克隆）；旧 `optitek` 4 个提交 + 快照提交出现在新仓库 `optitek` 历史中；旧工作树改动已快照；备份有本地 C: 副本。
- [ ] **仓库结构**：根 workspace 可 `uv sync --all-packages --locked`；`optitek` 与 `prodsimu` 均有 `pyproject.toml`；无嵌套 `.git`。
- [ ] **Python 目标**：`.python-version` = 3.13；两个包 `requires-python >=3.12,<3.14`；`uv run python -V` 为 3.13.x；CI 3.12/3.13 通过。
- [ ] **依赖约束**：运行时依赖只有 `numpy`/`scikit-image`（当前实现）；开发版本由 `uv.lock` 保持、生产版本由 `uv export` constraints 保持；`build`/`pytest`/`setuptools` 不在发布 wheel 的 `Requires-Dist` 中。
- [ ] **构建**：`uv build --all-packages --no-build-isolation`（dev 组含 setuptools）生成 `optitek-0.2.0` 与 `prodsimu-0.1.0` 的 wheel + sdist；`prodsimu` wheel 无路径/editable 依赖；`optitek` wheel 的 `License-Expression: MIT`、`Requires-Python`、`Requires-Dist` 正确；无 license 弃用警告。
- [ ] **开发环境**：`uv run pytest` 全绿；`optitek`/`prodsimu` 均从 workspace editable 加载（开发环境预期）。
- [ ] **生产环境**：全新 venv 只装 `artifacts\dist` 中两个本地 wheel，运行时依赖按 `constraints.txt` 解析且版本与 `uv.lock` 一致；`optitek.__file__` 在 venv `site-packages`；`prodsimu --verify-install` 返回 0；开发/源码路径不在 `sys.path` 生效位置。
- [ ] **旧版拒绝**：旧 0.1.0 `io.py`（67B，无 6 个函数）安装后，新 `prodsimu` 的 smoke/verify 必须失败；原型已手工验证，`verify-prod.ps1 -StaleCheck` 在 CI 自动执行（fixture 至少覆盖旧 API 缺失）。
- [ ] **版本一致性**：`optitek.__version__` = 元数据 0.2.0；`prodsimu.__version__` = 0.1.0；tag 与版本对应。
- [ ] **环境位置**：按 8.1#5 的选择落地——推荐外部 `C:\Users\chenc\envs\` 且用脚本设置 `UV_PROJECT_ENVIRONMENT`；若改仓库内 `.venv`，已确认从华为云同步中排除。仓库只跟踪代码、锁、文档、脚本；`artifacts/`、`.venv*` 被忽略。
- [ ] **旧对象清理**：坏 `venv`、旧 `.venv_prod`、旧 conda `optitek` 已删除/归档；`optics`、系统 Python、base 未受影响；`site-packages` 仍为归档状态。
- [ ] **CI/发布**：CI 在干净 runner 上可通过；Release 产物可被生产模拟脚本消费；旧仓库已归档/重定向。
- [ ] **文档**：README 与 `docs/environments.md` 给出正确的 Python/uv/环境路径；旧 `pip install git+...`/conda 命令已更新；无 `venv_dev`/`venv_prod` 误导。

### 6.2 验证状态（Phase 0–3）

| 项 | 状态 | 说明 |
|---|---|---|
| uv 虚拟 workspace、root dev group、pytest 配置 | 已验证 | 根 `pyproject.toml` 解析通过；`uv sync --all-packages` 解析 19 个包；`uv run pytest` 14 passed；根下库目录为 `optitek-lib/` |
| CPython 3.13.18 + 外部开发环境 | 已验证 | dev env `C:\Users\chenc\envs\optitek-project`；uv-managed CPython 3.13.18 |
| 两个 wheel 构建（浅布局、setuptools、PEP 639） | 已验证 | `scripts\build-wheels.ps1`；`optitek 0.2.0` + `prodsimu 0.1.0` wheel/sdist；元数据见 5.4 |
| 干净生产 venv 安装（wheel + constraints） | 已验证 | prod env `C:\Users\chenc\envs\optitek-prod-sim`；11 个包；`--verify-install` 通过；版本与 lock 一致 |
| `uv export` 约束 + `--constraint` 安装命令 | 已验证 | `artifacts\dist\constraints.txt` 仅含运行时依赖；prod 安装按约束解析 |
| `UV_PROJECT_ENVIRONMENT` / 脚本入口 | 已验证 | `scripts\bootstrap.ps1`、`run.ps1`、`use-env.ps1`；裸 `uv run` 会另建 `.venv`，已记录并改用包装脚本 |
| Git 迁移链路（subtree + 历史） | 已验证 | 原 4 提交 + 快照 `f84e718` + subtree merge `38be368`；无嵌套 `.git`；Phase 1 完成 |
| `prodsimu --verify-install` 通过（wheel） | 已验证 | 两包均从 prod venv `site-packages` 加载；非 editable；元数据版本一致 |
| 旧 0.1.0 被拒绝 | 已验证 | 真实旧包与 Phase 3 stale fixture 均失败；`artifacts\stale-check.log` |
| 完整 `uv sync --all-packages` + pytest | 已验证 | Python 3.13.18；14 passed（详见 5.4） |
| 浅布局（根下 `optitek-lib/` 与 `optitek-sim/`） | 已验证 | 库/应用包均在子项目根下；构建、安装、验收通过；库目录改名后消除根命名空间冲突 |
| Python 3.13 + 现有版本 constraints | 已验证 | numpy 2.2.6 / scipy 1.15.3 / scikit-image 0.25.2 / pillow 12.3.0 等与实际环境、lock、prod 一致 |
| `uv.lock` | 已生成并提交 | 41,046 字节；SHA256 `2334C8...D382`；约束与 dev 组在 lock 中；editable 指向 `optitek-lib` / `optitek-sim` |
| editable-dev 命名空间冲突 | 已消除 | 库子项目目录改名为 `optitek-lib/`（包名仍 `optitek`）；根 `python -c "import optitek"`、`python -m prodsimu` 均正常；生产验收仍从 `artifacts/` 中性目录运行 |

---

## 7. 风险与回滚

| 风险 | 可能性 | 影响 | 缓解 |
|---|---|---|---|
| 迁移中丢失未提交改动/暂存内容 | 中 | 高 | Phase 0 快照提交 + bundle + 文件备份；先验证 `git status` 干净 |
| 旧生产环境继续被误用/“验收通过”假象 | 高（当前已发生） | 高 | 版本 bump 到 0.2.0；生产只装 wheel；`--verify-install` 检查 API/路径/editable |
| 生产依赖漂移：`uv pip` 忽略 workspace 锁，重新解析到新版 numpy/scipy/skimage | 高（若直接用 `uv pip install`） | 高 | 用 `uv export` 从 `uv.lock` 导出 constraints，`uv pip install --constraint`；验收时打印/断言实际版本；CI 自动执行 |
| 迁移同时升级 Python/依赖导致行为回归 | 中 | 中 | 目标 3.13 但迁移期用 constraints 保持现有版本；依赖升级另开任务；3.12 回退 |
| 3.13 上某个固定版本无 wheel/不兼容 | 低-中 | 中 | 落地验收门禁；失败即回退 3.12；保持 3.12 兼容矩阵 |
| PyPI/镜像网络慢导致 sync 失败 | 中（本会话已遇到） | 中 | 配置代理/镜像；预先填充 wheelhouse；CI 使用缓存；不要把“只跑通 dev import”当验收 |
| H: 云同步损坏环境/锁文件 | 中 | 中 | 环境/缓存放 C:；代码与锁文件进 Git；不把 venv 放进同步区 |
| 备份与源仓库同盘（H: 同步故障时一起丢失） | 低-中 | 高 | Phase 0 的代码备份/bundle 先放本地 `C:\Users\chenc\Backups\`；`bundle verify` + 试克隆；必要时再复制到 `004-Archives` |
| 旧 `.venv_prod` 依赖 `optics`，删除 `optics` 后坏掉 | 中 | 中 | 新生产 venv 使用独立 uv Python；旧 env 验收后直接删；不删 `optics` |
| 删旧环境/旧目录后才发现需要回退 | 低-中 | 高 | 验收前不删；保留备份、history bundle；测试新流程至少一周再清理；旧仓库归档 |
| `site-packages` 目录被误当环境/误加入 PYTHONPATH | 低 | 中 | 文档明确；不放进 monorepo；后续改名；删除任何 PYTHONPATH 引用 |
| 旧 conda `optitek` 的 editable 路径在搬移后失效，留下“半可用”环境 | 高 | 中 | 清理时先删除/退役该 env，再移走旧源目录；IDE/脚本切到新环境 |
| setuptools 离线构建失败（dev 环境无 setuptools / 未加 `--no-build-isolation`） | 中 | 中 | dev 组加入 `setuptools>=77,<85`；离线构建用 `uv build --no-build-isolation`；默认隔离构建需网络/缓存；构建脚本固化该路径 |
| `git subtree` 导入/重命名产生历史问题 | 低 | 中 | 已临时验证；导入后检查 `git log -- optitek`；失败则用 bundle/备份回退，或保留旧仓库另建新根（可接受仅丢历史） |
| 应用 wheel 带入 workspace 路径依赖 | 低 | 高 | 原型已验证 `Requires-Dist: optitek>=...` 无路径；CI 生产验收显式安装 `dist` 中的本地 wheel，避免同名包误选 |
| 旧 GitHub 安装链接继续被外部使用者使用 | 中 | 低-中 | 旧仓库 Archive + README 迁移说明；新安装文档指向 Release wheel/新仓库 tag |
| `optitek` / `prodsimu` 包名在 PyPI 已存在或不可用 | 低（审查时均 404） | 中 | 发布前再次确认；优先 GitHub Release/私有索引；本地生产验收用显式 wheel 路径，不依赖公网同名包 |
| `/site-packages`、`envs\-p`、`tode.txt` 等历史杂物造成误操作 | 中 | 低 | 逐一在文档/清理清单中标注；不在迁移脚本里碰 `site-packages` |

**回滚原则**：

1. 迁移前：备份目录 + `git bundle` + 旧环境原样保留。
2. 迁移中：每个 Phase 一个提交；失败可 `git reset --hard` 回上一提交；旧环境独立，不受新仓库影响。
3. 清理前：新仓库、新环境、生产验收、CI、Release 全部通过；旧目录/旧环境至少保留一个备份周期。
4. 若 `git subtree` 或布局重构出问题：回到 Phase 0 备份，保留旧仓库；可直接以“工作树复制 + 新根提交”方式重建（仅丢 optitek 历史，工程上可接受，但不推荐）。

---

## 8. 确认结果与下一步

### 8.1 已确认项

| 项 | 确认结果 |
|---|---|
| 根目录 | `H:\Huawei Drive\003-Workspace\OptitekProject` |
| 应用目录 | **D：`optitek-sim/`**；Python 包名/命令/import 名仍为 `prodsimu` |
| Python | **3.13**（`.python-version = 3.13`；兼容范围 `>=3.12,<3.14`） |
| 环境 | 外部环境（已创建）：开发 `C:\Users\chenc\envs\optitek-project`；生产模拟 `C:\Users\chenc\envs\optitek-prod-sim` |
| 布局 | 浅布局：`OptitekProject/optitek-lib/optitek/`、`OptitekProject/optitek-sim/prodsimu/`；不设 `packages/`、`apps/`、`src/` |
| 依赖策略 | 迁移期保留现有版本（uv constraints + lock）；生产用 lock 导出的 constraints |
| Git | `git subtree` 保留 `optitek` 历史；复用原仓库 `https://github.com/yimencc/optitek`（`main` + tags 已推送） |
| 发布/CI 默认 | 先 GitHub Release；先 Windows-only CI；`main` 保护 + tag 权限 |
| 当前执行范围 | **Phase 0–4 已完成**；CI 与两个 Release workflow 成功，Release 资产已发布 |

### 8.2 当前状态

- Phase 0 已完成：本地备份、快照提交、bundle 验证、试克隆验证，结果见 5.1。
- Phase 1 已完成：`OptitekProject` 根仓库建立（`a0b4cd6` → `38be368` → `1b4da27`），`optitek` 历史与快照完整导入；文档归位；库 0.2.0 浅布局元数据、README、9 个测试就绪；根文档/脚本/`.python-version` 就绪。详见 5.2。
- Phase 2 已完成：`optitek-sim/` 应用接入（`prodsimu` 0.1.0、CLI、`main.py` shim、5 个测试、stale fixture）；根 workspace members/testpaths 更新。详见 5.3。
- Phase 3 已完成：Python 3.13.18 外部 dev/prod 环境；`uv.lock`（41,046B）；`uv sync` 19 包；14 tests passed；`scripts\verify-prod.ps1` 加入并执行 `-Recreate -StaleCheck`（退出 0）；干净 prod venv 安装 11 包，`--verify-install` 通过；旧式 0.1.0 被拒绝；库目录重命名为 `optitek-lib/` 后重新验证全部通过。详见 5.4。
- Phase 3 代码/锁/脚本/README/docs 已提交为 `6e5613a`，库目录重命名提交为 `7c7c259`；本记录与 `docs/migration-plan.md` 随 `docs: record Phase 3 completion` 提交；根仓库仍无远端、未推送。
- Phase 4 完成：CI/release workflows、CHANGELOG、旧环境清理（conda `optitek`、`envs\-p`、`.venv_prod`、坏 `venv`）、旧目录归档到 `H:\Huawei Drive\004-Archives\optitek-pre-monorepo-20261216-143458\`；清理后 14 tests passed、prod `--verify-install` 仍通过。详见 5.5。
- 远端完成：按用户指定复用 `https://github.com/yimencc/optitek`；`main` 已推送（`747f3e4` → 文档提交 `acd2536`）；`optitek-v0.2.0`、`prodsimu-v0.1.0` 标签已推送；CI 与两个 Release workflow 均成功，Release 资产已发布；旧仓库 URL 继续作为 monorepo 仓库，不再另建/归档。

### 8.3 下一步（待确认）

1. 核对 5.5 的 Phase 4 结果（CI/release workflow、清理清单、归档路径、远端 refs、Release 资产）。
2. 可选：在 GitHub 仓库设置中启用 `main` 分支保护（PR/CI）；如希望新安装文档更醒目，可更新仓库描述/主页；旧环境已清理，`site-packages` 保持未动，备份与历史 bundle 仍在 `C:\Users\chenc\Backups\`。
3. 后续如需发布新版本：更新版本号/CHANGELOG，打 `optitek-v*` / `prodsimu-v*` tag 并推送，`release.yml` 会重新构建、验收并发布。

> 本方案已在会话工作区做了验证原型（`prototype/`，旧布局），并完成了旧环境/旧代码的拒绝验证。当前 **Phase 0–4 已完成**：monorepo 已推送到 `https://github.com/yimencc/optitek`，`main` 与两个 tag 已同步，CI 与 Release workflow 均成功并发布资产。

---

## 附录 A：关键证据

- 旧生产安装来源：`ProdSimuForOptitek\.venv_prod\Lib\site-packages\optitek-0.1.0.dist-info\direct_url.json`
  ```json
  {"url": "https://github.com/yimencc/optitek.git", "vcs_info": {"commit_id": "23911c9e9ed6d6d3e4d14cdc792d842cf3c07af9", "vcs": "git"}}
  ```
- 旧生产 `io.py`：67 字节，内容为 `import numpy as np` + 模块级 `print("numpy version info: ", np.__version__)`；当前工作树 `io.py`：456 字节，含 `skimage.io` 导入与 6 个桩函数。
- 旧生产 `METADATA`：`Requires-Dist: numpy`、`Requires-Python: >=3.8`；`.venv_prod` 的 `pip list` 仅 `numpy 2.2.6`、`optitek 0.1.0`、`pip 23.0.1`、`setuptools 79.0.1`。
- 当前开发环境：conda `optitek`（3.10.22）；`pip list` 含 32 个包；editable `direct_url.json` 为 `{"dir_info": {"editable": true}, "url": "file:///H:/Huawei%20Drive/003-Workspace/optitek"}`。
- 损坏的 `optitek\venv`：无 `pyvenv.cfg`；`Scripts` 0 个文件；`optitek-0.1.0.dist-info` 只有 `licenses/` 与 0 字节 `REQUESTED`；`numpy-2.2.6.dist-info` 为空；`numpy-2.2.6-cp310-cp310-win_amd64.whl` 0 字节。
- `.venv_prod` 依赖关系：`pyvenv.cfg` 的 `home = C:\Users\chenc\miniconda3\envs\optics`；`sys.base_prefix = ...\envs\optics`。
- Git：`main` = `origin/main` = `23911c9`；工作树状态见 1.2；暂存区有三项、未暂存两项、未跟踪一项。
- 当前 pyproject 构建：成功；仅 `project.license` TOML table 弃用警告；`Requires-Python: >=3.8`；28 个精确 `Requires-Dist`。
- 系统 Python：3.14.10；`python`/`py` 均指向它；`py -0p` 仅列出 3.14；conda 不在 PATH。
- uv：0.13.9；仅管理 3.14.10；无 `uv.toml`；下载 3.12.16 成功。

## 附录 B：原型验证记录

原型位于 `C:\Users\chenc\Documents\deepseek-harness\default-workspace\prototype`（会话工作区，不随方案交付到 H:）；原型采用旧的 `packages/`、`apps/` + `src/` 布局（应用目录为 `apps/prodsimu`）。正式方案按你的要求压平为根下 `optitek-lib/` 与 `optitek-sim/`（应用目录已选 D；库目录为消除命名空间冲突改为 `optitek-lib`；不套 `src/`）；包名/命令仍为 `optitek` / `prodsimu`。验证结果：

- `uv sync` 结构/锁：原型 root virtual workspace、`members = ["packages/*", "apps/*"]`、root dev group、`.python-version 3.12`；uv 下载 CPython 3.12.16；生成 `uv.lock`。正式方案 members 改为 `["optitek", "optitek-sim"]`。
- 构建：`uv build --all-packages --no-build-isolation --python <conda 3.10.22> --out-dir _proto-dist` 成功；生成 `optitek-0.1.0`、`prodsimu-0.1.0` 的 wheel + sdist。原型后端为 `uv_build`；当前 `optitek` 源树的旧式 `setuptools` 构建也验证成功（仅有 `license` 弃用警告）；审查阶段用 setuptools 84 + 新 pyproject 离线构建出 `optitek-0.2.0`，元数据正确且无弃用警告。
- 元数据：`optitek` wheel 的 `Requires-Dist: numpy>=2.0,<3`、`scikit-image>=0.25,<1`；`prodsimu` wheel 的 `Requires-Dist: optitek>=0.1.0`（无路径源）。
- 安装：把两个 wheel 离线安装到基于 conda Python 的本地 venv；`python -m prodsimu` 输出 `SMOKE OK`；`python -m prodsimu --verify-install` 输出 `INSTALL VERIFIED`；`optitek.__file__` 位于该 venv 的 `site-packages`。
- 旧版拒绝：把旧 `.venv_prod` 的 67 字节 `optitek` 放入测试 venv 后，`python -m prodsimu` 与 `--verify-install` 均失败，提示缺少 `load_tif` 等 API 与 `__version__`。
- 浅布局验证（修订后新增）：在临时 `OptitekProject/` 中按 `optitek-lib/optitek/`、`prodsimu/prodsimu/`（临时应用目录；正式应用目录为 `optitek-sim/`）放置实际源文件与 CLI，用 setuptools 构建出 `optitek-0.2.0`、`prodsimu-0.1.0` wheel；安装到本地 venv 后 `prodsimu --verify-install` 通过，`Requires-Dist` 为 `optitek>=0.2.0,<0.3` 与 `numpy>=2.2,<3`、`scikit-image>=0.25,<1`。使用本地现有解释器做离线构建；3.13 + `uv sync` 运行待正式验收。
- 独立审查（同一会话内，只读验证，旧布局）：完整模拟了“脏工作树快照 → bundle → 根仓库 → subtree → src/docs 移动 → 试克隆”，保留 4 个原提交 + 快照 + merge；验证了 `uv export` 约束导出与 `--constraint` 安装、外部 `UV_PROJECT_ENVIRONMENT`、`UV_PYTHON` 覆盖、workspace `constraint-dependencies` 与 setuptools 0.2.0 离线构建。浅布局的构建/安装已另行验证（上一条）；正式 3.13 + `uv sync` 运行仍待验收。
- 未完成：完整 `uv sync --all-packages`（PyPI 慢）、3.13 目标验收、constraints 锁定后的 `uv.lock`；正式落地按 6.1 重跑。

> 注：原型当前 `requires-python` 为 `>=3.10,<3.14`、版本仍为 0.1.0、依赖范围较宽；正式方案按第 3、4 节调整为 `>=3.12,<3.14`、`optitek 0.2.0`、constraints、目标 3.13。
