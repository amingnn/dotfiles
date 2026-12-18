#!/bin/sh
set -eu

# 个人 dotfiles 引导脚本：优先走镜像源，任意环节失败自动回退下一个镜像直至官方 GitHub
# 支持 Linux / 飞牛 OS / 阿里云 ECS / macOS，无需手动填写镜像地址。

REPO_PATH="amingnn/dotfiles"
REPO_HTTPS="https://github.com/${REPO_PATH}.git"
REPO_BRANCH="${DOTFILES_BRANCH:-}"
BINDIR="${BINDIR:-$HOME/.local/bin}"
CHEZMOI_TAG="${CHEZMOI_TAG:-latest}"
DEFAULT_MIRRORS="https://gh-proxy.org/ https://ghfast.top/ https://hk.gh-proxy.org/ DIRECT"

TMPDIR_BOOTSTRAP="$(mktemp -d)"
trap 'rm -rf -- "$TMPDIR_BOOTSTRAP"' EXIT INT TERM HUP

log_info() {
  printf '[bootstrap] %s\n' "$*" >&2
}

log_warn() {
  printf '[bootstrap] 警告：%s\n' "$*" >&2
}

log_err() {
  printf '[bootstrap] 错误：%s\n' "$*" >&2
}

usage() {
  cat <<'EOF'
用法: bootstrap.sh [选项]

选项:
  -b, --bin-dir <目录>   chezmoi 安装目录（默认：$HOME/.local/bin）
  -i, --interactive      完整部署（填写用户信息和代理）
      --promptDefaults   快速部署（跳过用户信息和代理）
      --one-shot         一次性临时部署（应用后自动清理 chezmoi 与源码目录）
      --branch <分支>    指定初始化分支（也可通过 DOTFILES_BRANCH 指定）
  -v, --verbose          输出 chezmoi 详细日志
  -h, --help             显示此帮助信息

环境变量（均无需手动填写）:
  GH_PROXY               可选，自定义前置 GitHub 镜像前缀（失败仍会依次回退）
  CHEZMOI_TAG            可选，指定 chezmoi 版本号（默认：latest）
  BINDIR                 可选，chezmoi 安装目录（默认：$HOME/.local/bin）
EOF
}

build_mirror_list() {
  if [ -n "${GH_PROXY:-}" ]; then
    custom="${GH_PROXY%/}/"
    printf '%s %s' "$custom" "$DEFAULT_MIRRORS"
  else
    printf '%s' "$DEFAULT_MIRRORS"
  fi
}

mirror_url() {
  case "$1" in
    DIRECT | "") printf '%s' "$2" ;;
    */) printf '%s%s' "$1" "$2" ;;
    *) printf '%s/%s' "$1" "$2" ;;
  esac
}

mirror_label() {
  case "$1" in
    DIRECT | "") printf '%s' "官方 GitHub" ;;
    *) printf '%s' "${1%/}" ;;
  esac
}

http_download() {
  out_file="$1"
  url="$2"
  accept="${3:-}"
  max_time="${4:-30}"

  if command -v curl >/dev/null 2>&1; then
    if [ -n "$accept" ]; then
      curl -fsSL --connect-timeout 8 --max-time "$max_time" \
        -H "Accept: $accept" -o "$out_file" "$url" 2>/dev/null
    else
      curl -fsSL --connect-timeout 8 --max-time "$max_time" \
        -o "$out_file" "$url" 2>/dev/null
    fi
    return $?
  elif command -v wget >/dev/null 2>&1; then
    if [ -n "$accept" ]; then
      wget -q --timeout=15 --tries=1 --header="Accept: $accept" -O "$out_file" "$url" 2>/dev/null
    else
      wget -q --timeout=15 --tries=1 -O "$out_file" "$url" 2>/dev/null
    fi
    return $?
  else
    log_err "未找到 curl 或 wget，无法下载资源。"
    return 1
  fi
}

