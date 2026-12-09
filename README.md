# Dotfiles

基于 [chezmoi](https://www.chezmoi.io/) 管理的个人 dotfiles：
- **Linux / 飞牛 OS（fnOS）**：轻量模式，仅同步 Zsh + Oh My Zsh 及 Shell 基础配置，不装多余软件。
- **macOS**：完整模式，额外同步 Git / npm / 工具脚本 / 桌面应用配置，并按需安装 Homebrew、常用软件与 `uv`。

---

## 快速使用

内置多路国内镜像（`gh-proxy.org` → `ghfast.top` → `hk.gh-proxy.org`），**任意环节失败自动回退官方 GitHub**，无需手动填写镜像地址；同时仓库 `git push` 固定直连官方 GitHub，避免凭据经过第三方镜像。

### Linux / 飞牛 OS / 阿里云（一键部署）

默认不设代理、`EDITOR=nano`、不装 Homebrew/uv：

```shell
sh -c "$(curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/amingnn/dotfiles/main/bootstrap.sh)"
exec zsh -l
```

如需交互式自定义代理或编辑器，在命令末尾追加 `-- --interactive` 即可；若入口 `gh-proxy.org` 临时不可达，把前缀换成 `ghfast.top` 或去掉前缀直连官方即可。

### macOS（完整环境）

运行同一条引导命令会自动进入 macOS 交互式部署；如本机已有代理也可直接走官方入口：

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply amingnn
```

### 一次性临时环境

应用配置后不保留 `chezmoi`（在引导命令末尾追加 `-- --one-shot`）：

```shell
sh -c "$(curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/amingnn/dotfiles/main/bootstrap.sh)" -- --one-shot
```

### 日常同步与修改

```shell
chezmoi update                       # 拉取远端并应用最新配置
chezmoi diff --exclude externals     # 预览变更（排除 OMZ 外部插件）
chezmoi apply -v                     # 应用变更
```

> 若后续某一镜像失效导致 `chezmoi update` 拉取失败，重新运行上方一键部署命令即可自动探测并切换到可用源（含官方 GitHub）。

本地差异化参数（代理、编辑器、是否安装软件等）保存在 `~/.config/chezmoi/chezmoi.yaml`，私密密钥保存在 `~/.api`（仅首次创建，不纳入 Git 管理）。

---

## 涉及文件

### 全平台同步（Linux / 飞牛 OS 仅同步以下内容）

| 目标路径 | 说明 |
| --- | --- |
| `~/.zshrc` | Oh My Zsh 入口与插件（`git`、`aliases`、`zsh-autosuggestions`、`zsh-syntax-highlighting`） |
| `~/.zprofile` | 登录 Shell 环境初始化（按平台加载 Homebrew / OrbStack） |
| `~/.exports` | 环境变量：`PATH`（含 `~/bin`、`~/.local/bin`）、`EDITOR`（Linux 默认 `nano`，macOS 默认 `code`）、可选代理 |
| `~/.alias` | 常用 `chezmoi` / `git` / 工具别名 |
| `~/.ssh/config` | 通用 SSH 配置（加载 `~/.ssh/config.local` 私有主机清单与 256 色兜底） |
| `~/.ssh/authorized_keys` | 免密登录公钥清单（仅 Linux 同步） |
| `~/.api` | 首次应用时自动创建的空密钥文件（权限 `600`，不受 chezmoi 覆盖） |
| `~/.oh-my-zsh/` | Oh My Zsh 本体及自动补全、语法高亮插件（通过 `.chezmoiexternal.toml` 拉取） |

> Linux 仅在缺少 `git` / `zsh` 时尝试通过系统包管理器补齐，并在首次应用后尝试 `chsh` 切换默认 Shell 为 `zsh`。

### 仅 macOS 额外同步

| 目标路径 | 说明 |
| --- | --- |
| `~/.gitconfig` / `~/.gitignore` | Git 用户信息、编辑器、可选代理与全局忽略规则 |
| `~/.npmrc` | npm 镜像源与可选代理 |
| `~/bin/` | 个人脚本（`get`、`show_models`、`reset_navicat.sh`） |
| `~/Library/Application Support/com.mitchellh.ghostty/` | Ghostty 终端配置 |
| `~/.snipaste/config.ini` | Snipaste 配置 |
| `~/.conda_init` | Conda 初始化脚本 |
| `.chezmoidata/packages.yaml` | macOS Homebrew formula / cask 软件清单 |
