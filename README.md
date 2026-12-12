# 个人 dotfiles

使用 chezmoi 同步 Mac、Linux 和 Windows 的个人配置，并按软件清单安装应用。

## 配置清单

带 * 的配置在完整部署时填写。

| 配置 | 内容 | Mac | Linux | Windows |
|---|---|:---:|:---:|:---:|
| Shell 配置 | Zsh、Oh My Zsh、环境变量和别名 | 是 | 是 | - |
| SSH 配置 | 通用连接配置，本机地址和密钥自行填写 | 是 | 是 | 是 |
| SSH 登录公钥 | 允许登录的公钥清单 | - | 是 | - |
| AI 配置 | 通用规则和人物设定 | 是 | 是 | 是 |
| 用户配置 | Git 用户名、邮箱和应用个人设置 | 是* | 是* | 是* |
| 代理配置 | Git、npm、Shell 和 Linux Docker 的代理设置 | 是* | 是* | 是* |
| 桌面应用配置 | Ghostty、Snipaste 等配置 | 是 | - | - |



## 快速开始

API 密钥、代理订阅和账号登录需要自行填写或完成。

### 快速部署

同步基础配置并安装软件清单，跳过用户信息和代理配置。

Mac 和 Linux：

```sh
sh -c "$(curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/amingnn/dotfiles/main/bootstrap.sh)" -- --promptDefaults
```

Windows（PowerShell，先安装 Git 和 chezmoi）：

```powershell
winget install --id Git.Git --exact
winget install --id twpayne.chezmoi --exact

chezmoi init --apply --promptDefaults amingnn
```

### 完整部署

同步基础配置并安装软件清单，交互填写 Git 用户名、邮箱和代理地址。

Mac 和 Linux：

```sh
sh -c "$(curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/amingnn/dotfiles/main/bootstrap.sh)" -- --interactive
```

Windows（PowerShell）：

```powershell
winget install --id Git.Git --exact
winget install --id twpayne.chezmoi --exact

chezmoi init --apply amingnn
```

Mac 和 Linux 的 `--interactive` 直接进入完整部署。Windows 提示部署方式时输入 `full`。代理输入 `none` 可关闭代理。Mac 默认安装 Homebrew 和软件清单。完整部署的用户信息和代理默认值来自这台 Mac。

上述命令用于首次部署。已有仓库执行引导脚本时会更新现有配置；需要重新选择部署方式，可运行 `chezmoi init --prompt`，确认后执行 `chezmoi apply`。

Linux Docker 代理生成在 `~/.config/docker-proxy/http-proxy.conf`。确认内容后，按需安装到 systemd 并重启 Docker：

```sh
sudo install -D -m 600 ~/.config/docker-proxy/http-proxy.conf /etc/systemd/system/docker.service.d/http-proxy.conf
sudo systemctl daemon-reload
sudo systemctl restart docker
```

## 文件树

```text
dotfiles/
├── .chezmoi.yaml.tmpl          本机参数
├── .chezmoidata/packages.yaml  软件清单
├── .chezmoiscripts/            初始化和安装脚本
├── dot_zshrc.tmpl              Zsh 入口（Mac、Linux）
├── dot_env.tmpl                环境变量（Mac、Linux）
├── dot_alias                   命令别名（Mac、Linux）
├── private_dot_ssh/            SSH 配置
├── dot_agents/
│   ├── AGENTS.md               AI 通用规则
│   └── 人物性格/               角色正文和头像
├── bin/                        Mac 工具脚本
└── dot_config/docker-proxy/    Linux Docker 代理模板
```

## 共享配置

- Claude Code、Codex、Antigravity 和 DeepSeek Harness 通过软链接共享 `~/.agents/AGENTS.md` 和 `~/.agents/skills/`。Skills 由独立仓库管理，chezmoi 只创建链接。

## 安装的应用

软件清单保存在 `.chezmoidata/packages.yaml`。

### Mac

- 命令行：chezmoi、uv、fastfetch、fd、GitHub CLI、git-cliff。Git 使用系统自带版本。
- AI：ChatGPT、Claude、Cherry Studio、DeepSeek Harness、CC Switch。
- 开发：Visual Studio Code、Antigravity、Ghostty、OrbStack。
- 网络与同步：FlClash、Tailscale、UURemote、Microsoft Edge、OneDrive。
- 桌面工具：Snipaste、Raycast、MonitorControl、Pearcleaner。

### Linux

无软件清单。初始化时按需安装 Git 和 Zsh，并部署 Oh My Zsh、zsh-autosuggestions、zsh-syntax-highlighting。

### Windows

- WinGet：FlClash、Tailscale、OneDrive、Git、PowerToys、VS Code、7-Zip、Snipaste、网易云音乐、UU 远程、搜狗输入法、微信、TranslucentTB、有道翻译。

## 日常维护

- 修改配置：`chezmoi edit <目标路径>`
- 预览改动：`chezmoi diff --exclude externals`
- 应用改动：`chezmoi apply`
- 进入仓库：`chezmoi cd`
- 更新到已发布版本：`chezmoi update`
- 修改安装应用：编辑 `.chezmoidata/packages.yaml`，再运行 `chezmoi apply`。移除清单项不会卸载应用。
- 查看 Windows 软件更新：`winget upgrade`。更新单个软件：`winget upgrade --id <软件 ID> --exact`。清单安装会跳过已安装应用的升级。