get_goos() {
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"
  case "$os" in
    linux) printf '%s' "linux" ;;
    darwin) printf '%s' "darwin" ;;
    freebsd) printf '%s' "freebsd" ;;
    openbsd) printf '%s' "openbsd" ;;
    *)
      log_err "不支持的操作系统：$os"
      return 1
      ;;
  esac
}

get_goarch() {
  arch="$(uname -m)"
  case "$arch" in
    x86_64 | amd64 | i86pc) printf '%s' "amd64" ;;
    aarch64 | arm64) printf '%s' "arm64" ;;
    i386 | i686 | x86) printf '%s' "i386" ;;
    armv5*) printf '%s' "armv5" ;;
    arm*) printf '%s' "armv6" ;;
    loongarch64 | loong64) printf '%s' "loong64" ;;
    riscv64) printf '%s' "riscv64" ;;
    *)
      log_err "不支持的 CPU 架构：$arch"
      return 1
      ;;
  esac
}

get_linux_amd64_libc() {
  if command -v ldd >/dev/null 2>&1; then
    ldd_out="$(ldd --version 2>&1 || true)"
    case "$(printf '%s' "$ldd_out" | tr '[:upper:]' '[:lower:]')" in
      *glibc* | *"gnu libc"*)
        glibc_ver="$(printf '%s\n' "$ldd_out" | awk '$1 == "ldd" { print $NF; exit }')"
        if [ -n "$glibc_ver" ] && printf '%s\n' "$glibc_ver" | awk -F. '{ exit !(($1 + 0) * 1000 + ($2 + 0) >= 2035) }'; then
          printf '%s' "glibc"
          return 0
        fi
        printf '%s' "musl"
        return 0
        ;;
      *musl*)
        printf '%s' "musl"
        return 0
        ;;
    esac
  fi
  # 未知或较旧 glibc 一律回退静态链接的 musl 版本，兼容 CentOS 7 / Alibaba Cloud Linux 3 等系统
  printf '%s' "musl"
}

calc_sha256() {
  target="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$target" | awk '{ print $1 }'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$target" | awk '{ print $1 }'
  elif command -v sha256 >/dev/null 2>&1; then
    sha256 -q "$target"
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$target" | awk '{ print $NF }'
  else
    return 1
  fi
}

verify_sha256() {
  target="$1"
  checksums="$2"
  base="${target##*/}"

  want="$(awk -v name="$base" '$2 == name { print $1; exit }' "$checksums" 2>/dev/null || true)"
  if [ -z "$want" ]; then
    return 1
  fi

  if ! got="$(calc_sha256 "$target" 2>/dev/null)" || [ -z "$got" ]; then
    # 系统缺少 sha256 工具时不阻断，仅依赖 tar 解包与可执行性校验
    return 0
  fi

  [ "$want" = "$got" ]
}

extract_tag_from_json() {
  tr '{},' '\n\n\n' <"$1" \
    | sed -n 's/^[[:space:]]*"tag_name"[[:space:]]*:[[:space:]]*"\(v[0-9][0-9]*\.[0-9][^"]*\)".*/\1/p' \
    | head -n 1
}

resolve_chezmoi_tag() {
  if [ "$CHEZMOI_TAG" != "latest" ]; then
    printf 'v%s' "${CHEZMOI_TAG#v}"
    return 0
  fi

  tag_file="$TMPDIR_BOOTSTRAP/release.json"
  for mirror in $MIRROR_LIST; do
    for endpoint in \
      "https://api.github.com/repos/twpayne/chezmoi/releases/latest" \
      "https://github.com/twpayne/chezmoi/releases/latest"; do
      url="$(mirror_url "$mirror" "$endpoint")"
      if http_download "$tag_file" "$url" "application/json" 12; then
        tag="$(extract_tag_from_json "$tag_file")"
        case "$tag" in
          v[0-9]*.[0-9]*)
            log_info "已获取 chezmoi 最新版本：${tag}（源：$(mirror_label "$mirror")）"
            printf '%s' "$tag"
            return 0
            ;;
        esac
      fi
    done
    log_warn "通过 $(mirror_label "$mirror") 获取 chezmoi 版本失败，尝试下一个源..."
  done

  log_err "所有源均无法获取 chezmoi 最新版本号。"
  return 1
}

