> **归档说明（2026-12-16，Phase 1 整理）**
>
> 本文是 `optitek` 早期创建、开发、构建与部署的备忘，保留作历史参考。
> 其中的环境做法（`venv_dev` / `venv_prod`、直接从 GitHub 安装、conda 激活等）已被
> `OptitekProject` 的 uv workspace + 外部环境方案取代；当前环境与流程以
> [`docs/environments.md`](environments.md)、[`docs/migration-plan.md`](migration-plan.md)
> 和根 `README.md` 为准。

---

# optitek 项目开发与部署完整备忘文档

本文档记录了从零开始创建、开发、构建和安装 `optitek` Python 库的完整流程，适用于个人研究项目的日常开发与生产环境模拟。

---

## 1. 项目初始化（GitHub 仓库创建）

- 在 GitHub 上创建仓库，命名为 `optitek`。
- 选择添加 `README.md`、`.gitignore`（Python 模板）和 `LICENSE`（建议 MIT）。
- 克隆到本地：
  ```bash
  git clone https://github.com/你的用户名/optitek.git
  cd optitek
  ```

---

## 2. 本地开发环境搭建

### 2.1 创建虚拟环境（开发专用）
```bash
python -m venv venv_dev
# 激活
# Windows: venv_dev\Scripts\activate
# Linux/macOS: source venv_dev/bin/activate
```

### 2.2 创建包目录和基础文件
```bash
mkdir optitek
# 在 optitek 目录下创建 __init__.py（必须）
# Windows:
type nul > optitek\__init__.py
# Linux/macOS:
touch optitek/__init__.py
```

### 2.3 编写 `pyproject.toml`（项目根目录下）
```toml
[build-system]
requires = ["setuptools>=61.0", "wheel"]
build-backend = "setuptools.build_meta"

[project]
name = "optitek"
version = "0.1.0"
description = "Basic toolkit for optics research"
readme = "README.md"
license = "MIT"   # 注意：直接写字符串，不要用 {text="MIT"}
authors = [
    {name = "你的名字", email = "your.email@example.com"}
]
requires-python = ">=3.8"
dependencies = [
    "numpy",      # 列出依赖
    # "scipy",
]

[tool.setuptools]
packages = ["optitek"]   # 显式指定包名，避免查找失败
```

### 2.4 以可编辑模式安装（开发模式）
```bash
pip install -e .
```
- 效果：代码修改后立即生效，无需重新安装。

---

## 3. 日常开发与测试

### 3.1 编写代码
- 在 `optitek/` 目录下添加 Python 模块，例如 `io.py`、`lens.py` 等。
- 确保每个模块都有必要的函数和类。

### 3.2 测试代码
- 可以在项目根目录创建 `test.py` 进行临时测试，或使用 `pytest` 框架。
- 由于是 `-e` 安装，修改代码后直接在 Python 中 `import optitek` 即可测试最新代码。

### 3.3 版本管理
- 完成一个功能后，提交代码：
  ```bash
  git add .
  git commit -m "feat: 添加 xxx 功能"
  git push origin main
  ```

---

## 4. 本地构建验证（检查包是否可正常打包）

### 4.1 安装构建工具
```bash
pip install build
```

### 4.2 构建分发包
```bash
python -m build
```
- 成功后会在 `dist/` 下生成 `.tar.gz` 和 `.whl` 文件。

### 4.3 检查 Wheel 内容（可选）
```python
import zipfile
with zipfile.ZipFile('dist/optitek-0.1.0-py3-none-any.whl', 'r') as z:
    print(z.namelist())
```
- 确认输出包含 `optitek/__init__.py` 和你编写的所有模块。

---

## 5. 推送代码到 GitHub

确保所有更改已提交并推送：
```bash
git add optitek/ pyproject.toml README.md LICENSE .gitignore
git commit -m "完整项目结构"
git push origin main
```

---

## 6. 生产环境安装（模拟第三方用户）

### 6.1 创建独立的虚拟环境（生产模拟）
```bash
python -m venv venv_prod
# 激活
# Windows: venv_prod\Scripts\activate
# Linux/macOS: source venv_prod/bin/activate
```

### 6.2 直接从 GitHub 安装
```bash
pip install git+https://github.com/你的用户名/optitek.git
```
- 如果网络受限，需配置 Git 代理（见附录）。

### 6.3 验证安装
```bash
python -c "import optitek; print(optitek.__file__)"
```
- 输出应指向 `venv_prod/lib/site-packages/optitek/__init__.py`，说明安装成功。

---

## 7. 版本发布（打标签）

当功能稳定后，在本地打标签并推送：
```bash
git tag -a v0.1.0 -m "第一个稳定版本"
git push origin v0.1.0
```

用户可安装指定版本：
```bash
pip install git+https://github.com/你的用户名/optitek.git@v0.1.0
```

---

## 8. 更新代码与重新安装

- 日常更新：修改代码 → 提交 → 推送。
- 生产环境更新：
  ```bash
  pip install --upgrade git+https://github.com/你的用户名/optitek.git
  ```
- 如需清除旧版本，可先 `pip uninstall optitek -y`。


---

## 9. 预计项目框架  

[optitek]
- io
    - load_tif
    - dump_tif
    - load_png
    - dump_png
    - ...
    - _load_core
    - _dump_core

- core
    - ft2
    - ift2
    - log_mag
    - fft_map
    - make_xy_grid
    - make_freq_grid

- imaging
    - space_filtering
    - angular_propagation
    - ...

---

## 附录 A：Git 代理配置（网络问题解决）

如果安装时出现 `Recv failure: Connection was reset`，需为 Git 设置代理：

```bash
# 设置（端口号根据你的代理软件填写，例如 7897）
git config --global http.proxy http://127.0.0.1:7897
git config --global https.proxy http://127.0.0.1:7897

# 验证
git config --global --get-regexp 'http.*proxy'

# 测试连通性
git ls-remote https://github.com/你的用户名/optitek.git
```

清除代理：
```bash
git config --global --unset http.proxy
git config --global --unset https.proxy
```

---

## 附录 B：常见问题排查

| 现象 | 可能原因 | 解决方案 |
| :--- | :--- | :--- |
| `pip install -e .` 后 `import optitek` 报错 | 缺少 `__init__.py` | 确保 `optitek/__init__.py` 存在 |
| 生产安装后无 `optitek` 文件夹 | `pyproject.toml` 中包发现配置不正确 | 显式添加 `packages = ["optitek"]` |
| 构建时报错 `package directory 'optitek' does not exist` | 本地目录缺少 `optitek` 文件夹 | 创建 `optitek` 目录并放入 `__init__.py` |
| `license` 弃用警告 | 使用了 `{text = "MIT"}` 旧格式 | 改为 `license = "MIT"` |
| 远程安装仍为旧版本 | 本地推送未成功，或未更新 `main` 分支 | 检查 `git push`，确认远程 commit 为最新 |

---

## 附录 C：开发环境与生产环境切换

- **开发**：使用 `venv_dev`，代码可编辑，实时生效。
- **生产模拟**：使用 `venv_prod`，从 GitHub 拉取正式安装包，测试部署效果。
- 两者独立，互不干扰。

---

## 总结

此备忘文档涵盖了从项目初始化到日常开发、构建验证、生产安装和版本发布的完整闭环。遵循此流程，你可以高效地进行个人 Python 库的开发与分发。

若有新问题，可随时查阅报错信息并对照附录进行排查。
