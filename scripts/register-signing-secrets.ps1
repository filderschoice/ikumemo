<#
.SYNOPSIS
    リリース署名情報を、リポジトリ外の暗号化ファイルへ登録する。

.DESCRIPTION
    local.propertiesにRELEASE_*の4項目があればそれを取り込み、無ければ入力を求める。
    値はSecureStringとしてExport-Clixmlで保存する（WindowsのDPAPIにより、同じPCの同じ
    ユーザーだけが復号できる）。値は画面へ表示しない。local.propertiesは変更しない。
    PCの再セットアップでは復号できなくなるため、原本はパスワードマネージャーにも保管する。

.PARAMETER Force
    既存の署名情報ファイルを上書きする。
#>
param(
    [string]$SecretsFile = (Join-Path $env:USERPROFILE ".secrets\android\ikumemo.xml"),
    [string]$PropertiesFile = (Join-Path (Split-Path -Parent $PSScriptRoot) "local.properties"),
    [switch]$Force
)

$ErrorActionPreference = "Stop"

if ((Test-Path -LiteralPath $SecretsFile) -and -not $Force) {
    throw "既に登録されています（上書きは-Force）: $SecretsFile"
}

$names = "RELEASE_STORE_FILE", "RELEASE_STORE_PASSWORD", "RELEASE_KEY_ALIAS", "RELEASE_KEY_PASSWORD"
$found = @{}
if (Test-Path -LiteralPath $PropertiesFile) {
    foreach ($line in Get-Content -LiteralPath $PropertiesFile -Encoding latin1) {
        if ($line -match "^\s*(RELEASE_[A-Z_]+)\s*=\s*(.*)$") {
            $name = $Matches[1]
            $raw = $Matches[2]
            # \\ を除いてから調べる（\\repo のような区切りと次の文字を \r などと取り違えない）。
            if (($raw -replace "\\\\", "") -cmatch "\\[utnrf]") {
                throw "${name}に未対応のエスケープがあります。local.propertiesを退避して手入力してください。"
            }
            # Java Propertiesのエスケープ（\: \= \\ など）を戻す。
            $found[$name] = $raw -replace "\\(.)", '$1'
        }
    }
}

$secrets = @{}
foreach ($name in $names) {
    if ($found[$name]) {
        $secrets[$name] = ConvertTo-SecureString $found[$name] -AsPlainText -Force
    } else {
        $secrets[$name] = Read-Host -Prompt $name -AsSecureString
    }
    if ($secrets[$name].Length -eq 0) { throw "${name}が空です。" }
}

New-Item -ItemType Directory -Force (Split-Path -Parent $SecretsFile) | Out-Null
$secrets | Export-Clixml -LiteralPath $SecretsFile

Write-Host "登録しました: $SecretsFile"