install_chezmoi() {
  dest_dir="$1"
  goos="$(get_goos)"
  goarch="$(get_goarch)"
  goos_extra=""
  if [ "$goos" = "linux" ] && [ "$goarch" = "amd64" ]; then
    goos_extra="-$(get_linux_amd64_libc)"
  fi

  tag="$(resolve_chezmoi_tag)"
  version="${tag#v}"
  tarball="chezmoi_${version}_${goos}${goos_extra}_${goarch}.tar.gz"
  checksums="chezmoi_${version}_checksums.txt"
  tarball_raw_url="https://github.com/twpayne/chezmoi/releases/download/${tag}/${tarball}"
  checksums_raw_url="https://github.com/twpayne/chezmoi/releases/download/${tag}/${checksums}"

  dl_dir="$TMPDIR_BOOTSTRAP/chezmoi-dl"
  for mirror in $MIRROR_LIST; do
    rm -rf -- "$dl_dir"
    mkdir -p "$dl_dir/extract"

    log_info "正在下载 ${tarball}（源：$(mirror_label "$mirror")）..."
    if ! http_download "$dl_dir/$tarball" "$(mirror_url "$mirror" "$tarball_raw_url")" "" 120; then
      log_warn "通过 $(mirror_label "$mirror") 下载 chezmoi 失败，尝试下一个源..."
      continue
    fi

    if ! http_download "$dl_dir/$checksums" "$(mirror_url "$mirror" "$checksums_raw_url")" "" 30; then
      log_warn "通过 $(mirror_label "$mirror") 下载校验文件失败，尝试下一个源..."
      continue
    fi

    if ! verify_sha256 "$dl_dir/$tarball" "$dl_dir/$checksums"; then
      log_warn "通过 $(mirror_label "$mirror") 下载的压缩包 SHA256 校验未通过，尝试下一个源..."
      continue
    fi

    if ! tar -xzf "$dl_dir/$tarball" -C "$dl_dir/extract" 2>/dev/null; then
      log_warn "通过 $(mirror_label "$mirror") 下载的压缩包解压失败，尝试下一个源..."
      continue
    fi

    if [ ! -x "$dl_dir/extract/chezmoi" ] || ! "$dl_dir/extract/chezmoi" --version >/dev/null 2>&1; then
      log_warn "解压后的 chezmoi 无法运行，尝试下一个源..."
      continue
    fi

    mkdir -p "$dest_dir"
    cp "$dl_dir/extract/chezmoi" "$dest_dir/chezmoi"
    chmod +x "$dest_dir/chezmoi"
    log_info "已安装 chezmoi 到 $dest_dir/chezmoi"
    return 0
  done

  log_err "所有镜像源与官方 GitHub 均无法下载 chezmoi。"
  return 1
}

probe_git_repo() {
  repo_url="${1%/}"
  probe_file="$TMPDIR_BOOTSTRAP/git-probe.txt"
  if http_download "$probe_file" "${repo_url}/info/refs?service=git-upload-pack" "" 12; then
    grep -q "git-upload-pack" "$probe_file" 2>/dev/null
    return $?
  fi
  return 1
}

resolve_repo_dir() {
  wt="$("$CHEZMOI_BIN" execute-template '{{ .chezmoi.workingTree }}' 2>/dev/null || true)"
  if [ -n "$wt" ]; then
    printf '%s' "$wt"
    return 0
  fi

  src="$("$CHEZMOI_BIN" source-path 2>/dev/null || printf '%s' "${XDG_DATA_HOME:-$HOME/.local/share}/chezmoi")"
  if [ -d "$src/.git" ]; then
    printf '%s' "$src"
  elif [ -d "$(dirname "$src")/.git" ]; then
    dirname "$src"
  else
    printf '%s' "$src"
  fi
}

