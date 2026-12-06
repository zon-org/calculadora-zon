<#
.SYNOPSIS
Detecta cuerpos de issues con texto corrupto por la consola de Windows.

.DESCRIPTION
Cuando la salida de `gh` se captura en PowerShell sin forzar UTF-8 y se vuelve a
subir, los acentos se convierten en mojibake (├║, Ôö£┬«) y los saltos de línea
pueden colapsar. Este script es de solo lectura: revisa los issues abiertos y
sale con código 1 si encuentra corrupción.

.PARAMETER Issue
Números de issue a revisar. Por defecto revisa todos los abiertos.

.PARAMETER SelfTest
No consulta GitHub: verifica que las reglas detecten casos conocidos y que no
marquen un cuerpo sano. Útil para validar el propio script.

.EXAMPLE
pwsh -NoProfile -File scripts/check-issue-text.ps1
.EXAMPLE
pwsh -NoProfile -File scripts/check-issue-text.ps1 -Issue 14,24
#>
[CmdletBinding()]
param(
    [int[]]$Issue,
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new()
$repo = 'zon-org/calculadora-zon'

$patterns = [ordered]@{
    'replacement-char'  = [char]0xFFFD
    'box-drawing'       = '[\u2500-\u257F]'
    'double-mojibake'   = 'Ôö|├[│║íóúñÁÉÍÓÚ]'
    'single-mojibake'   = '├[│║áéíóúñüÁÉÍÓÚÜ]'
    'latin1-mojibake'   = 'Ã[\u0080-\u00BF]|Â[\u0080-\u00BF]'
    'literal-backslash' = '\\[nr]'
}

function Get-Findings([string]$Body) {
    $found = @()
    foreach ($name in $patterns.Keys) {
        if ($Body -match $patterns[$name]) { $found += $name }
    }
    if ($Body -match '^\s*##\s' -and $Body -notmatch "`n") { $found += 'collapsed-newlines' }
    if ($Body.Length -gt 400 -and $Body -notmatch "`n") { $found += 'single-line-body' }
    return $found
}

if ($SelfTest) {
    $samples = @(
        @{ Name = 'sano'; Body = "## Area`ndocs`n`n## Type`nFeature`n`n## Contexto y objetivo`nAñade únicamente el índice de Córdoba."

        },
        @{ Name = 'mojibake-simple'; Body = 'Busqu├⌐ issues duplicados' },
        @{ Name = 'mojibake-doble'; Body = 'El tamaÔö£ÔûÆo del mapa' },
        @{ Name = 'colapsado'; Body = '## AreaInfra## TypeDeploy## Context & GoalTexto largo con secciones' },
        @{ Name = 'literal-n'; Body = 'linea uno\nlinea dos' }
    )
    $failures = 0
    foreach ($s in $samples) {
        $f = Get-Findings $s.Body
        $expectClean = ($s.Name -eq 'sano')
        $ok = if ($expectClean) { $f.Count -eq 0 } else { $f.Count -gt 0 }
        Write-Host ("{0} {1}: {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $s.Name, $(if ($f.Count) { $f -join ', ' } else { 'sin hallazgos' }))
        if (-not $ok) { $failures++ }
    }
    if ($failures) { exit 1 } else { exit 0 }
}

$numbers = if ($Issue) { $Issue } else { (gh issue list --repo $repo --state open --limit 200 --json number | ConvertFrom-Json).number }
$corrupt = 0

foreach ($n in $numbers) {
    $body = (gh api "repos/$repo/issues/$n" --jq '.body') -join "`n"
    $findings = Get-Findings $body
    if ($findings) {
        $corrupt++
        Write-Host ("#{0}  {1}" -f $n, ($findings -join ', '))
    }
}

if ($corrupt) {
    Write-Host ""
    Write-Host "$corrupt issue(s) con texto corrupto. Corregí el cuerpo con un archivo UTF-8 y --body-file."
    exit 1
}

Write-Host "OK: $($numbers.Count) issue(s) sin corrupción de texto."
exit 0
