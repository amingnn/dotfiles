{{- $defaultProxy := (index . "proxy") | default "http://127.0.0.1:7890" -}}
# PowerShell Profile（由 chezmoi 托管，PowerShell 7 与 Windows PowerShell 5.1 共用）

# 1. 控制台 UTF-8 编码（避免中文路径与 git 输出乱码）
try {
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [Console]::InputEncoding = $utf8NoBom
    [Console]::OutputEncoding = $utf8NoBom
    $OutputEncoding = $utf8NoBom
} catch {
    # 无交互式控制台句柄时忽略
}

# 2. PSReadLine 历史预测与键位优化（兼容 Windows PowerShell 5.1 与 PowerShell 7）
if ($Host.Name -eq 'ConsoleHost') {
    if (-not (Get-Module -Name PSReadLine)) {
        Import-Module -Name PSReadLine -ErrorAction SilentlyContinue
    }
    if (Get-Module -Name PSReadLine) {
        try {
            Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
            Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
            Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete

            $setOptionCmd = Get-Command -Name Set-PSReadLineOption -ErrorAction SilentlyContinue
            if ($setOptionCmd -and $setOptionCmd.Parameters.ContainsKey('PredictionSource') -and -not [Console]::IsOutputRedirected) {
                Set-PSReadLineOption -PredictionSource History
            }
        } catch {
            # 旧版 PSReadLine 或受限终端下静默跳过
        }
    }
}

# 3. 终端代理快捷开关
$script:DefaultProxy = '{{ $defaultProxy | replace "'" "''" }}'

function pon {
    param([string]$ProxyUrl = $script:DefaultProxy)
    if ([string]::IsNullOrWhiteSpace($ProxyUrl)) {
        Write-Warning '未指定代理地址，请传入参数，例如：pon http://127.0.0.1:7890'
        return
    }
    $env:HTTP_PROXY = $ProxyUrl
    $env:HTTPS_PROXY = $ProxyUrl
    $env:ALL_PROXY = $ProxyUrl
    Write-Host "[proxy] 已开启：$ProxyUrl"
}

function poff {
    Remove-Item Env:HTTP_PROXY, Env:HTTPS_PROXY, Env:ALL_PROXY -ErrorAction SilentlyContinue
    Write-Host '[proxy] 已关闭'
}

function pstatus {
    if ($env:HTTP_PROXY -or $env:HTTPS_PROXY -or $env:ALL_PROXY) {
        Write-Host "[proxy] HTTP_PROXY=$($env:HTTP_PROXY)  HTTPS_PROXY=$($env:HTTPS_PROXY)  ALL_PROXY=$($env:ALL_PROXY)"
    } else {
        Write-Host "[proxy] 未开启（默认地址：$script:DefaultProxy）"
    }
}

# 4. chezmoi 常用快捷命令（对齐 dot_alias）
function c { chezmoi @args }
function cdiff { chezmoi diff --exclude externals @args }
function capply { chezmoi apply -v @args }
function ccd { chezmoi cd @args }
function ctree { chezmoi managed --tree @args }
function clist { chezmoi managed --include=files @args }
function clistg {
    chezmoi managed @args | Where-Object { $_ -notmatch '^(\.oh-my-zsh|\.chezmoiscripts)' }
}

# 5. Git 常用快捷命令（对齐 dot_alias）
function gstatus { git status @args }
function gpull { git pull @args }
function gpush { git push @args }
function gpushf { git push --force @args }
function gadd { git add @args }
function gadda { git add --all @args }
function gcommit { git commit -m @args }
function gcommita { git commit --amend @args }
function gcommitan { git commit --amend --no-edit @args }
function greseth { git reset --hard @args }
function gbranch { git branch @args }
function gcheckout { git checkout @args }
function gcheckoutb { git checkout -b @args }
function gmerge { git merge @args }
function glog { git log --oneline --decorate @args }
function gloga {
    git log --graph --pretty='%Cred%h%Creset -%C(auto)%d%Creset %s %Cgreen(%ar) %C(bold blue)<%an>%Creset' --all @args
}

# 6. 项目目录快速跳转（对齐 Zsh 的 cdp）
function cdp {
    param([string]$SubDir = '')
    $target = Join-Path $HOME 'project'
    if ($SubDir) {
        $target = Join-Path $target $SubDir
    }
    Set-Location -Path $target
}

Register-ArgumentCompleter -CommandName cdp -ParameterName SubDir -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete)
    $base = Join-Path $HOME 'project'
    if (Test-Path -Path $base -PathType Container) {
        Get-ChildItem -Path $base -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "$wordToComplete*" } |
            ForEach-Object {
                [System.Management.Automation.CompletionResult]::new($_.Name, $_.Name, 'ParameterValue', $_.Name)
            }
    }
}

# 7. 本机私有扩展（不纳入 Git 管理）
$localProfile = Join-Path $HOME '.profile.local.ps1'
if (Test-Path -Path $localProfile -PathType Leaf) {
    . $localProfile
}