run_chezmoi_init() {
  target_url="$1"
  set -- init
  if [ "$USE_ONE_SHOT" = "1" ]; then
    set -- "$@" --one-shot
  fi
  if [ "$USE_PROMPT_DEFAULTS" = "1" ]; then
    set -- "$@" --promptDefaults
  fi
  if [ "$USE_VERBOSE" = "1" ]; then
    set -- "$@" -v
  fi
  if [ -n "$REPO_BRANCH" ]; then
    set -- "$@" --branch "$REPO_BRANCH"
  fi
  set -- "$@" "$target_url"
  if [ "$INTERACTIVE_EXPLICIT" = "1" ] && [ "$USE_PROMPT_DEFAULTS" = "0" ]; then
    DOTFILES_DEPLOYMENT_MODE=full "$CHEZMOI_BIN" "$@"
  else
    "$CHEZMOI_BIN" "$@"
  fi
}

run_chezmoi_apply() {
  set -- apply
  if [ "$USE_VERBOSE" = "1" ]; then
    set -- "$@" -v
  fi
  "$CHEZMOI_BIN" "$@"
}

run_chezmoi_update() {
  set -- update
  if [ "$USE_VERBOSE" = "1" ]; then
    set -- "$@" -v
  fi
  "$CHEZMOI_BIN" "$@"
}

