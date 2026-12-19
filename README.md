# 个人 dotfiles

使用 chezmoi 同步 Mac、Linux、Windows 的个人配置，并按软件清单自动安装应用。

## 快速开始

部署时选择一个档位（快速 / 全量 / 可选），可选档再按分类勾选，core 始终包含。档位与分类见下方[内容一览](#内容一览)。代理订阅和账号登录需自行完成；加密配置（`~/.ssh/config.local` 和 Mac `~/.api`）在放置本机 `age` 私钥后自动同步。

Mac / Linux：

```sh
# 自动安装git，uv，xx（如果有） 并部署 
sh -c "$(curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/amingnn/dotfiles/main/bootstrap.sh)"
```

Windows（PowerShell，先开启「开发者模式」以支持 AI 共享软链接，再装 Git 和 chezmoi）：

```powershell
# 可选：打开开发者选项页开启「开发者模式」（或使用管理员 PowerShell）
start ms-settings:developers

winget install --id Git.Git --exact
winget install --id twpayne.chezmoi --exact

# 需重启 powershell 重置环境
chezmoi init --apply amingnn
```

改档位：`chezmoi init --prompt` 重选后执行 `chezmoi apply`。已有仓库直接跑引导脚本会更新现有配置。

### 启用加密配置

仓库使用 chezmoi 内置的 `age` 加密管理 `~/.ssh/config.local`（三端）和 `~/.api`（仅 Mac），私钥不入库。未放置私钥的机器会自动跳过这些文件，不影响正常部署。

在新机器上启用加密同步：

1. 将备份的 `age` 私钥放到 `~/.config/chezmoi/key.txt`（Windows 对应 `%USERPROFILE%\.config\chezmoi\key.txt`），Mac / Linux 设置权限为 `600`。
2. 重新生成本地配置并应用：

```sh
chezmoi init --apply
```

Linux Docker 代理生成在 `~/.config/docker-proxy/http-proxy.conf`。确认内容后，按需安装到 systemd 并重启 Docker：

```sh
sudo install -D -m 600 ~/.config/docker-proxy/http-proxy.conf /etc/systemd/system/docker.service.d/http-proxy.conf
sudo systemctl daemon-reload
sudo systemctl restart docker
```

## 内容一览

软件详细内容查看 [packages.yaml](home/.chezmoidata/packages.yaml)，配置具体内容查看 [配置清单](#配置清单)

>可选暂时和全量区别不大， 为后续扩展留空间

| 模式|Mac \ Linux |Windows|
|---|---|---|
| 快速 | 跳过用户信息和代理 |core|
| 全量 | 交互填写用户信息和代理|core、ai、office|
| 可选 | 等同全量 |可选安装|

### 架构流程

```mermaid
flowchart TD
    Entry["入口"] --> OS{"操作系统"}
    OS -->|"Mac / Linux"| Boot["bootstrap.sh 下载并安装 chezmoi"]
    OS -->|"Windows"| Winget["winget 安装 Git + chezmoi"]
    Boot --> Init["chezmoi init --apply"]
    Winget --> Init
    Init --> Tier[".chezmoi.yaml.tmpl 选择档位"]
    Tier -->|"快速"| Core["core"]
    Tier -->|"全量"| All["全部分类：core + ai + office"]
    Tier -->|"可选"| Pick["勾选分类（core 始终包含）"]
    Core --> Sync["同步配置文件"]
    All --> Sync
    Pick --> Sync
    Sync --> Install["按所选分类安装软件清单"]
```

### 配置清单

带 * 的配置在完整部署时填写，带 加密 的配置在放置本机 age 私钥后同步。

| 配置 | 内容 | Mac | Linux | Windows |
|---|---|:---:|:---:|:---:|
| Shell 配置 | Zsh / Oh My Zsh（Mac、Linux）；PowerShell Profile（Windows） | 是 | 是 | 是 |
| SSH 配置 | 公开通用配置；私有主机清单（`config.local`）经 age 加密同步 | 是 | 是 | 是 |
| SSH 登录公钥 | 幂等追加允许登录的公钥（保留目标机原有公钥），用于被控端 | - | 是 | - |
| API 配置 | 私密 API 环境变量（`~/.api`），经 age 加密同步 | 加密 | - | - |
| AI 配置 | 通用规则、人物设定和技能仓库（`~/.agents/skills`） | 是 | 是 | 是 |
| 用户配置 | Git 用户名、邮箱和应用个人设置 | 是* | 是* | 是* |
| 代理配置 | Git、npm、Shell、Windows winget 和 Linux Docker 的代理设置 | 是* | 是* | 是* |
| 桌面应用配置 | Ghostty 配置 | 是 | - | - |
| 桌面应用配置       | Snipaste 配置           | 是  | -  | 是  |

### 文件树

```text
dotfiles/
├── .chezmoiroot                      指定源目录为 home
├── bootstrap.sh                      Mac / Linux 引导脚本
├── .github/workflows/ci.yml          跨平台模板与脚本 CI 检查
└── home/
    ├── .chezmoi.yaml.tmpl            本机参数
    ├── .chezmoidata/                 软件清单与镜像源清单
    ├── .chezmoitemplates/            复用模板（Snipaste、PowerShell Profile）
    ├── .chezmoiscripts/              初始化、权限检测和安装脚本
    ├── dot_zshrc.tmpl                Zsh 入口（Mac、Linux）
    ├── dot_env.tmpl                  环境变量（Mac、Linux）
    ├── dot_alias                     命令别名（Mac、Linux）
    ├── Documents/                    PowerShell Profile（Windows）
    ├── encrypted_private_dot_api.age 加密 API 环境变量（仅 Mac）
    ├── private_dot_ssh/              SSH 公开配置、幂等公钥模板与加密私有主机
    ├── dot_agents/
    │   ├── AGENTS.md                 AI 通用规则
    │   └── 人物性格/                 角色正文和头像
    ├── bin/                          Mac 工具脚本
    └── dot_config/docker-proxy/      Linux Docker 代理模板
```

### 共享配置

- Claude Code、Codex、Antigravity 和 DeepSeek Harness 通过软链接共享 `~/.agents/AGENTS.md` 和 `~/.agents/skills/`。
- `~/.agents/skills/` 通过 `.chezmoiexternal`（`git-repo`）接入独立仓库 [amingnn/agents-skills](https://github.com/amingnn/agents-skills)，每 `168h` 自动以 `--ff-only` 刷新。如需立即同步可执行 `chezmoi apply --refresh-externals`，如需跳过外部源可设置 `DOTFILES_SKIP_EXTERNALS=1` 或传 `--exclude=externals`。


## 维护

- 修改配置：`chezmoi edit <目标路径>`（加密文件如 `~/.ssh/config.local`、`~/.api` 同样直接用 `chezmoi edit` 修改，自动加解密；切勿对已加密文件执行不带 `--encrypt` 的 `chezmoi add`）
- 预览改动：`chezmoi diff --exclude externals`
- 应用改动：`chezmoi apply`
- 进入仓库：`chezmoi cd`
- 更新到已发布版本：`chezmoi update`
- 修改安装应用：编辑 `home/.chezmoidata/packages.yaml`，再运行 `chezmoi apply`。移除清单项不会卸载应用。
- 软件更新：清单安装（Mac / Linux / Windows）均跳过已安装应用的升级，需手动更新（Mac 用 `brew upgrade`，Windows 用 `winget upgrade` 或 `winget upgrade --id <软件 ID> --exact`）。

