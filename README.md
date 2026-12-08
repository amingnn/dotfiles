# Dotfiles

使用 [chezmoi](https://www.chezmoi.io/) 管理个人 dotfiles，用于在多台机器之间同步开发环境、Shell 配置、终端配置和常用工具配置。

## 简介

这是我的个人点文件备份仓库，主要用于：

* 备份常用配置文件
* 在新机器上快速恢复开发环境
* 在多台设备之间同步配置
* 通过 `chezmoi` 持续管理和更新 dotfiles

## 快速使用

### 常规环境

适用于自己的长期使用机器。安装并保留 `chezmoi`，后续可以继续同步和管理配置。

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply <GitHub用户名>
```

### 一次性环境

适用于临时机器。应用配置后会清理 `chezmoi` 相关痕迹，不保留后续管理能力。

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --one-shot <GitHub用户名>
```

### Linux / 飞牛 OS（fnOS）等服务器环境

Linux 环境下默认采用**轻量模式**：不启用本地代理、不安装 Homebrew 和 `uv`、忽略 macOS 专属目录（`Library/`、`.snipaste/` 等）、编辑器默认 `vim`，并在 Debian/Ubuntu 系系统上仅通过 `apt-get` 补齐 `curl`、`vim`、`htop`、`tmux` 和 `zsh`。

建议首次在 NAS / 服务器上先初始化并预览变更，确认无误再应用：

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin" init amingnn
~/.local/bin/chezmoi diff
~/.local/bin/chezmoi apply -v
```

如果初始化时希望跳过交互提示直接使用默认配置，可加上 `--promptDefaults`：

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin" init --apply --promptDefaults amingnn
```

## 后续同步

在已经初始化过的机器上，可以使用以下命令同步最新配置：

```shell
chezmoi update
```

## 说明

该仓库主要面向个人使用，配置内容可能包含强个人习惯。
如需复用，建议先 fork 后按自己的环境进行调整。
