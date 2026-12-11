<#
  Gera o "Boost Performance CS2_v.NN.exe" no Windows, sem instalar nada:
  usa o compilador C# que já vem com o .NET Framework 4 do Windows.

  Como usar (PowerShell, na pasta do repositório):
      powershell -ExecutionPolicy Bypass -File build\build.ps1

  Saída: pasta dist\  ->  Boost Performance CS2_v.NN.exe  +  pasta Boost Performance CS2_v.NN\
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
$src = Join-Path $raiz 'src'
$ps1 = Join-Path $src 'Boost Performance CS2.ps1'

# versão lida do próprio app ($AppVersaoTxt = 'v.20')
$m = [regex]::Match([IO.File]::ReadAllText($ps1), "\`$AppVersaoTxt\s*=\s*'v\.(\d+)'")
if (-not $m.Success) { throw 'Não achei $AppVersaoTxt no app.' }
$n = [int]$m.Groups[1].Value
$versao = 'v.{0:D2}' -f $n
$versaoNum = "0.$n.0.0"
$nome = "Boost Performance CS2_$versao"

$dist = Join-Path $raiz 'dist'
$tmp = Join-Path $dist 'tmp'
$pasta = Join-Path $dist $nome
New-Item -ItemType Directory -Force -Path $tmp, $pasta | Out-Null

# LEIA-ME e lançador com a versão
$leia = Join-Path $pasta 'LEIA-ME.txt'
$txt = [IO.File]::ReadAllText((Join-Path $src 'LEIA-ME.txt')).Replace('__VERSAO__', $versao)
[IO.File]::WriteAllText($leia, $txt, (New-Object System.Text.UTF8Encoding($true)))
Copy-Item $ps1, (Join-Path $src 'Abrir Boost Performance CS2.cmd') -Destination $pasta -Force
$cs = Join-Path $tmp 'Launcher.cs'
$codigo = [IO.File]::ReadAllText((Join-Path $raiz 'launcher\Launcher.cs')).Replace('__VERSAONUM__', $versaoNum).Replace('__VERSAO__', $versao)
[IO.File]::WriteAllText($cs, $codigo, (New-Object System.Text.UTF8Encoding($true)))

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { throw 'Não achei o csc.exe do .NET Framework 4.' }

$exe = Join-Path $dist "$nome.exe"
& $csc /nologo /target:winexe /platform:anycpu /optimize+ `
    "/win32icon:$(Join-Path $raiz 'launcher\icone.ico')" `
    "/resource:$(Join-Path $pasta 'Boost Performance CS2.ps1'),Boost Performance CS2.ps1" `
    "/resource:$leia,LEIA-ME.txt" `
    "/out:$exe" $cs
if ($LASTEXITCODE -ne 0) { throw "csc falhou ($LASTEXITCODE)" }
Remove-Item $tmp -Recurse -Force
Write-Host "Pronto: $exe" -ForegroundColor Green