main() {
  os_name="$(uname -s | tr '[:upper:]' '[:lower:]')"
  USE_ONE_SHOT=0
  USE_VERBOSE=0
  INTERACTIVE_EXPLICIT=0
  PROMPT_DEFAULTS_EXPLICIT=0
  if [ "$os_name" = "darwin" ]; then
    USE_PROMPT_DEFAULTS=0
  else
    USE_PROMPT_DEFAULTS=1
  fi

  while [ $# -gt 0 ]; do
    case "$1" in
      -b | --bin-dir)
        [ $# -ge 2 ] || {
          log_err "$1 需要一个目录参数。"
          exit 2
        }
        BINDIR="$2"
        shift 2
        ;;
      -i | --interactive)
        USE_PROMPT_DEFAULTS=0
        INTERACTIVE_EXPLICIT=1
        shift
        ;;
      --promptDefaults)
        USE_PROMPT_DEFAULTS=1
        PROMPT_DEFAULTS_EXPLICIT=1
        shift
        ;;
      --one-shot)
        USE_ONE_SHOT=1
        if [ "$INTERACTIVE_EXPLICIT" = "0" ] && [ "$PROMPT_DEFAULTS_EXPLICIT" = "0" ]; then
          USE_PROMPT_DEFAULTS=1
        fi
        shift
        ;;
      --branch)
        [ $# -ge 2 ] || {
          log_err "--branch 需要一个分支名参数。"
          exit 2
        }
        REPO_BRANCH="$2"
        shift 2
        ;;
      -v | --verbose)
        USE_VERBOSE=1
        shift
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      --)
        shift
        break
        ;;
      *)
        log_err "未识别的参数：$1（可用 --help 查看帮助）"
        exit 2
        ;;
    esac
  done

  MIRROR_LIST="$(build_mirror_list)"

  # 1. 准备 chezmoi 二进制
  CHEZMOI_BIN=""
  if [ "$USE_ONE_SHOT" = "1" ]; then
    install_chezmoi "$TMPDIR_BOOTSTRAP/bin"
    CHEZMOI_BIN="$TMPDIR_BOOTSTRAP/bin/chezmoi"
  elif command -v chezmoi >/dev/null 2>&1; then
    CHEZMOI_BIN="$(command -v chezmoi)"
    log_info "检测到已有 chezmoi：$CHEZMOI_BIN"
  elif [ -x "$BINDIR/chezmoi" ]; then
    CHEZMOI_BIN="$BINDIR/chezmoi"
    log_info "检测到已有 chezmoi：$CHEZMOI_BIN"
  else
    install_chezmoi "$BINDIR"
    CHEZMOI_BIN="$BINDIR/chezmoi"
  fi

  # 2. 一次性部署模式
  if [ "$USE_ONE_SHOT" = "1" ]; then
    repo_dir="$(resolve_repo_dir)"
    for mirror in $MIRROR_LIST; do
      candidate_url="$(mirror_url "$mirror" "$REPO_HTTPS")"
      if ! probe_git_repo "$candidate_url"; then
        log_warn "源 $(mirror_label "$mirror") 无法连通 dotfiles 仓库，尝试下一个源..."
        continue
      fi
      log_info "正在执行一次性部署（源：$(mirror_label "$mirror")）..."
      if run_chezmoi_init "$candidate_url"; then
        return 0
      fi
      if [ -d "$repo_dir/.git" ]; then
        exit 1
      fi
      rm -rf -- "$repo_dir"
      log_warn "通过 $(mirror_label "$mirror") 执行一次性部署失败，尝试下一个源..."
    done
    log_err "所有镜像源与官方 GitHub 均无法访问 $REPO_HTTPS。"
    exit 1
  fi

  # 3. 常规模式：区分首次初始化与已有仓库更新
  repo_dir="$(resolve_repo_dir)"

  if [ -d "$repo_dir/.git" ]; then
    log_info "检测到已初始化的 dotfiles 仓库：$repo_dir"
    if command -v git >/dev/null 2>&1; then
      current_origin="$(git -C "$repo_dir" remote get-url origin 2>/dev/null || true)"
      case "$current_origin" in
        https://*github.com/"${REPO_PATH}" | https://*github.com/"${REPO_PATH}".git)
          if ! probe_git_repo "$current_origin"; then
            log_warn "当前远端 $current_origin 不可达，自动切换可用源..."
            for mirror in $MIRROR_LIST; do
              candidate_url="$(mirror_url "$mirror" "$REPO_HTTPS")"
              if probe_git_repo "$candidate_url"; then
                git -C "$repo_dir" remote set-url origin "$candidate_url"
                git -C "$repo_dir" remote set-url --push origin "$REPO_HTTPS"
                log_info "已切换拉取源为：$(mirror_label "$mirror")（推送仍直连官方 GitHub）"
                break
              fi
            done
          fi
          ;;
      esac
    fi
    if [ "$INTERACTIVE_EXPLICIT" = "1" ] && [ "$USE_PROMPT_DEFAULTS" = "0" ]; then
      DOTFILES_DEPLOYMENT_MODE=full "$CHEZMOI_BIN" init --prompt
    fi
    run_chezmoi_update
    return 0
  fi

  # 首次初始化：按镜像顺序尝试克隆，全部失败则回退官方 GitHub
  used_mirror=""
  for mirror in $MIRROR_LIST; do
    candidate_url="$(mirror_url "$mirror" "$REPO_HTTPS")"
    if ! probe_git_repo "$candidate_url"; then
      log_warn "源 $(mirror_label "$mirror") 无法连通 dotfiles 仓库，尝试下一个源..."
      continue
    fi

    log_info "正在初始化 dotfiles（源：$(mirror_label "$mirror")）..."
    if run_chezmoi_init "$candidate_url"; then
      used_mirror="$mirror"
      break
    fi

    # 若仓库已克隆下来，说明失败发生在配置/提示阶段而非网络，直接退出避免重复提示
    if [ -d "$repo_dir/.git" ]; then
      exit 1
    fi
    rm -rf -- "$repo_dir"
    log_warn "通过 $(mirror_label "$mirror") 克隆 dotfiles 失败，尝试下一个源..."
  done

  if [ -z "$used_mirror" ]; then
    log_err "所有镜像源与官方 GitHub 均无法初始化 $REPO_HTTPS。"
    exit 1
  fi

  # 应用配置（包含 run_once_before_ 安装 git/zsh 与 .chezmoiexternal.toml.tmpl 多源自动回退拉取 OMZ）
  run_chezmoi_apply

  # 保证后续 git push 始终直连官方 GitHub，避免凭据经过第三方镜像
  if [ "$used_mirror" != "DIRECT" ] && command -v git >/dev/null 2>&1 && [ -d "$repo_dir/.git" ]; then
    git -C "$repo_dir" remote set-url --push origin "$REPO_HTTPS"
  fi
}

main "$@"
