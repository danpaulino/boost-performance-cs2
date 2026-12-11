<#
  Boost Performance CS2  v.20  -  Assistente em etapas
  ------------------------------------------------------------
  As 9 etapas estao prontas. Cada etapa guarda o que mudou para o botao Desfazer.
  Nao injeta nada no CS2 e nao mexe no jogo enquanto ele roda (seguro p/ VAC e FACEIT).

  Abra pelo "Boost Performance CS2_v.NN.exe" ou pelo "Abrir Boost Performance CS2.cmd".
  Criado por DNL - https://steamcommunity.com/id/danninu/
#>
param([string]$ExePath = '')

$ErrorActionPreference = 'Stop'
$AppVersion  = '0.14.0'
$AppNome     = 'Boost Performance CS2'
$AppVersaoTxt = 'v.20'
$AppDir      = Join-Path $env:LOCALAPPDATA 'BoostPerformanceCS2'
$ResultDir   = Join-Path $AppDir 'resultados'
$LogFile     = Join-Path $AppDir 'log.txt'
$ToolsDir    = Join-Path $env:LOCALAPPDATA 'BoostPerformanceCS2\ferramentas'   # fora da pasta da versao: vale para todas as versoes
$BenchMapId  = '3240880604'   # "CS2 FPS BENCHMARK DUST2" (Oficina da Steam)

# =====================================================================
#  ADMINISTRADOR (reabre a si mesmo pedindo permissao)
# =====================================================================
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    try {
        Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"", '-ExePath', "`"$ExePath`"")
    } catch {
        Add-Type -AssemblyName PresentationFramework
        [System.Windows.MessageBox]::Show(
            "O Boost Performance CS2 precisa de permissão de administrador para ler o TPM e, nas próximas etapas, ajustar o Windows.`n`nAbra de novo e clique em 'Sim'.",
            'Boost Performance CS2', 'OK', 'Warning') | Out-Null
    }
    exit
}

New-Item -ItemType Directory -Force -Path $AppDir, $ResultDir | Out-Null
function Log($m) { try { Add-Content -Path $LogFile -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $m) -Encoding UTF8 } catch {} }
Log "==== $AppNome $AppVersaoTxt iniciado ===="

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# =====================================================================
#  CODIGO NATIVO: monitores e taxas de atualizacao
# =====================================================================
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class Cs2BoostTela {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion; public short dmDriverVersion; public short dmSize;
        public short dmDriverExtra; public int dmFields;
        public int dmPositionX; public int dmPositionY;
        public int dmDisplayOrientation; public int dmDisplayFixedOutput;
        public short dmColor; public short dmDuplex; public short dmYResolution;
        public short dmTTOption; public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels; public int dmBitsPerPel;
        public int dmPelsWidth; public int dmPelsHeight;
        public int dmDisplayFlags; public int dmDisplayFrequency;
        public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType;
        public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct DISPLAY_DEVICE {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]  public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE dd, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE dm);

    static DEVMODE Novo() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }

    // "saida|gpu|monitor|primario|largura|altura|hz|maiorHzNaResolucaoAtual|maiorLargura|maiorAltura"
    public static string[] Monitores() {
        var lista = new List<string>();
        for (uint i = 0; ; i++) {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE(); dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
            if ((dd.StateFlags & 0x1) == 0) continue;   // so os ligados na area de trabalho

            DISPLAY_DEVICE mon = new DISPLAY_DEVICE(); mon.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            string nomeMon = EnumDisplayDevices(dd.DeviceName, 0, ref mon, 0) ? mon.DeviceString : "";

            DEVMODE atual = Novo();
            EnumDisplaySettings(dd.DeviceName, -1, ref atual);

            int maxHz = 0, maxW = 0, maxH = 0;
            for (int m = 0; ; m++) {
                DEVMODE d = Novo();
                if (!EnumDisplaySettings(dd.DeviceName, m, ref d)) break;
                if (d.dmPelsWidth == atual.dmPelsWidth && d.dmPelsHeight == atual.dmPelsHeight && d.dmDisplayFrequency > maxHz)
                    maxHz = d.dmDisplayFrequency;
                if ((long)d.dmPelsWidth * d.dmPelsHeight > (long)maxW * maxH) { maxW = d.dmPelsWidth; maxH = d.dmPelsHeight; }
            }
            bool primario = (dd.StateFlags & 0x4) != 0;
            lista.Add(string.Join("|", new string[] {
                dd.DeviceName, dd.DeviceString, nomeMon, primario ? "1" : "0",
                atual.dmPelsWidth.ToString(), atual.dmPelsHeight.ToString(), atual.dmDisplayFrequency.ToString(),
                maxHz.ToString(), maxW.ToString(), maxH.ToString() }));
        }
        return lista.ToArray();
    }

    [DllImport("user32.dll", CharSet = CharSet.Ansi, EntryPoint = "ChangeDisplaySettingsExA")]
    static extern int ChangeDisplaySettingsEx(string deviceName, ref DEVMODE dm, IntPtr hwnd, int flags, IntPtr lParam);

    // Troca SO a taxa de atualizacao (mantem a resolucao) e grava no Windows (CDS_UPDATEREGISTRY).
    // Retorno: 0 = ok | 1 = precisa reiniciar | negativo = recusado
    [DllImport("user32.dll", CharSet = CharSet.Ansi, EntryPoint = "ChangeDisplaySettingsExA")]
    static extern int ChangeDisplaySettingsExNull(string deviceName, IntPtr dm, IntPtr hwnd, int flags, IntPtr lParam);

    // Maior Hz que o monitor aceita numa resolucao (0 = nao aceita)
    public static int MaiorHz(string device, int w, int h) {
        int melhor = 0;
        for (int m = 0; ; m++) {
            DEVMODE d = Novo();
            if (!EnumDisplaySettings(device, m, ref d)) break;
            if (d.dmPelsWidth == w && d.dmPelsHeight == h && d.dmDisplayFrequency > melhor) melhor = d.dmDisplayFrequency;
        }
        return melhor;
    }

    // Troca TEMPORARIA (CDS_FULLSCREEN): nao grava no Windows; reiniciar o PC tambem desfaz
    public static int MudarTemporario(string device, int w, int h, int hz) {
        DEVMODE d = Novo();
        EnumDisplaySettings(device, -1, ref d);
        d.dmPelsWidth = w; d.dmPelsHeight = h; d.dmDisplayFrequency = hz;
        d.dmFields = 0x80000 | 0x100000 | 0x400000;
        return ChangeDisplaySettingsEx(device, ref d, IntPtr.Zero, 0x4, IntPtr.Zero);
    }

    // Volta para a resolucao salva no Windows
    public static int Restaurar(string device) {
        return ChangeDisplaySettingsExNull(device, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero);
    }

    public static int MudarHz(string device, int hz) {
        DEVMODE d = Novo();
        EnumDisplaySettings(device, -1, ref d);
        d.dmDisplayFrequency = hz;
        d.dmFields = 0x80000 | 0x100000 | 0x400000;
        return ChangeDisplaySettingsEx(device, ref d, IntPtr.Zero, 0x1, IntPtr.Zero);
    }
}
"@

Add-Type -TypeDefinition @"
using System;
using System.Threading;
using System.Runtime.InteropServices;

// Digita no CS2 como um teclado (igual a um macro): traz a janela para frente,
// abre o console (tecla a esquerda do 1, por posicao fisica) e cola o comando.
public static class Cs2BoostTeclado {
    [StructLayout(LayoutKind.Sequential)]
    struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)]
    struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)]
    struct INPUT { public uint type; public INPUTUNION u; }

    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint mapType);

    const uint KEYUP = 0x0002;

    static void Tecla(ushort vk, ushort scan, bool solta) {
        INPUT[] i = new INPUT[1];
        i[0].type = 1;
        i[0].u.ki.wVk = vk;
        i[0].u.ki.wScan = scan;
        i[0].u.ki.dwFlags = solta ? KEYUP : 0;
        SendInput(1, i, Marshal.SizeOf(typeof(INPUT)));
    }
    // tecla pelo codigo virtual (Enter, Esc, ScrollLock, V...)
    public static void PressionarVk(ushort vk) {
        ushort sc = (ushort)MapVirtualKey(vk, 0);
        Tecla(vk, sc, false); Thread.Sleep(60); Tecla(vk, sc, true); Thread.Sleep(100);
    }
    // tecla pela POSICAO fisica (0x29 = a esquerda do 1, tecla do console em qualquer teclado)
    public static void PressionarPosicao(ushort scan) {
        ushort vk = (ushort)MapVirtualKey(scan, 1);
        Tecla(vk, scan, false); Thread.Sleep(60); Tecla(vk, scan, true); Thread.Sleep(100);
    }
    public static void Colar() {
        ushort sc = (ushort)MapVirtualKey(0x11, 0);
        Tecla(0x11, sc, false); Thread.Sleep(60); PressionarVk(0x56); Tecla(0x11, sc, true); Thread.Sleep(150);
    }

    public static bool Focar(IntPtr h) {
        if (h == IntPtr.Zero) return false;
        keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, KEYUP, UIntPtr.Zero);   // libera a troca de janela
        if (IsIconic(h)) ShowWindow(h, 9);
        SetForegroundWindow(h);
        Thread.Sleep(600);
        return GetForegroundWindow() == h;
    }
}
"@

# =====================================================================
#  UTILITARIOS
# =====================================================================
function Pump {
    # deixa a janela se redesenhar entre uma leitura e outra
    $frame = New-Object System.Windows.Threading.DispatcherFrame
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.BeginInvoke(
        [System.Windows.Threading.DispatcherPriority]::Background,
        [System.Windows.Threading.DispatcherOperationCallback]{ param($f) $f.Continue = $false; $null },
        $frame) | Out-Null
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)
}

function Open-AsUser($target) {
    # abre link/URL pelo Explorer, assim o navegador e a Steam NAO abrem como administrador
    Start-Process explorer.exe -ArgumentList "`"$target`""
}

function Ask($texto, $titulo = 'Boost Performance CS2') {
    return ([System.Windows.MessageBox]::Show($texto, $titulo, 'YesNo', 'Question') -eq 'Yes')
}
function Say($texto, $icone = 'Information') {
    [System.Windows.MessageBox]::Show($texto, 'Boost Performance CS2', 'OK', $icone) | Out-Null
}

function Get-RegValue($path, $name) {
    # a virgula impede o PowerShell de desmontar um byte[] (REG_BINARY) em itens soltos ao retornar
    try { $p = Get-ItemProperty -Path $path -Name $name -ErrorAction Stop; return , $p.$name } catch { return $null }
}

function Format-GB($bytes) { if (-not $bytes) { return '?' } ; return ('{0:N0} GB' -f ($bytes / 1GB)) }

function Find-Steam {
    $p = Get-RegValue 'HKCU:\Software\Valve\Steam' 'SteamPath'
    if (-not $p) { $p = Get-RegValue 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' 'InstallPath' }
    if (-not $p) { return $null }
    $p = $p -replace '/', '\'
    if (Test-Path (Join-Path $p 'steam.exe')) { return $p } else { return $null }
}

function Get-SteamLibraries($steam) {
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
            $libs += ($m.Groups[1].Value -replace '\\\\', '\')
        }
    }
    return @($libs | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique)
}

function Send-ToClaude($texto) {
    # sempre copia (garantia), e tenta abrir o Claude ja com o texto escrito
    try { [System.Windows.Clipboard]::SetText($texto) } catch { Log "Clipboard: $($_.Exception.Message)" }
    $temDesktop = Test-Path 'Registry::HKEY_CLASSES_ROOT\claude'
    if ($temDesktop) {
        # O link claude://...?q= passado pelo Explorer era CORTADO em ~260 caracteres (so chegava o comeco do texto).
        # Agora: abre uma conversa nova, traz a janela do Claude para frente e cola o texto inteiro (Ctrl+V).
        Open-AsUser 'claude://claude.ai/new'
        $janela = $null; $t0 = Get-Date
        while (((Get-Date) - $t0).TotalSeconds -lt 20 -and -not $janela) {
            Pump; Start-Sleep -Milliseconds 300
            $janela = Get-Process claude -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.MainWindowTitle } | Select-Object -First 1
        }
        $colou = $false
        if ($janela) {
            $t1 = Get-Date; while (((Get-Date) - $t1).TotalSeconds -lt 3) { Pump; Start-Sleep -Milliseconds 200 }   # tempo para a conversa nova carregar
            try { [System.Windows.Clipboard]::SetText($texto) } catch {}
            if ([Cs2BoostTeclado]::Focar($janela.MainWindowHandle)) { Start-Sleep -Milliseconds 400; [Cs2BoostTeclado]::Colar(); $colou = $true }
        }
        Log "Claude: janela $(if ($janela) { 'encontrada' } else { 'nao encontrada' }), colou=$colou, $($texto.Length) caracteres"
        if ($colou) { Say "Colei o texto inteiro no Claude ($($texto.Length) caracteres).`n`nConfira e clique em Enviar.`n(Se a caixa ficou vazia: clique nela e aperte Ctrl+V. O texto está copiado.)" }
        else { Say "O texto foi COPIADO.`n`nNo Claude, clique na caixa de mensagem, aperte Ctrl+V e depois Enviar." }
    } else {
        Open-AsUser 'https://claude.ai/new'
        Say "O diagnóstico foi COPIADO.`n`nO Claude vai abrir no navegador: clique na caixa de mensagem, aperte Ctrl+V e depois Enviar."
    }
}

# =====================================================================
#  ETAPA 1 - DIAGNOSTICO (somente leitura)
# =====================================================================
$script:Diag     = [ordered]@{}
$script:Sections = New-Object System.Collections.ArrayList
$script:Achados  = New-Object System.Collections.ArrayList
$script:Info     = [ordered]@{ Notebook = $false; Cs2Root = $null; Cs2Lib = $null; Steam = $null; MapaOk = $false; PresentMon = $null }

function Nova-Linha($label, $valor, $status = 'info') { [pscustomobject]@{ L = $label; V = [string]$valor; S = $status } }
function Add-Section($titulo, $linhas) { [void]$script:Sections.Add([pscustomobject]@{ T = $titulo; Rows = @($linhas) }) }
function Add-Achado($nivel, $texto, $dica) {
    # nivel: alto | medio | baixo
    [void]$script:Achados.Add([pscustomobject]@{ N = $nivel; T = $texto; D = $dica })
}

function Test-Notebook {
    try {
        $tipos = (Get-CimInstance Win32_SystemEnclosure).ChassisTypes
        if ($tipos | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }) { return $true }
    } catch {}
    try { if (Get-CimInstance Win32_Battery) { return $true } } catch {}
    return $false
}

function Diag-Processador {
    $c = Get-CimInstance Win32_Processor | Select-Object -First 1
    $nome = ($c.Name -replace '\s+', ' ').Trim()
    $script:Diag.Processador = [ordered]@{ Nome = $nome; Nucleos = $c.NumberOfCores; Threads = $c.NumberOfLogicalProcessors; ClockMaxMHz = $c.MaxClockSpeed }
    $script:Info.Notebook = Test-Notebook
    $tipo = if ($script:Info.Notebook) { 'Notebook' } else { 'Desktop (PC de mesa)' }
    Add-Section 'Processador' @(
        (Nova-Linha 'Modelo' $nome),
        (Nova-Linha 'Núcleos / threads' "$($c.NumberOfCores) núcleos / $($c.NumberOfLogicalProcessors) threads"),
        (Nova-Linha 'Tipo de PC' $tipo)
    )
}

function Diag-Video {
    $vcs  = @(Get-CimInstance Win32_VideoController)
    $drvs = @()
    try { $drvs = @(Get-CimInstance Win32_PnPSignedDriver -Filter "DeviceClass='DISPLAY'") } catch {}
    $classe = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    $chaves = @(Get-ChildItem $classe -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })

    $lista = @(); $linhas = @(); $temDedicada = $false
    foreach ($vc in $vcs) {
        $nome = "$($vc.Name)".Trim()
        $drv  = $drvs | Where-Object { $_.DeviceID -eq $vc.PNPDeviceID } | Select-Object -First 1
        $fab  = if ($nome -match 'NVIDIA') { 'NVIDIA' } elseif ($nome -match 'AMD|Radeon') { 'AMD' } elseif ($nome -match 'Intel') { 'Intel' } else { 'Outro' }
        $integrada = ($fab -eq 'Intel' -and $nome -notmatch 'Arc') -or ($fab -eq 'AMD' -and $nome -match 'Radeon\(TM\) Graphics|Radeon Graphics|Vega \d') -or ($nome -match 'Basic Display|Microsoft')
        if (-not $integrada -and $fab -ne 'Outro') { $temDedicada = $true }

        $provedor = if ($drv) { "$($drv.DriverProviderName)" } else { '' }
        $generico = ($nome -match 'Basic Display|Microsoft Basic') -or ($provedor -match '^Microsoft')
        $data = $null
        if ($drv -and $drv.DriverDate) { $data = [datetime]$drv.DriverDate } elseif ($vc.DriverDate) { $data = [datetime]$vc.DriverDate }
        $idadeDias = if ($data) { [int]((Get-Date) - $data).TotalDays } else { $null }

        $versao = "$($vc.DriverVersion)"
        $versaoAmigavel = $versao
        if ($fab -eq 'NVIDIA' -and $versao) {
            $d = $versao -replace '\.', ''
            if ($d.Length -ge 5) { $u = $d.Substring($d.Length - 5); $versaoAmigavel = '{0}.{1}  ({2})' -f $u.Substring(0, 3), $u.Substring(3), $versao }
        }

        $vram = $null
        foreach ($k in $chaves) {
            $desc = Get-RegValue $k.PSPath 'DriverDesc'
            if ($desc -and $desc.Trim() -eq $nome) {
                $q = Get-RegValue $k.PSPath 'HardwareInformation.qwMemorySize'
                if ($q) { $vram = [double]$q; break }
                $m = Get-RegValue $k.PSPath 'HardwareInformation.MemorySize'
                if ($m -is [byte[]]) { $vram = [double][BitConverter]::ToUInt32($m, 0) } elseif ($m) { $vram = [double]$m }
                if ($vram) { break }
            }
        }

        $rebar = $null
        if ($fab -eq 'NVIDIA') {
            $smi = @("$env:SystemRoot\System32\nvidia-smi.exe", "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
            if ($smi) {
                try {
                    $out = (& $smi -q -d MEMORY 2>$null) -join "`n"
                    $mm = [regex]::Match($out, '(?s)BAR1 Memory Usage\s+Total\s*:\s*(\d+)\s*MiB')
                    if ($mm.Success) { $rebar = ([int]$mm.Groups[1].Value -gt 256) }
                } catch {}
            }
        }

        $lista += [ordered]@{ Nome = $nome; Fabricante = $fab; Integrada = $integrada; Driver = $versao; DriverData = $(if ($data) { $data.ToString('yyyy-MM-dd') } else { $null }); Provedor = $provedor; Generico = $generico; VramGB = $(if ($vram) { [math]::Round($vram / 1GB, 1) } else { $null }); ResizableBar = $rebar }

        $titulo = if ($integrada) { "$nome (integrada)" } else { $nome }
        $linhas += Nova-Linha 'Placa de vídeo' $titulo
        if ($vram) { $linhas += Nova-Linha '   Memória de vídeo' (Format-GB $vram) }
        if ($generico) {
            $linhas += Nova-Linha '   Driver' "GENÉRICO da Microsoft ($versao)" 'ruim'
            Add-Achado 'alto' "Driver de vídeo genérico em: $nome" 'Instale o driver oficial do fabricante (Etapa 3). Com driver genérico o CS2 perde muito desempenho.'
        } else {
            $st = if ($idadeDias -gt 180) { 'aviso' } else { 'ok' }
            $txtData = if ($data) { " - de $($data.ToString('dd/MM/yyyy'))" } else { '' }
            $linhas += Nova-Linha '   Driver' "Oficial $provedor $versaoAmigavel$txtData" $st
            if ($idadeDias -gt 180 -and -not $integrada) { Add-Achado 'medio' "Driver de vídeo com mais de 6 meses ($nome)" 'Atualize pelo app oficial (Etapa 3). Drivers novos costumam trazer correções para o CS2.' }
        }
        if ($null -ne $rebar) {
            $linhas += Nova-Linha '   Resizable BAR' $(if ($rebar) { 'Ligado' } else { 'Desligado' }) $(if ($rebar) { 'ok' } else { 'info' })
        }
    }
    if (-not $temDedicada) {
        Add-Achado 'medio' 'Este PC só tem placa de vídeo integrada' 'O FPS vai ser limitado pelo vídeo. Na Etapa 7, gráficos mais baixos fazem mais diferença do que ajustes do Windows.'
    }
    $script:Diag.Video = $lista
    Add-Section 'Placa de vídeo' $linhas
}

function Diag-Memoria {
    $mods = @(Get-CimInstance Win32_PhysicalMemory)
    $total = ($mods | Measure-Object Capacity -Sum).Sum
    $tipoCod = ($mods | Select-Object -First 1).SMBIOSMemoryType
    $conf = ($mods | Measure-Object ConfiguredClockSpeed -Maximum).Maximum
    if (-not $conf) { $conf = ($mods | Measure-Object Speed -Maximum).Maximum }
    $tipo = switch ($tipoCod) { 24 { 'DDR3' } 26 { 'DDR4' } 34 { 'DDR5' } default { if ($conf -ge 4400) { 'DDR5' } elseif ($conf -ge 1866) { 'DDR4' } else { '?' } } }
    $pentes = $mods.Count
    $gb = [math]::Round($total / 1GB)

    # XMP/EXPO: estimativa pela velocidade em uso x velocidade padrao (JEDEC)
    $xmp = 'indefinido'; $xmpTxt = 'Não deu para estimar'; $xmpSt = 'info'
    if ($script:Info.Notebook) {
        $xmpTxt = 'Notebook: normalmente não há opção de XMP/EXPO'; $xmp = 'notebook'
    } elseif ($tipo -eq 'DDR4') {
        if ($conf -le 2666) { $xmp = 'provavel_desligado'; $xmpTxt = "Provavelmente DESLIGADO (rodando a $conf MT/s)"; $xmpSt = 'ruim' }
        else { $xmp = 'provavel_ligado'; $xmpTxt = "Provavelmente ligado ($conf MT/s)"; $xmpSt = 'ok' }
    } elseif ($tipo -eq 'DDR5') {
        if ($conf -le 4800) { $xmp = 'provavel_desligado'; $xmpTxt = "Provavelmente DESLIGADO (rodando a $conf MT/s)"; $xmpSt = 'ruim' }
        elseif ($conf -le 5600) { $xmp = 'verificar'; $xmpTxt = "Confira na BIOS ($conf MT/s pode ser o padrão da memória)"; $xmpSt = 'aviso' }
        else { $xmp = 'provavel_ligado'; $xmpTxt = "Provavelmente ligado ($conf MT/s)"; $xmpSt = 'ok' }
    }

    $canal = if ($pentes -ge 2) { "Provável dual channel ($pentes pentes)" } else { 'Single channel (1 pente)' }
    $canalSt = if ($pentes -ge 2) { 'ok' } else { 'aviso' }
    $qtdSt = if ($gb -ge 16) { 'ok' } elseif ($gb -ge 8) { 'aviso' } else { 'ruim' }

    $script:Diag.Memoria = [ordered]@{ TotalGB = $gb; Tipo = $tipo; VelocidadeMTs = $conf; Pentes = $pentes; XMP = $xmp
        Modulos = @($mods | ForEach-Object { [ordered]@{ GB = [math]::Round($_.Capacity / 1GB); Fabricante = "$($_.Manufacturer)".Trim(); Modelo = "$($_.PartNumber)".Trim(); Velocidade = $_.ConfiguredClockSpeed } }) }

    Add-Section 'Memória RAM' @(
        (Nova-Linha 'Quantidade' "$gb GB $tipo" $qtdSt),
        (Nova-Linha 'Velocidade em uso' "$conf MT/s"),
        (Nova-Linha 'XMP / EXPO' $xmpTxt $xmpSt),
        (Nova-Linha 'Canais' $canal $canalSt)
    )
    if ($xmp -eq 'provavel_desligado') { Add-Achado 'alto' 'XMP/EXPO da memória provavelmente desligado' 'Ligar o XMP (Intel) ou EXPO (AMD) na BIOS costuma dar um ganho grande no CS2, que depende muito da memória. Veja o relatório final.' }
    if ($pentes -eq 1 -and -not $script:Info.Notebook) { Add-Achado 'alto' 'Memória em single channel (só 1 pente)' 'Com 2 pentes iguais (dual channel) o CS2 costuma ganhar bastante FPS mínimo.' }
    if ($gb -lt 8) { Add-Achado 'alto' "Pouca memória RAM ($gb GB)" 'O CS2 pede 8 GB no mínimo; 16 GB é o recomendado.' }
    elseif ($gb -lt 16) { Add-Achado 'medio' "Memória RAM no limite ($gb GB)" 'Feche navegador e Discord antes de jogar; 16 GB é o recomendado.' }
}

function Diag-PlacaMae {
    $b = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
    $bios = Get-CimInstance Win32_BIOS | Select-Object -First 1
    $dataBios = $null
    try { if ($bios.ReleaseDate) { $dataBios = ([datetime]$bios.ReleaseDate).ToString('dd/MM/yyyy') } } catch {}
    $script:Diag.PlacaMae = [ordered]@{ Fabricante = "$($b.Manufacturer)".Trim(); Modelo = "$($b.Product)".Trim(); Bios = "$($bios.SMBIOSBIOSVersion)".Trim(); BiosData = $dataBios }
    Add-Section 'Placa-mãe' @(
        (Nova-Linha 'Modelo' "$("$($b.Manufacturer)".Trim()) $("$($b.Product)".Trim())"),
        (Nova-Linha 'Versão da BIOS' $(if ($dataBios) { "$($bios.SMBIOSBIOSVersion) (de $dataBios)" } else { "$($bios.SMBIOSBIOSVersion)" }))
    )
}

function Diag-Steam {
    $steam = Find-Steam
    $script:Info.Steam = $steam
    $linhas = @()
    if (-not $steam) {
        $linhas += Nova-Linha 'Steam' 'Não encontrada' 'ruim'
        Add-Achado 'alto' 'Steam não encontrada' 'Instale a Steam e o CS2 antes de continuar.'
        $script:Diag.Steam = [ordered]@{ Encontrada = $false }
        Add-Section 'Steam e CS2' $linhas; return
    }
    $linhas += Nova-Linha 'Steam' $steam 'ok'
    foreach ($lib in (Get-SteamLibraries $steam)) {
        $root = Join-Path $lib 'steamapps\common\Counter-Strike Global Offensive'
        if (Test-Path (Join-Path $root 'game\bin\win64\cs2.exe')) { $script:Info.Cs2Root = $root; $script:Info.Cs2Lib = $lib; break }
    }
    if ($script:Info.Cs2Root) { $linhas += Nova-Linha 'CS2' $script:Info.Cs2Root 'ok' }
    else { $linhas += Nova-Linha 'CS2' 'Não encontrado' 'ruim'; Add-Achado 'alto' 'CS2 não encontrado' 'Instale o CS2 pela Steam antes de continuar.' }

    # mapa de benchmark da Oficina (fica na biblioteca onde o CS2 esta)
    $libsMapa = if ($script:Info.Cs2Lib) { @($script:Info.Cs2Lib) + (Get-SteamLibraries $steam) } else { Get-SteamLibraries $steam }
    foreach ($lib in $libsMapa) {
        if (Test-Path (Join-Path $lib "steamapps\workshop\content\730\$BenchMapId")) { $script:Info.MapaOk = $true; break }
    }
    $linhas += Nova-Linha 'Mapa de benchmark' $(if ($script:Info.MapaOk) { 'Instalado (CS2 FPS Benchmark - Dust2)' } else { 'Não instalado: use o botão "Abrir mapa na Oficina" abaixo' }) $(if ($script:Info.MapaOk) { 'ok' } else { 'aviso' })

    # PresentMon (captura de FPS da Etapa 2)
    $pm = Get-ChildItem $ToolsDir -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    $script:Info.PresentMon = if ($pm) { $pm.FullName } else { $null }
    $linhas += Nova-Linha 'Medidor de FPS (PresentMon)' $(if ($pm) { "Pronto: $($pm.Name)" } else { 'Ainda não baixado: use o botão "Baixar medidor de FPS" abaixo' }) $(if ($pm) { 'ok' } else { 'aviso' })

    $script:Diag.Steam = [ordered]@{ Encontrada = $true; Pasta = $steam; Cs2 = $script:Info.Cs2Root; MapaBenchmark = $script:Info.MapaOk; PresentMon = [bool]$pm }
    Add-Section 'Steam e CS2' $linhas
}

function Diag-Discos {
    $fisicos = @(Get-PhysicalDisk | Sort-Object { [int]$_.DeviceId })
    $discoCs2 = $null
    if ($script:Info.Cs2Root) {
        try {
            $letra = $script:Info.Cs2Root.Substring(0, 1)
            $discoCs2 = "$((Get-Partition -DriveLetter $letra | Get-Disk).Number)"
        } catch {}
    }
    $linhas = @(); $lista = @()
    foreach ($d in $fisicos) {
        $tipo = if ("$($d.BusType)" -eq 'NVMe') { 'SSD NVMe' } elseif ("$($d.MediaType)" -eq 'SSD') { 'SSD SATA' } elseif ("$($d.MediaType)" -eq 'HDD') { 'HD (disco mecânico)' } else { "$($d.MediaType) / $($d.BusType)" }
        $temCs2 = ($discoCs2 -ne $null -and "$($d.DeviceId)" -eq $discoCs2)
        $st = 'info'
        if ($temCs2) { $st = if ("$($d.MediaType)" -eq 'HDD') { 'aviso' } else { 'ok' } }
        $txt = "$("$($d.FriendlyName)".Trim()) - $tipo - $(Format-GB $d.Size)"
        if ($temCs2) { $txt += '   <- CS2 está aqui' }
        $linhas += Nova-Linha "Disco $($d.DeviceId)" $txt $st
        $lista += [ordered]@{ Disco = "$($d.DeviceId)"; Nome = "$($d.FriendlyName)".Trim(); Tipo = $tipo; GB = [math]::Round($d.Size / 1GB); TemCs2 = $temCs2 }
        if ($temCs2 -and "$($d.MediaType)" -eq 'HDD') { Add-Achado 'medio' 'O CS2 está instalado em HD (disco mecânico)' 'Mover o CS2 para um SSD reduz travadas e tempo de carregamento (Steam > Gerenciar > Mover pasta de instalação).' }
    }
    $script:Diag.Discos = $lista
    Add-Section 'Armazenamento' $linhas
}

function Diag-Windows {
    $os = Get-CimInstance Win32_OperatingSystem
    $cv = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $displayVer = Get-RegValue $cv 'DisplayVersion'
    $build = [int]$os.BuildNumber
    $win11 = $build -ge 22000
    $nome = "$($os.Caption)".Replace('Microsoft ', '')
    if ($win11 -and $nome -match 'Windows 10') { $nome = $nome -replace 'Windows 10', 'Windows 11' }

    # Plano de energia
    $plano = '?'
    try { $g = (powercfg /getactivescheme) -join ' '; $mm = [regex]::Match($g, '\(([^)]+)\)'); if ($mm.Success) { $plano = $mm.Groups[1].Value } } catch {}
    $planoRuim = $plano -match 'Econom|Power saver|Equilibrado.*bateria'

    # Bateria (notebook fora da tomada)
    $naBateria = $false
    try { $bat = Get-CimInstance Win32_Battery | Select-Object -First 1; if ($bat -and $bat.BatteryStatus -eq 1) { $naBateria = $true } } catch {}

    # Modo de Jogo / agendamento de GPU por hardware (so leitura, ajuste fica na Etapa 4)
    $gm = Get-RegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'
    $modoJogo = if ($null -eq $gm -or $gm -eq 1) { 'Ligado' } else { 'Desligado' }
    $hags = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    $hagsTxt = switch ($hags) { 2 { 'Ligado' } 1 { 'Desligado' } default { 'Padrão do Windows' } }

    $script:Diag.Windows = [ordered]@{ Versao = $nome; DisplayVersion = $displayVer; Build = $build; PlanoEnergia = $plano; NaBateria = $naBateria; ModoJogo = $modoJogo; AgendamentoGPU = $hagsTxt }
    $linhas = @(
        (Nova-Linha 'Versão' "$nome $displayVer (build $build)" $(if ($win11) { 'ok' } else { 'aviso' })),
        (Nova-Linha 'Plano de energia' $plano $(if ($planoRuim) { 'ruim' } else { 'info' })),
        (Nova-Linha 'Modo de Jogo' $modoJogo $(if ($modoJogo -eq 'Ligado') { 'ok' } else { 'aviso' })),
        (Nova-Linha 'Agendamento de GPU por hardware' $hagsTxt)
    )
    if ($script:Info.Notebook) { $linhas += Nova-Linha 'Energia' $(if ($naBateria) { 'NA BATERIA (fora da tomada)' } else { 'Na tomada' }) $(if ($naBateria) { 'ruim' } else { 'ok' }) }
    Add-Section 'Windows' $linhas

    if ($planoRuim) { Add-Achado 'medio' "Plano de energia em modo economia ($plano)" 'A Etapa 4 troca para Alto Desempenho (dá para desfazer).' }
    if ($naBateria) { Add-Achado 'alto' 'Notebook fora da tomada' 'Na bateria o processador e o vídeo ficam limitados. Jogue e faça o benchmark sempre na tomada.' }
}

function Diag-Faceit {
    # UEFI / Secure Boot: a chave State so existe em PC com UEFI
    $sbKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State'
    $uefi = Test-Path $sbKey
    if (-not $uefi) {
        try { $b = (bcdedit /enum '{current}') -join "`n"; if ($b -match 'winload\.efi') { $uefi = $true } } catch {}
    }
    $secure = ((Get-RegValue $sbKey 'UEFISecureBootEnabled') -eq 1)

    $tpmTxt = 'Não encontrado'; $tpm2 = $false
    try {
        $t = Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop
        if ($t) {
            $ver = ("$($t.SpecVersion)" -split ',')[0].Trim()
            $tpm2 = $ver -like '2.*'
            $ativo = $t.IsEnabled_InitialValue -and $t.IsActivated_InitialValue
            $tpmTxt = "Versão $ver" + $(if ($ativo) { ' (ativo)' } else { ' (desativado)' })
            $tpm2 = $tpm2 -and $ativo
        }
    } catch {}

    $vbs = '?'
    try {
        $dg = Get-CimInstance -Namespace 'root/Microsoft/Windows/DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
        $vbs = if ($dg.VirtualizationBasedSecurityStatus -eq 2) { 'Ligado' } else { 'Desligado' }
    } catch {}

    $win11 = $script:Diag.Windows.Build -ge 22000
    $script:Diag.Faceit = [ordered]@{ UEFI = $uefi; SecureBoot = $secure; TPM2 = $tpm2; Windows11 = $win11; VBS = $vbs }
    Add-Section 'Requisitos da FACEIT' @(
        (Nova-Linha 'Modo da BIOS' $(if ($uefi) { 'UEFI' } else { 'Legacy (antigo)' }) $(if ($uefi) { 'ok' } else { 'ruim' })),
        (Nova-Linha 'Secure Boot' $(if ($secure) { 'Ligado' } else { 'Desligado' }) $(if ($secure) { 'ok' } else { 'ruim' })),
        (Nova-Linha 'TPM 2.0' $tpmTxt $(if ($tpm2) { 'ok' } else { 'ruim' })),
        (Nova-Linha 'Windows 11' $(if ($win11) { 'Sim' } else { 'Não (Windows 10)' }) $(if ($win11) { 'ok' } else { 'ruim' })),
        (Nova-Linha 'VBS (segurança por virtualização)' $vbs)
    )
    $faltam = @()
    if (-not $uefi) { $faltam += 'UEFI' }
    if (-not $secure) { $faltam += 'Secure Boot' }
    if (-not $tpm2) { $faltam += 'TPM 2.0' }
    if (-not $win11) { $faltam += 'Windows 11' }
    if ($faltam.Count) {
        Add-Achado 'medio' ("Não atende à FACEIT: falta " + ($faltam -join ', ')) 'Não afeta o CS2 normal nem a Valve, só partidas na FACEIT. Secure Boot e TPM se ligam na BIOS; se o modo for Legacy, é preciso converter o disco para GPT antes.'
    }
}

function Diag-Monitores {
    $linhas = @(); $lista = @()
    foreach ($l in [Cs2BoostTela]::Monitores()) {
        $p = $l -split '\|'
        $m = [ordered]@{ Saida = $p[0]; Gpu = $p[1]; Monitor = $p[2]; Primario = ($p[3] -eq '1'); Largura = [int]$p[4]; Altura = [int]$p[5]; Hz = [int]$p[6]; HzMaximo = [int]$p[7]; MaxLargura = [int]$p[8]; MaxAltura = [int]$p[9] }
        $lista += $m
        $nome = if ($m.Monitor -and $m.Monitor -notmatch 'Gen[eé]ric') { $m.Monitor } else { 'Monitor' }
        $nome = "$nome ($($m.Saida -replace '\\\\\.\\', ''))" + $(if ($m.Primario) { ' - principal' } else { '' })
        $abaixo = $m.HzMaximo -gt $m.Hz
        $txt = "$($m.Largura)x$($m.Altura) a $($m.Hz) Hz" + $(if ($abaixo) { "  (aceita até $($m.HzMaximo) Hz!)" } else { " (máximo)" })
        $linhas += Nova-Linha $nome $txt $(if ($abaixo) { 'ruim' } else { 'ok' })
        if ($abaixo) { Add-Achado 'alto' "$nome está em $($m.Hz) Hz, mas aceita $($m.HzMaximo) Hz" 'Configurações > Sistema > Vídeo > Configurações de vídeo avançadas > Taxa de atualização. A Etapa 4 também faz isso. Confira se o cabo é DisplayPort ou HDMI de boa qualidade.' }
    }
    $script:Diag.Monitores = $lista
    Add-Section 'Monitores' $linhas
}

function Diag-SegundoPlano {
    $pesados = [ordered]@{
        'chrome' = 'Google Chrome'; 'msedge' = 'Microsoft Edge'; 'firefox' = 'Firefox'; 'opera' = 'Opera'; 'brave' = 'Brave'
        'Discord' = 'Discord'; 'wallpaper32' = 'Wallpaper Engine'; 'wallpaper64' = 'Wallpaper Engine'; 'iCUE' = 'Corsair iCUE'
        'ArmouryCrate' = 'Armoury Crate'; 'LightingService' = 'Armoury Crate (RGB)'; 'NZXT CAM' = 'NZXT CAM'; 'SignalRgb' = 'SignalRGB'
        'OneDrive' = 'OneDrive'; 'Spotify' = 'Spotify'; 'Teams' = 'Microsoft Teams'; 'ms-teams' = 'Microsoft Teams'
        'EpicGamesLauncher' = 'Epic Games'; 'Battle.net' = 'Battle.net'; 'RiotClientServices' = 'Riot Client'; 'obs64' = 'OBS Studio'
        'Overwolf' = 'Overwolf'; 'XboxPcApp' = 'App Xbox'; 'WhatsApp' = 'WhatsApp'; 'Telegram' = 'Telegram'
    }
    $procs = @(Get-Process)
    $abertos = @()
    foreach ($k in $pesados.Keys) { if ($procs | Where-Object { $_.ProcessName -eq $k }) { $abertos += $pesados[$k] } }
    $abertos = @($abertos | Select-Object -Unique)

    $ignorar = 'System|Idle|Registry|Memory Compression|svchost|dwm|csrss|lsass|smss|wininit|services|MsMpEng|explorer|powershell|SearchHost|StartMenuExperienceHost|ShellExperienceHost|TextInputHost|fontdrvhost|winlogon|sihost|ctfmon|RuntimeBroker|audiodg|spoolsv|WmiPrvSE|conhost|dllhost|taskhostw|SecurityHealthService|NisSrv'
    $top = $procs | Where-Object { $_.ProcessName -notmatch "^($ignorar)$" } |
        Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ Nome = $_.Name; MB = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB) } } |
        Sort-Object MB -Descending | Select-Object -First 8

    $script:Diag.SegundoPlano = [ordered]@{ ProgramasPesadosAbertos = $abertos; MaisMemoria = @($top | ForEach-Object { "$($_.Nome) ($($_.MB) MB)" }) }
    $linhas = @(
        (Nova-Linha 'Programas pesados abertos' $(if ($abertos.Count) { $abertos -join ', ' } else { 'Nenhum' }) $(if ($abertos.Count -ge 3) { 'aviso' } else { 'ok' })),
        (Nova-Linha 'Usando mais memória agora' (($top | ForEach-Object { "$($_.Nome) ($($_.MB) MB)" }) -join ', '))
    )
    Add-Section 'Programas em segundo plano' $linhas
    if ($abertos.Count -ge 3) { Add-Achado 'baixo' "Vários programas pesados abertos ($($abertos.Count))" ("Feche antes de jogar: " + ($abertos -join ', ')) }
}

function Get-Aprovado($hive, $sub, $nome) {
    # StartupApproved: 1o byte impar = desativado (igual ao Gerenciador de Tarefas)
    $v = Get-RegValue "$hive\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$sub" $nome
    if ($v -is [byte[]] -and $v.Length -gt 0) { return (($v[0] -band 1) -eq 0) }
    return $true
}

function Get-StartupItems {
    # Mesma lista do Gerenciador de Tarefas > Inicializar (Run do registro + pastas de Inicializar)
    $itens = @()
    $fontes = @(
        @{ Hive = 'HKCU:'; Chave = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Sub = 'Run' },
        @{ Hive = 'HKLM:'; Chave = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Sub = 'Run' },
        @{ Hive = 'HKLM:'; Chave = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Sub = 'Run32' }
    )
    foreach ($f in $fontes) {
        try {
            $props = Get-ItemProperty -Path $f.Chave -ErrorAction Stop
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -like 'PS*') { continue }
                $itens += [pscustomobject]@{ Nome = $p.Name; ValorNome = $p.Name; Hive = $f.Hive; Sub = $f.Sub; Comando = "$($p.Value)"; Ativo = (Get-Aprovado $f.Hive $f.Sub $p.Name) }
            }
        } catch {}
    }
    foreach ($pasta in @([Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup'))) {
        $hive = if ($pasta -like "$env:APPDATA*") { 'HKCU:' } else { 'HKLM:' }
        Get-ChildItem $pasta -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } | ForEach-Object {
            $itens += [pscustomobject]@{ Nome = $_.BaseName; ValorNome = $_.Name; Hive = $hive; Sub = 'StartupFolder'; Comando = $_.FullName; Ativo = (Get-Aprovado $hive 'StartupFolder' $_.Name) }
        }
    }
    return $itens
}

function Diag-Inicializacao {
    $itens = @(Get-StartupItems)
    $ativos = @($itens | Where-Object Ativo)
    $script:Diag.Inicializacao = [ordered]@{ Ativos = @($ativos | ForEach-Object Nome); Desativados = @($itens | Where-Object { -not $_.Ativo } | ForEach-Object Nome) }
    Add-Section 'Programas que abrem com o Windows' @(
        (Nova-Linha 'Ativos' $(if ($ativos.Count) { "$($ativos.Count): " + (($ativos | ForEach-Object Nome) -join ', ') } else { 'Nenhum' }) $(if ($ativos.Count -gt 10) { 'aviso' } else { 'ok' })),
        (Nova-Linha 'Já desativados' "$(@($itens | Where-Object { -not $_.Ativo }).Count)")
    )
    if ($ativos.Count -gt 10) { Add-Achado 'baixo' "Muitos programas abrindo com o Windows ($($ativos.Count))" 'Na Etapa 4 você escolhe quais desativar (dá para desfazer).' }
}

function Get-AdaptadoresAtivos {
    $lista = @()
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        $wifi = ("$($a.PhysicalMediaType)" -match '802\.11|Wireless') -or ($a.NdisPhysicalMedium -eq 9) -or ("$($a.InterfaceDescription)" -match 'Wi-?Fi|Wireless|WLAN|802\.11')
        $dataDrv = $null; try { if ($a.DriverDate) { $dataDrv = [datetime]::Parse("$($a.DriverDate)", [Globalization.CultureInfo]::InvariantCulture) } } catch {}
        $lista += [pscustomobject]@{ Nome = $a.Name; Descricao = "$($a.InterfaceDescription)"; Guid = "$($a.InterfaceGuid)"; WiFi = $wifi; Velocidade = "$($a.LinkSpeed)"
                                     Provedor = "$($a.DriverProvider)"; VersaoDriver = "$($a.DriverVersionString)"; DataDriver = $dataDrv }
    }
    return $lista
}

function Diag-Rede {
    $ads = @(Get-AdaptadoresAtivos)
    $linhas = @()
    if ($ads.Count -eq 0) { $linhas += Nova-Linha 'Conexão' 'Nenhuma placa de rede conectada' 'ruim' }
    foreach ($a in $ads) {
        $lento = (-not $a.WiFi) -and ($a.Velocidade -match '^(10|100) Mbps')
        $tipo = if ($a.WiFi) { 'Wi-Fi' } else { 'Cabo' }
        $st = if ($a.WiFi -or $lento) { 'aviso' } else { 'ok' }
        $linhas += Nova-Linha "$tipo ($($a.Nome))" "$($a.Descricao) - $($a.Velocidade)" $st
        $drvGen = $a.Provedor -match '^Microsoft'
        $drvVelho = $a.DataDriver -and ((Get-Date) - $a.DataDriver).TotalDays -gt 1095
        $txtDrv = "$($a.Provedor) $($a.VersaoDriver)" + $(if ($a.DataDriver) { " - de $($a.DataDriver.ToString('dd/MM/yyyy'))" } else { '' })
        $linhas += Nova-Linha '   Driver da placa de rede' $txtDrv $(if ($drvGen) { 'ruim' } elseif ($drvVelho) { 'aviso' } else { 'ok' })
        if ($drvGen) { Add-Achado 'medio' "Driver genérico da Microsoft na placa de rede ($($a.Nome))" 'Instale o driver oficial (Realtek, Intel ou do site da placa-mãe). Driver de rede costuma ser esquecido e o oficial libera mais opções, como os buffers.' }
        elseif ($drvVelho) { Add-Achado 'baixo' "Driver da placa de rede antigo (de $($a.DataDriver.Year))" 'Atualize pelo site da Realtek/Intel ou da placa-mãe. Só isso já costuma ajudar, mesmo sem mexer em mais nada.' }
        if ($lento) { Add-Achado 'medio' "Placa de rede a cabo conectada a só $($a.Velocidade)" 'Isso costuma ser cabo velho/danificado ou porta ruim (o normal é 1 Gbps). Cabo ruim também causa perda de pacotes: troque por um Cat5e ou Cat6.' }
    }
    $soWifi = ($ads.Count -gt 0) -and -not ($ads | Where-Object { -not $_.WiFi })
    if ($soWifi) { Add-Achado 'medio' 'Jogando pelo Wi-Fi' 'O cabo de rede é a melhoria de ping, jitter e perda de pacotes mais garantida. Se não der, deixe o PC perto do roteador e use a rede de 5 GHz.' }
    $script:Diag.Rede = @($ads | ForEach-Object { [ordered]@{ Nome = $_.Nome; Placa = $_.Descricao; WiFi = $_.WiFi; Velocidade = $_.Velocidade } })
    Add-Section 'Rede' $linhas
}

# ---------- texto do diagnostico (copiar / Claude / arquivo) ----------
function Get-DiagText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("DIAGNÓSTICO $AppNome $AppVersaoTxt - $((Get-Date).ToString('dd/MM/yyyy HH:mm'))")
    [void]$sb.AppendLine('(Etapa 1: somente leitura, nada foi alterado no PC)')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('== PROVÁVEIS GARGALOS ==')
    if ($script:Achados.Count -eq 0) { [void]$sb.AppendLine('- Nenhum problema grave encontrado.') }
    foreach ($a in ($script:Achados | Sort-Object { @{ alto = 0; medio = 1; baixo = 2 }[$_.N] })) {
        [void]$sb.AppendLine("- [$($a.N.ToUpper())] $($a.T) -> $($a.D)")
    }
    foreach ($s in $script:Sections) {
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine("== $($s.T.ToUpper()) ==")
        foreach ($r in $s.Rows) { [void]$sb.AppendLine("- $($r.L.Trim()): $($r.V)") }
    }
    return $sb.ToString()
}

function Get-ClaudePrompt {
    return @"
Estou usando o Boost Performance CS2, um app que otimiza o PC para o Counter-Strike 2 em etapas.
Abaixo está o DIAGNÓSTICO do meu PC (etapa 1 - nada foi alterado ainda).

Me explique de forma simples:
1. Quais são os prováveis gargalos e o que mais pesa no meu FPS;
2. O que vale priorizar (inclusive ajustes de BIOS, se fizer sentido);
3. Se tem algo estranho ou preocupante no diagnóstico.

Depois vou te mandar o resultado do benchmark "antes" e, mais tarde, o "depois" das melhorias.

$(Get-DiagText)
"@
}

# =====================================================================
#  ESTADO: backup de tudo o que o app altera (botao Desfazer)
# =====================================================================
$EstadoFile = Join-Path $AppDir 'estado.json'
$script:Backups = New-Object System.Collections.ArrayList

function Load-Estado {
    $script:Backups.Clear()
    if (-not (Test-Path $EstadoFile)) { return }
    try {
        $e = Get-Content $EstadoFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($b in @($e.Backups)) { if ($b) { [void]$script:Backups.Add($b) } }
    } catch { Log "estado.json ilegivel: $($_.Exception.Message)" }
}
function Save-Estado {
    [pscustomobject]@{ App = $AppNome; Versao = $AppVersion; Backups = @($script:Backups) } |
        ConvertTo-Json -Depth 6 | Set-Content $EstadoFile -Encoding UTF8
}
function Find-Backup($tipo, $chave) {
    return ($script:Backups | Where-Object { $_.Tipo -eq $tipo -and $_.Chave -eq $chave } | Select-Object -First 1)
}
function Add-Backup($etapa, $item, $tipo, $chave, $dados) {
    # guarda SO o valor ORIGINAL: aplicar de novo nao estraga o backup (bug da v0.1)
    if (Find-Backup $tipo $chave) { return }
    $o = [ordered]@{ Etapa = $etapa; Item = $item; Tipo = $tipo; Chave = $chave; Data = (Get-Date).ToString('s') }
    foreach ($k in $dados.Keys) { $o[$k] = $dados[$k] }
    [void]$script:Backups.Add([pscustomobject]$o)
    Save-Estado
}

# NUNCA usar "New-Item -Force" numa chave que ja existe: isso APAGA todos os valores dela (bug da v0.1).
function Ensure-Key($path) { if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null } }

function Set-RegSafe($etapa, $item, $path, $name, $value, $type) {
    $existia = $false; $antigo = $null; $kind = $null
    if (Test-Path $path) {
        $k = Get-Item -Path $path
        if ($k.GetValueNames() -contains $name) {
            $existia = $true
            $kind = "$($k.GetValueKind($name))"
            $antigo = $k.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            if ($antigo -is [byte[]]) { $antigo = @($antigo | ForEach-Object { [int]$_ }) }
        }
    }
    Add-Backup $etapa $item 'reg' "$path|$name" @{ Caminho = $path; Nome = $name; Existia = $existia; Valor = $antigo; TipoValor = $kind }
    Ensure-Key $path
    Set-ItemProperty -Path $path -Name $name -Value $value -Type $type
}

function Restore-Reg($b) {
    if ($b.Existia) {
        Ensure-Key $b.Caminho
        $v = $b.Valor
        if ($b.TipoValor -eq 'Binary') { $v = [byte[]]@($v) }
        elseif ($b.TipoValor -eq 'MultiString') { $v = [string[]]@($v) }
        Set-ItemProperty -Path $b.Caminho -Name $b.Nome -Value $v -Type $b.TipoValor
    } elseif (Test-Path $b.Caminho) {
        Remove-ItemProperty -Path $b.Caminho -Name $b.Nome -ErrorAction SilentlyContinue
    }
}

# =====================================================================
#  ETAPA 4 - WINDOWS E REDE
# =====================================================================
$HighPerfGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$script:PontoCriado = $false
$script:ReiniciarRede = @{}
$script:Itens4 = @()

function Get-PlanoAtivo {
    $g = (powercfg /getactivescheme) -join ' '
    $m = [regex]::Match($g, '([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})\s*\(([^)]+)\)')
    if ($m.Success) { return @{ Guid = $m.Groups[1].Value.ToLower(); Nome = $m.Groups[2].Value } }
    return $null
}
function Get-Planos {
    $lista = @()
    foreach ($l in (powercfg /list)) {
        $m = [regex]::Match($l, '([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})\s*\(([^)]+)\)')
        if ($m.Success) { $lista += @{ Guid = $m.Groups[1].Value.ToLower(); Nome = $m.Groups[2].Value } }
    }
    return $lista
}
$RegexPlanoForte = 'Alto desempenho|High performance|Desempenho M[aá]ximo|Ultimate Performance|AMD Ryzen High|Bitsum'

function New-PontoRestauracao {
    # O Windows so deixa criar 1 ponto a cada 24h; liberamos so durante a criacao e voltamos como estava.
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $old = Get-RegValue $k 'SystemRestorePointCreationFrequency'
    try {
        Ensure-Key $k
        Set-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord
        Checkpoint-Computer -Description "Antes do $AppNome (etapa 4)" -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue
    } finally {
        if ($null -eq $old) { Remove-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue }
        else { Set-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -Value $old -Type DWord }
    }
}

function Set-DxGlobal($chave, $valor) {
    # DirectXUserGlobalSettings guarda varias opcoes "a=1;b=0;": mexe so na nossa e preserva as outras
    $p = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
    $atual = "$(Get-RegValue $p 'DirectXUserGlobalSettings')"
    $pares = [ordered]@{}
    foreach ($s in ($atual -split ';')) { if ($s -match '^\s*([^=]+)=(.*)$') { $pares[$Matches[1].Trim()] = $Matches[2].Trim() } }
    $pares[$chave] = $valor
    $novo = (($pares.Keys | ForEach-Object { "$_=$($pares[$_])" }) -join ';') + ';'
    Set-RegSafe 4 'janela' $p 'DirectXUserGlobalSettings' $novo 'String'
}

function Test-OutroUsuario {
    # Se o admin for OUTRA conta, o HKCU seria o dele e nao o do jogador
    try {
        $exp = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Select-Object -First 1
        if (-not $exp) { return $false }
        $own = Invoke-CimMethod -InputObject $exp -MethodName GetOwner
        return ([bool]$own.User -and $own.User -ne $env:USERNAME)
    } catch { return $false }
}

# Propriedades avancadas da placa de rede que so economizam energia (desligar = 0)
$KwEnergiaRede = [ordered]@{
    '*EEE'                   = 'Energy Efficient Ethernet'
    'AdvancedEEE'            = 'Advanced EEE'
    'EnableGreenEthernet'    = 'Green Ethernet'
    'GigaLite'               = 'Gigabit Lite'
    'EnableGigaLite'         = 'Gigabit Lite'
    'PowerSavingMode'        = 'Modo de economia de energia'
    'ReduceSpeedOnPowerDown' = 'Reduzir velocidade ao economizar'
    'ULPMode'                = 'Ultra Low Power Mode'
}

function Get-PropRede($nome, $kw) {
    # filtro com -eq: no parametro -RegistryKeyword o "*" de "*EEE" vira curinga e pegaria outras propriedades
    return (Get-NetAdapterAdvancedProperty -Name $nome -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq $kw } | Select-Object -First 1)
}
function Test-ValorAceito($prop, $valor) {
    $validos = @($prop.ValidRegistryValues)
    return ($validos.Count -eq 0 -or $validos -contains $valor)
}
function Set-PropRede($a, $kw, $valor, $itemId) {
    $p = Get-PropRede $a.Nome $kw
    if (-not $p) { return }
    if (-not (Test-ValorAceito $p $valor)) { return }
    Add-Backup 4 $itemId 'net' "$($a.Guid)|$kw" @{ Adaptador = $a.Nome; Guid = $a.Guid; Keyword = $kw; Valor = (@($p.RegistryValue) -join ',') }
    $p | Set-NetAdapterAdvancedProperty -RegistryValue $valor -NoRestart
    $script:ReiniciarRede[$a.Nome] = $true
}

function Get-ChaveClasseRede($guid) {
    # chave do driver da placa (onde fica o PnPCapabilities)
    $classe = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    foreach ($k in @(Get-ChildItem $classe -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
        if ("$(Get-RegValue $k.PSPath 'NetCfgInstanceId')" -eq $guid) { return "$classe\$($k.PSChildName)" }
    }
    return $null
}

function Get-AlvoBuffer($prop, $alvo) {
    # maior valor aceito pela placa que nao passe do alvo
    $validos = @($prop.ValidRegistryValues | Where-Object { "$_" -match '^\d+$' } | ForEach-Object { [int]"$_" })
    if ($validos.Count) {
        $cabem = @($validos | Where-Object { $_ -le $alvo } | Sort-Object)
        if ($cabem.Count) { return $cabem[-1] } else { return $null }
    }
    $max = $prop.NumericParameterMaxValue
    if ($max) { return [math]::Min([int]$max, $alvo) }
    return $alvo
}

function New-Item4($id, $grupo, $titulo, $motivo, $ler, $aplicar, $padrao = $true, $tags = '', $hkcu = $false, $dados = $null) {
    return @{ Id = $id; Grupo = $grupo; Titulo = $titulo; Motivo = $motivo; Ler = $ler; Aplicar = $aplicar; Padrao = $padrao
              Tags = $tags; Hkcu = $hkcu; Dados = $dados; Info = $false; Antes = ''; Depois = ''; Ok = $false; Aplicado = $false }
}
function New-Info4($grupo, $titulo, $texto, $cor = 'aviso') {
    return @{ Id = "info-$titulo"; Grupo = $grupo; Titulo = $titulo; Motivo = $texto; Info = $true; Cor = $cor }
}

function Build-Itens4 {
    $itens = @()
    $build = [int](Get-CimInstance Win32_OperatingSystem).BuildNumber
    $gpus = @(Get-CimInstance Win32_VideoController | Where-Object { "$($_.Name)" -notmatch 'Basic|Remote|Virtual|Parsec|Meta|Mirage|Indirect' })
    $nomesGpu = ($gpus | ForEach-Object { "$($_.Name)" }) -join ' / '

    # ---------- SISTEMA ----------
    $itens += New-Item4 'energia' 'Sistema' 'Plano de energia: Alto desempenho' `
        'Evita que o processador reduza a velocidade no meio da partida (causa quedas de FPS mínimo). Em notebook esquenta um pouco mais: jogue na tomada.' `
        { param($it) $p = Get-PlanoAtivo; $ok = ($p -and ($p.Guid -eq $HighPerfGuid -or $p.Nome -match $RegexPlanoForte)); @{ Atual = $(if ($p) { $p.Nome } else { '?' }); Ok = $ok; Novo = 'Alto desempenho' } } `
        { param($it)
            $ativo = Get-PlanoAtivo
            $alvo = Get-Planos | Where-Object { $_.Guid -eq $HighPerfGuid -or $_.Nome -match 'Alto desempenho|High performance' } | Select-Object -First 1
            $criado = $null
            if (-not $alvo) {
                $out = (powercfg -duplicatescheme $HighPerfGuid) -join ' '
                $m = [regex]::Match($out, '([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})')
                if (-not $m.Success) { throw 'O Windows não deixou criar o plano Alto desempenho.' }
                $criado = $m.Groups[1].Value.ToLower(); $alvo = @{ Guid = $criado }
            }
            Add-Backup 4 'energia' 'power' 'plano' @{ Antigo = $ativo.Guid; Criado = $criado }
            powercfg /setactive $alvo.Guid | Out-Null
        }

    $itens += New-Item4 'gamemode' 'Sistema' 'Modo de Jogo ligado' `
        'Faz o Windows dar prioridade ao jogo e segurar atualizações e notificações enquanto você joga. Já vem ligado, só confiro.' `
        { param($it) $v = Get-RegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'; $ok = ($null -eq $v -or $v -eq 1); @{ Atual = $(if ($ok) { 'Ligado' } else { 'Desligado' }); Ok = $ok; Novo = 'Ligado' } } `
        { param($it) Set-RegSafe 4 'gamemode' 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1 'DWord'; Set-RegSafe 4 'gamemode' 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1 'DWord' } `
        $true '' $true

    $itens += New-Item4 'gamedvr' 'Sistema' 'Gravação em segundo plano do Xbox Game Bar desligada' `
        'A gravação "em segundo plano" fica gravando os últimos minutos o tempo todo e gasta processador e vídeo. A Game Bar continua funcionando.' `
        { param($it) $v = Get-RegValue 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled'; $c = Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled'
          $ok = ($v -eq 0 -and $c -ne 1); @{ Atual = $(if ($ok) { 'Desligada' } else { 'Ligada' }); Ok = $ok; Novo = 'Desligada' } } `
        { param($it) Set-RegSafe 4 'gamedvr' 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0 'DWord'; Set-RegSafe 4 'gamedvr' 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0 'DWord' } `
        $true '' $true

    if ($build -ge 19041) {
        $hagsPadrao = $nomesGpu -match 'RTX|RX [6-9]\d{3}|Arc'
        $itens += New-Item4 'hags' 'Sistema' 'Agendamento de GPU acelerado por hardware' `
            'A placa de vídeo organiza a própria fila de quadros, o que pode reduzir um pouco a latência. Em placas mais antigas o efeito varia: confira no benchmark.' `
            { param($it) $v = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'; @{ Atual = $(switch ($v) { 2 { 'Ligado' } 1 { 'Desligado' } default { 'Padrão do Windows' } }); Ok = ($v -eq 2); Novo = 'Ligado' } } `
            { param($it) Set-RegSafe 4 'hags' 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2 'DWord' } `
            $hagsPadrao 'Reiniciar'
    }

    if ($build -ge 22000) {
        $itens += New-Item4 'janela' 'Sistema' 'Otimizações para jogos em janela' `
            'Faz o modo "Tela cheia em janela" (o que recomendamos no CS2) ter a mesma latência da tela cheia exclusiva.' `
            { param($it) $v = "$(Get-RegValue 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings')"; $ok = $v -match 'SwapEffectUpgradeEnable=1'; @{ Atual = $(if ($ok) { 'Ligado' } else { 'Desligado' }); Ok = $ok; Novo = 'Ligado' } } `
            { param($it) Set-DxGlobal 'SwapEffectUpgradeEnable' '1' } `
            $true '' $true
    }

    if ($script:Info.Cs2Root -or (Find-Steam)) {
        if (-not $script:Info.Cs2Root) { foreach ($lib in (Get-SteamLibraries (Find-Steam))) { $r = Join-Path $lib 'steamapps\common\Counter-Strike Global Offensive'; if (Test-Path (Join-Path $r 'game\bin\win64\cs2.exe')) { $script:Info.Cs2Root = $r; break } } }
    }
    if ($script:Info.Cs2Root) {
        $exe = Join-Path $script:Info.Cs2Root 'game\bin\win64\cs2.exe'
        $duas = $gpus.Count -ge 2
        $itens += New-Item4 'gpu' 'Sistema' 'CS2 usando a placa de vídeo dedicada' `
            $(if ($duas) { "Este PC tem mais de uma placa de vídeo ($nomesGpu). Garante que o CS2 use a mais forte (muito comum errar em notebook)." } else { 'Só faz diferença em PC com duas placas de vídeo (comum em notebook). Aqui há só uma, então não precisa.' }) `
            { param($it) $v = "$(Get-RegValue 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $it.Dados.Exe)"; $ok = ($v -match 'GpuPreference=2') -or (-not $it.Dados.Duas)
              @{ Atual = $(if ($v -match 'GpuPreference=2') { 'Alto desempenho' } elseif (-not $it.Dados.Duas) { 'Só uma placa de vídeo' } else { 'Windows decide' }); Ok = $ok; Novo = 'Alto desempenho' } } `
            { param($it) Set-RegSafe 4 'gpu' 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $it.Dados.Exe 'GpuPreference=2;' 'String' } `
            $duas '' $true @{ Exe = $exe; Duas = $duas }
    }

    $itens += New-Item4 'efeitos' 'Sistema' 'Efeitos visuais leves (sem transparência e animações)' `
        'Desliga transparência e animações de janelas e da barra de tarefas. Mantém as fontes suaves. Ganho pequeno, mais perceptível em PC fraco.' `
        { param($it) $t = Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency'
          $a = Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations'
          $m = Get-RegValue 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate'
          $ok = ($t -eq 0 -and $a -eq 0 -and "$m" -eq '0'); @{ Atual = $(if ($ok) { 'Leves' } else { 'Completos' }); Ok = $ok; Novo = 'Leves' } } `
        { param($it) Set-RegSafe 4 'efeitos' 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0 'DWord'
          Set-RegSafe 4 'efeitos' 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0 'DWord'
          Set-RegSafe 4 'efeitos' 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String' } `
        $false 'Reiniciar' $true

    $itens += New-Item4 'segundoplano' 'Sistema' 'Apps da Microsoft Store sem rodar em segundo plano' `
        'Impede apps da loja (Clima, Notícias, Xbox etc.) de ficarem rodando escondidos. Atenção: apps da loja, como o WhatsApp da Microsoft Store, podem parar de notificar com o app fechado.' `
        { param($it) $v = Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled'; @{ Atual = $(if ($v -eq 1) { 'Bloqueados' } else { 'Permitidos' }); Ok = ($v -eq 1); Novo = 'Bloqueados' } } `
        { param($it) Set-RegSafe 4 'segundoplano' 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1 'DWord'
          Set-RegSafe 4 'segundoplano' 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BackgroundAppGlobalToggle' 0 'DWord' } `
        $false 'Reiniciar' $true

    $itens += New-Item4 'update' 'Sistema' 'Pausar o Windows Update por 7 dias' `
        'Evita que o Windows baixe e instale atualizações no meio da partida ou do benchmark. Volta sozinho em 7 dias (ou antes, pelo Desfazer). Atualizações de segurança também ficam para depois.' `
        { param($it) $v = Get-RegValue 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'PauseUpdatesExpiryTime'; $ate = $null
          if ($v) { try { $ate = [datetime]::Parse($v, [Globalization.CultureInfo]::InvariantCulture).ToLocalTime() } catch {} }
          $ok = ($ate -and $ate -gt (Get-Date)); @{ Atual = $(if ($ok) { "Pausado até $($ate.ToString('dd/MM'))" } else { 'Ativo' }); Ok = $ok; Novo = "Pausado até $((Get-Date).AddDays(7).ToString('dd/MM'))" } } `
        { param($it) $k = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
          $ini = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'); $fim = (Get-Date).AddDays(7).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
          foreach ($par in @(@('PauseUpdatesStartTime', $ini), @('PauseUpdatesExpiryTime', $fim), @('PauseFeatureUpdatesStartTime', $ini), @('PauseFeatureUpdatesEndTime', $fim), @('PauseQualityUpdatesStartTime', $ini), @('PauseQualityUpdatesEndTime', $fim))) {
              Set-RegSafe 4 'update' $k $par[0] $par[1] 'String'
          } } `
        $true

    $hvci = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled'
    $itens += New-Info4 'Sistema' "Integridade de memória: $(if ($hvci -eq 1) { 'ligada' } else { 'desligada' }) (não mexo)" `
        'Desligar dá um pouco de FPS, mas a FACEIT (e o Vanguard do Valorant) podem exigir que ela esteja ligada. Por isso o app não mexe aqui: se você só joga na Valve, dá para desligar em Segurança do Windows > Segurança do dispositivo > Isolamento de núcleo.' 'info'

    # ---------- MONITORES ----------
    foreach ($l in [Cs2BoostTela]::Monitores()) {
        $p = $l -split '\|'
        $saida = $p[0]; $hz = [int]$p[6]; $max = [int]$p[7]
        $nome = $saida -replace '\\\\\.\\', ''
        $itens += New-Item4 "monitor-$nome" 'Monitor' "Taxa de atualização máxima ($nome, $($p[4])x$($p[5]))" `
            'Monitor abaixo do Hz máximo é um dos erros mais comuns: o jogo pode até rodar a 300 FPS, mas a tela só mostra o que o Hz deixa.' `
            { param($it) $m = [Cs2BoostTela]::Monitores() | Where-Object { $_ -like "$($it.Dados.Saida)|*" } | Select-Object -First 1
              $q = $m -split '\|'; @{ Atual = "$($q[6]) Hz"; Ok = ([int]$q[6] -ge [int]$q[7]); Novo = "$($q[7]) Hz" } } `
            { param($it) $m = [Cs2BoostTela]::Monitores() | Where-Object { $_ -like "$($it.Dados.Saida)|*" } | Select-Object -First 1
              $q = $m -split '\|'
              Add-Backup 4 $it.Id 'display' $it.Dados.Saida @{ Saida = $it.Dados.Saida; HzAntigo = [int]$q[6] }
              $r = [Cs2BoostTela]::MudarHz($it.Dados.Saida, [int]$q[7])
              if ($r -lt 0) { throw "O Windows recusou a troca (código $r)." } } `
            $true 'Tela pisca' $false @{ Saida = $saida }
    }

    # ---------- REDE (do video: configuracao da placa de rede) ----------
    foreach ($a in @(Get-AdaptadoresAtivos)) {
        if ($a.WiFi) {
            $itens += New-Info4 'Rede' "Você está no Wi-Fi ($($a.Nome))" 'Nenhum ajuste de Windows compensa o Wi-Fi: o cabo é a melhoria de ping, jitter e perda de pacotes mais garantida. Se não der, use a rede de 5 GHz e fique perto do roteador.'
            continue
        }
        if ($a.Velocidade -match '^(10|100) Mbps') {
            $itens += New-Info4 'Rede' "Cabo conectado a só $($a.Velocidade) ($($a.Nome))" 'O normal é 1 Gbps. Costuma ser cabo velho/danificado ou porta ruim, o que também causa perda de pacotes. Troque por um cabo Cat5e ou Cat6.'
        }

        $presentes = @($KwEnergiaRede.Keys | Where-Object { Get-PropRede $a.Nome $_ })
        if ($presentes.Count) {
            $itens += New-Item4 "rede-energia-$($a.Guid)" 'Rede' "Economia de energia da placa de rede desligada ($($a.Nome))" `
                'Recursos de economia (EEE, Green Ethernet e parecidos) desligam partes da placa nos intervalos entre pacotes. No jogo isso pode virar picos de ping e perda de pacotes. Desligar não tem efeito colateral no PC de mesa.' `
                { param($it) $ligados = @(); foreach ($kw in $it.Dados.Kw) { $pp = Get-PropRede $it.Dados.A.Nome $kw; if ($pp -and "$(@($pp.RegistryValue)[0])" -ne '0') { $ligados += $KwEnergiaRede[$kw] } }
                  @{ Atual = $(if ($ligados.Count) { 'Ligado: ' + (($ligados | Select-Object -Unique) -join ', ') } else { 'Tudo desligado' }); Ok = ($ligados.Count -eq 0); Novo = 'Tudo desligado' } } `
                { param($it) foreach ($kw in $it.Dados.Kw) { Set-PropRede $it.Dados.A $kw '0' $it.Id } } `
                $true 'Internet cai uns segundos' $false @{ A = $a; Kw = $presentes }
        }

        if (Get-PropRede $a.Nome '*InterruptModeration') {
            $itens += New-Item4 "rede-irq-$($a.Guid)" 'Rede' "Moderação de interrupção desligada ($($a.Nome))" `
                'Com ela ligada, a placa junta vários pacotes antes de avisar o processador, o que acrescenta um pequeno atraso. Desligada, cada pacote é entregue na hora, com um pouco mais de uso de CPU.' `
                { param($it) $pp = Get-PropRede $it.Dados.A.Nome '*InterruptModeration'; $v = "$(@($pp.RegistryValue)[0])"; @{ Atual = $(if ($v -eq '0') { 'Desligada' } else { 'Ligada' }); Ok = ($v -eq '0'); Novo = 'Desligada' } } `
                { param($it) Set-PropRede $it.Dados.A '*InterruptModeration' '0' $it.Id } `
                $true 'Internet cai uns segundos' $false @{ A = $a }
        }

        if (Get-PropRede $a.Nome '*FlowControl') {
            $itens += New-Item4 "rede-fluxo-$($a.Guid)" 'Rede' "Controle de fluxo desligado ($($a.Nome))" `
                'O controle de fluxo deixa a placa pedir "pausa" no envio quando enche. Numa rede de casa ele quase nunca é útil e pode segurar pacotes do jogo.' `
                { param($it) $pp = Get-PropRede $it.Dados.A.Nome '*FlowControl'; $v = "$(@($pp.RegistryValue)[0])"; @{ Atual = $(if ($v -eq '0') { 'Desligado' } else { "$($pp.DisplayValue)" }); Ok = ($v -eq '0'); Novo = 'Desligado' } } `
                { param($it) Set-PropRede $it.Dados.A '*FlowControl' '0' $it.Id } `
                $true 'Internet cai uns segundos' $false @{ A = $a }
        }

        $pRx = Get-PropRede $a.Nome '*ReceiveBuffers'; $pTx = Get-PropRede $a.Nome '*TransmitBuffers'
        if ($pRx -or $pTx) {
            $itens += New-Item4 "rede-buffers-$($a.Guid)" 'Rede' "Buffers de recepção e transmissão maiores ($($a.Nome))" `
                'Buffer é a "fila" da placa. Placas simples vêm com fila pequena: com rede longe do servidor, picos ou pacotes fora de ordem, uma fila maior evita descartes. Alvo: recepção até 2048 e transmissão até 512 (gasta só alguns KB de memória). Nunca diminuo o que já está maior.' `
                { param($it) $r = Get-PropRede $it.Dados.A.Nome '*ReceiveBuffers'; $t = Get-PropRede $it.Dados.A.Nome '*TransmitBuffers'
                  $rv = if ($r) { [int]"$(@($r.RegistryValue)[0])" } else { $null }; $tv = if ($t) { [int]"$(@($t.RegistryValue)[0])" } else { $null }
                  $ra = if ($r) { Get-AlvoBuffer $r 2048 } else { $null }; $ta = if ($t) { Get-AlvoBuffer $t 512 } else { $null }
                  $okR = (-not $r) -or (-not $ra) -or ($rv -ge $ra); $okT = (-not $t) -or (-not $ta) -or ($tv -ge $ta)
                  $atual = @(); $novo = @()
                  if ($r) { $atual += "Recepção $rv"; $novo += "Recepção $([math]::Max($rv, [int]$ra))" }
                  if ($t) { $atual += "Transmissão $tv"; $novo += "Transmissão $([math]::Max($tv, [int]$ta))" }
                  @{ Atual = ($atual -join ' / '); Ok = ($okR -and $okT); Novo = ($novo -join ' / ') } } `
                { param($it) foreach ($par in @(@('*ReceiveBuffers', 2048), @('*TransmitBuffers', 512))) {
                      $pp = Get-PropRede $it.Dados.A.Nome $par[0]; if (-not $pp) { continue }
                      $alvo = Get-AlvoBuffer $pp $par[1]; $cur = [int]"$(@($pp.RegistryValue)[0])"
                      if ($alvo -and $cur -lt $alvo) { Set-PropRede $it.Dados.A $par[0] "$alvo" $it.Id }
                  } } `
                $true 'Internet cai uns segundos' $false @{ A = $a }
        }

        $pRss = Get-PropRede $a.Nome '*RSS'
        if ($pRss -and (Test-ValorAceito $pRss '1')) {
            $itens += New-Item4 "rede-rss-$($a.Guid)" 'Rede' "Receive Side Scaling (RSS) ligado ($($a.Nome))" `
                'Divide o processamento dos pacotes recebidos entre vários núcleos do processador em vez de um só. Ajuda mais em download pesado, mas é bom deixar ligado.' `
                { param($it) $pp = Get-PropRede $it.Dados.A.Nome '*RSS'; $v = "$(@($pp.RegistryValue)[0])"; @{ Atual = $(if ($v -eq '1') { 'Ligado' } else { 'Desligado' }); Ok = ($v -eq '1'); Novo = 'Ligado' } } `
                { param($it) Set-PropRede $it.Dados.A '*RSS' '1' $it.Id } `
                $true 'Internet cai uns segundos' $false @{ A = $a }
        }

        if ($a.Provedor -match '^Microsoft') {
            $itens += New-Info4 'Rede' "Driver genérico na placa de rede ($($a.Nome))" 'Instale o driver oficial (Realtek, Intel ou do site da placa-mãe). Além de mais estável, ele costuma liberar as opções de buffer.'
        } elseif ($a.DataDriver -and ((Get-Date) - $a.DataDriver).TotalDays -gt 1095) {
            $itens += New-Info4 'Rede' "Driver da placa de rede de $($a.DataDriver.Year) ($($a.Nome))" 'Vale atualizar pelo site da Realtek/Intel ou da placa-mãe: só isso já costuma ajudar.'
        }

        $chaveClasse = Get-ChaveClasseRede $a.Guid
        if ($chaveClasse) {
            $itens += New-Item4 "rede-desligar-$($a.Guid)" 'Rede' "Windows não desliga a placa de rede para economizar ($($a.Nome))" `
                'Evita que o Windows desligue a placa para poupar energia, o que pode causar quedas de conexão depois de algum tempo parado. É a caixa "Permitir que o computador desligue este dispositivo" do Gerenciador de Dispositivos.' `
                { param($it) $v = Get-RegValue $it.Dados.Chave 'PnPCapabilities'; $ok = ($null -ne $v -and ([int]$v -band 0x10))
                  @{ Atual = $(if ($ok) { 'Não desliga' } else { 'Pode desligar' }); Ok = $ok; Novo = 'Não desliga' } } `
                { param($it) Set-RegSafe 4 $it.Id $it.Dados.Chave 'PnPCapabilities' 24 'DWord'; $script:ReiniciarRede[$it.Dados.A.Nome] = $true } `
                $true 'Internet cai uns segundos' $false @{ A = $a; Chave = $chaveClasse }
        }
    }

    # ---------- INICIALIZACAO (voce escolhe) ----------
    foreach ($e in @(Get-StartupItems | Where-Object Ativo | Sort-Object Nome)) {
        $txt = "$($e.Nome) $($e.Comando)"
        if ($txt -match 'Vanguard|vgtray|FACEIT|EasyAntiCheat|BattlEye|ESEA') {
            $itens += New-Info4 'Programas que abrem com o Windows' "$($e.Nome) (não mexo)" 'É anti-cheat: se parar de abrir com o Windows, o jogo dele (Valorant, FACEIT etc.) não abre até você reativar e reiniciar.' 'info'
            continue
        }
        if ($txt -match 'SecurityHealth') {
            $itens += New-Info4 'Programas que abrem com o Windows' "$($e.Nome) (não mexo)" 'É a Segurança do Windows (antivírus). Não pesa no jogo e não deve ser desativada.' 'info'
            continue
        }
        $extra = if ($txt -match 'RtkAud|Realtek|Waves|MaxxAudio|Nahimic|SonicStudio|Dolby') { ' Atenção: parece ser do áudio; desativar pode tirar efeitos ou o painel de som.' } else { '' }
        $itens += New-Item4 "inicio-$($e.Hive)-$($e.Sub)-$($e.ValorNome)" 'Programas que abrem com o Windows' "$($e.Nome)" `
            "Desativa só a abertura automática (igual ao Gerenciador de Tarefas). O programa continua instalado e abre normalmente quando você quiser.$extra Comando: $($e.Comando)" `
            { param($it) $at = Get-Aprovado $it.Dados.Hive $it.Dados.Sub $it.Dados.ValorNome; @{ Atual = $(if ($at) { 'Abre com o Windows' } else { 'Não abre' }); Ok = (-not $at); Novo = 'Não abre' } } `
            { param($it) $k = "$($it.Dados.Hive)\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$($it.Dados.Sub)"
              Set-RegSafe 4 $it.Id $k $it.Dados.ValorNome ([byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) 'Binary' } `
            $false '' ($e.Hive -eq 'HKCU:') $e
    }
    return $itens
}

function ToInt($s) { $n = 0; [void][int]::TryParse("$s", [ref]$n); return $n }

# =====================================================================
#  REGISTRO DAS ALTERACOES (para o relatorio da Etapa 9)
# =====================================================================
$AlteracoesFile = Join-Path $ResultDir 'alteracoes.json'
function Expand-Lista($x) {
    # PowerShell 5.1 devolve uma lista JSON como UM objeto: isso aninhava listas a cada gravacao (bug da v.04).
    # Aqui "achata" tudo e descarta itens vazios (tambem conserta arquivos ja gravados aninhados).
    foreach ($e in @($x)) {
        if ($null -eq $e) { continue }
        if ($e -is [array]) { Expand-Lista $e } else { $e }
    }
}
function Get-Alteracoes {
    if (-not (Test-Path $AlteracoesFile)) { return @() }
    try { return @(Expand-Lista (Get-Content $AlteracoesFile -Raw -Encoding UTF8 | ConvertFrom-Json) | Where-Object { $_.Titulo }) } catch { return @() }
}
function Add-Alteracao($etapa, $titulo, $antes, $depois) {
    $lista = @(Get-Alteracoes)
    $lista += [pscustomobject]@{ Data = (Get-Date).ToString('s'); Etapa = $etapa; Titulo = "$titulo"; Antes = "$antes"; Depois = "$depois" }
    try { ConvertTo-Json -InputObject @($lista) -Depth 4 | Set-Content $AlteracoesFile -Encoding UTF8 } catch { Log "alteracoes.json: $($_.Exception.Message)" }
}
function Format-Data($s, $formato = 'dd/MM HH:mm') {
    try { if ($s) { return ([datetime]$s).ToString($formato) } } catch {}
    return '—'
}

# Backup de ARQUIVO inteiro (cs2_video.txt, autoexec.cfg) para o Desfazer
$BackupDir = Join-Path $AppDir 'backups'
function Backup-Arquivo($etapa, $item, $arquivo) {
    if (Find-Backup 'file' $arquivo) { return }   # so o original
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $existia = Test-Path $arquivo
    $copia = $null
    if ($existia) {
        $copia = Join-Path $BackupDir ("{0:yyyyMMdd-HHmmss}-{1}" -f (Get-Date), (Split-Path $arquivo -Leaf))
        Copy-Item -LiteralPath $arquivo -Destination $copia -Force
    }
    Add-Backup $etapa $item 'file' $arquivo @{ Arquivo = $arquivo; Existia = $existia; Copia = $copia }
}
function Restore-Arquivo($b) {
    if ($b.Existia -and $b.Copia -and (Test-Path $b.Copia)) { Copy-Item -LiteralPath $b.Copia -Destination $b.Arquivo -Force }
    elseif (-not $b.Existia -and (Test-Path $b.Arquivo)) { Remove-Item -LiteralPath $b.Arquivo -Force }
}

$Utf8SemBom = New-Object System.Text.UTF8Encoding($false)

# =====================================================================
#  ETAPA 7 - GRAFICOS DO CS2
#  So altera opcoes que JA EXISTEM no cs2_video.txt do jogador, e so
#  as que tem significado confirmado. O resto vira checklist no jogo.
# =====================================================================
$script:Itens7 = @()
$script:Texto7 = $null
$script:Escolha43 = $false

function Find-Cs2Video {
    $steam = Find-Steam
    if (-not $steam) { return $null }
    $ud = Join-Path $steam 'userdata'
    $arq = Get-ChildItem $ud -Directory -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName '730\local\cfg\cs2_video.txt' } |
        Where-Object { Test-Path $_ } | ForEach-Object { Get-Item $_ } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1   # a conta que jogou por ultimo
    if ($arq) { return $arq.FullName } else { return $null }
}

function Read-VideoCfg($arq) {
    $vals = @{}
    $txt = [IO.File]::ReadAllText($arq)
    foreach ($m in [regex]::Matches($txt, '"(setting\.[^"]+)"\s+"([^"]*)"')) { $vals[$m.Groups[1].Value] = $m.Groups[2].Value }
    return $vals
}

function Set-VideoValor($chave, $valor) {
    # troca so o valor da chave, mantendo o resto do arquivo igual
    $pad = '("' + [regex]::Escape($chave) + '"\s+")[^"]*(")'
    $script:Texto7 = [regex]::Replace($script:Texto7, $pad, ('${1}' + $valor + '${2}'))
}

function Get-HzPrincipal {
    $hz = 60
    foreach ($l in [Cs2BoostTela]::Monitores()) { $p = $l -split '\|'; if ($p[3] -eq '1') { $hz = [int]$p[7] } }
    if ($hz -lt 60) { $hz = 60 }
    return $hz
}
function Get-FpsMaxAlvo($hz) {
    $v = $hz + [math]::Max(20, [math]::Round($hz * 0.12))
    return [int]([math]::Ceiling($v / 5) * 5)
}

function Get-AutoexecPath { if ($script:Info.Cs2Root) { return (Join-Path $script:Info.Cs2Root 'game\csgo\cfg\autoexec.cfg') } ; return $null }
$MarcaIni = '// >>> Boost Performance CS2'
$MarcaFim = '// <<< Boost Performance CS2'

function Get-BlocoAutoexec($fps, $hz) {
    return @"
$MarcaIni (nao edite entre estas linhas: o app atualiza sozinho)
fps_max $fps                         // um pouco acima do Hz do monitor ($hz Hz)
fps_max_ui 120                       // menu mais leve (a placa esfria entre partidas)
rate 786432                          // banda maxima (= "Sem restricao" no menu)
cl_hud_telemetry_frametime_show 1    // avisa na tela quando o FPS estiver ruim
cl_hud_telemetry_ping_show 1         // avisa quando o ping estiver ruim
cl_hud_telemetry_net_misdelivery_show 1  // avisa quando houver perda de pacotes
$MarcaFim
"@
}

function New-ItemVideo($id, $titulo, $motivo, $chaves, $nomes, $alvoFn, $padrao = $true) {
    # $chaves: chaves do cs2_video.txt usadas; $nomes: hashtable valor->nome; $alvoFn: { param($v) retorna @{ Ok; Novo; Set = @{chave=valor} } }
    return New-Item4 $id 'Gráficos' $titulo $motivo `
        { param($it) $v = Read-VideoCfg $script:VideoArq; $r = & $it.Dados.Alvo $v
          @{ Atual = (& $it.Dados.Nome $v); Ok = $r.Ok; Novo = $r.Novo } } `
        { param($it) $v = Read-VideoCfg $script:VideoArq; $r = & $it.Dados.Alvo $v
          foreach ($k in $r.Set.Keys) { Set-VideoValor $k $r.Set[$k] } } `
        $padrao '' $false @{ Chaves = $chaves; Alvo = $alvoFn; Nome = $nomes }
}

function Build-Itens7 {
    $itens = @()
    $script:VideoArq = Find-Cs2Video
    if (-not $script:Info.Cs2Root) {
        $steam = Find-Steam
        if ($steam) { foreach ($lib in (Get-SteamLibraries $steam)) { $r = Join-Path $lib 'steamapps\common\Counter-Strike Global Offensive'; if (Test-Path (Join-Path $r 'game\bin\win64\cs2.exe')) { $script:Info.Cs2Root = $r; break } } }
    }
    $notebook = Test-Notebook

    if (-not $script:VideoArq) {
        $itens += New-Info4 'Gráficos' 'Arquivo de vídeo do CS2 não encontrado' 'Abra o CS2 uma vez, entre em Configurações > Vídeo, feche o jogo e clique em "Verificar de novo".'
    } else {
        $v = Read-VideoCfg $script:VideoArq
        $def = @(
            @{ Id = 'vsync'; K = @('setting.mat_vsync'); T = 'V-Sync desligado'
               M = 'O V-Sync trava o FPS no Hz do monitor e acrescenta atraso entre o mouse e a tela. Com o NVIDIA Reflex ligado ele não é necessário.'
               N = { param($v) if ($v['setting.mat_vsync'] -eq '0') { 'Desligado' } else { 'Ligado' } }
               A = { param($v) @{ Ok = ($v['setting.mat_vsync'] -eq '0'); Novo = 'Desligado'; Set = @{ 'setting.mat_vsync' = '0' } } } },
            @{ Id = 'reflex'; K = @('setting.r_low_latency'); T = $(if ($notebook) { 'NVIDIA Reflex: Ativado' } else { 'NVIDIA Reflex: Ativado + Boost' })
               M = $(if ($notebook) { 'Reduz o atraso entre o clique e a tela. Em notebook fica sem o "Boost", que deixa a placa no máximo o tempo todo e esquenta mais.' } else { 'Reduz o atraso entre o clique e a tela. O "Boost" mantém a placa de vídeo no clock máximo. Se aparecer queda de FPS, teste sem o Boost.' })
               N = { param($v) switch ($v['setting.r_low_latency']) { '0' { 'Desativado' } '1' { 'Ativado' } '2' { 'Ativado + Boost' } default { "?" } } }
               A = $(if ($notebook) { { param($v) @{ Ok = ($v['setting.r_low_latency'] -in '1', '2'); Novo = 'Ativado'; Set = @{ 'setting.r_low_latency' = '1' } } } }
                     else { { param($v) @{ Ok = ($v['setting.r_low_latency'] -eq '2'); Novo = 'Ativado + Boost'; Set = @{ 'setting.r_low_latency' = '2' } } } }) },
            @{ Id = 'aa'; K = @('setting.msaa_samples', 'setting.r_csgo_cmaa_enable'); T = 'Anti-aliasing: CMAA2'
               M = 'O CMAA2 suaviza as bordas quase sem custo de FPS. O MSAA 4x/8x pesa bem mais, principalmente em placa de entrada.'
               N = { param($v) if ($v['setting.r_csgo_cmaa_enable'] -eq '1') { 'CMAA2' } elseif ((ToInt $v['setting.msaa_samples']) -gt 0) { "$($v['setting.msaa_samples'])x MSAA" } else { 'Nenhum' } }
               A = { param($v) @{ Ok = ($v['setting.r_csgo_cmaa_enable'] -eq '1' -and (ToInt $v['setting.msaa_samples']) -eq 0); Novo = 'CMAA2'; Set = @{ 'setting.msaa_samples' = '0'; 'setting.r_csgo_cmaa_enable' = '1' } } } },
            @{ Id = 'sombras'; Opcional = $true; K = @('setting.videocfg_shadow_quality'); T = 'Qualidade global de sombras: Média (opcional)'
               M = 'Opcional e desmarcado. Quem decide de quem aparece a sombra é a opção "Sombras dinâmicas: Todas" (lá embaixo). A qualidade global muda nitidez e distância das sombras: há quem veja mais em Média/Alta, mas custa FPS. Se você prefere Baixa, deixe assim. O app nunca abaixa esta opção.'
               N = { param($v) switch ($v['setting.videocfg_shadow_quality']) { '0' { 'Baixa' } '1' { 'Média' } '2' { 'Alta' } '3' { 'Muito alta' } default { '?' } } }
               A = { param($v) @{ Ok = ((ToInt $v['setting.videocfg_shadow_quality']) -ge 1); Novo = 'Média'; Set = @{ 'setting.videocfg_shadow_quality' = '1' } } } },
            @{ Id = 'shader'; K = @('setting.shaderquality'); T = 'Detalhe de shader: Baixo'
               M = 'Shader alto deixa a iluminação mais bonita, mas custa FPS e não ajuda a ver ninguém.'
               N = { param($v) if ($v['setting.shaderquality'] -eq '0') { 'Baixo' } else { 'Alto' } }
               A = { param($v) @{ Ok = ($v['setting.shaderquality'] -eq '0'); Novo = 'Baixo'; Set = @{ 'setting.shaderquality' = '0' } } } },
            @{ Id = 'particulas'; K = @('setting.videocfg_particle_detail'); T = 'Detalhe de partículas: Baixo'
               M = 'Menos partículas em explosões, fumaça e tiros: mais FPS justamente na hora da troca de tiro.'
               N = { param($v) switch ($v['setting.videocfg_particle_detail']) { '0' { 'Baixo' } '1' { 'Médio' } '2' { 'Alto' } '3' { 'Muito alto' } default { '?' } } }
               A = { param($v) @{ Ok = ($v['setting.videocfg_particle_detail'] -eq '0'); Novo = 'Baixo'; Set = @{ 'setting.videocfg_particle_detail' = '0' } } } },
            @{ Id = 'ao'; K = @('setting.videocfg_ao_detail'); T = 'Oclusão de ambiente: Desativada'
               M = 'Escurece cantos e encontros de parede. Pesa no FPS e pode deixar inimigo em canto escuro mais difícil de ver.'
               N = { param($v) switch ($v['setting.videocfg_ao_detail']) { '0' { 'Desativada' } '1' { 'Média' } '2' { 'Alta' } default { '?' } } }
               A = { param($v) @{ Ok = ($v['setting.videocfg_ao_detail'] -eq '0'); Novo = 'Desativada'; Set = @{ 'setting.videocfg_ao_detail' = '0' } } } },
            @{ Id = 'filtro'; K = @('setting.r_texturefilteringquality'); T = 'Filtragem de textura: no máximo Anisotrópico 4x'
               M = '8x e 16x quase não mudam a imagem no CS2 e custam um pouco de FPS. Até 4x o app não mexe.'
               N = { param($v) switch ($v['setting.r_texturefilteringquality']) { '0' { 'Bilinear' } '1' { 'Trilinear' } '2' { 'Anisotrópico 2x' } '3' { 'Anisotrópico 4x' } '4' { 'Anisotrópico 8x' } '5' { 'Anisotrópico 16x' } default { '?' } } }
               A = { param($v) @{ Ok = ((ToInt $v['setting.r_texturefilteringquality']) -le 3); Novo = 'Anisotrópico 4x'; Set = @{ 'setting.r_texturefilteringquality' = '3' } } } },
            @{ Id = 'textura'; K = @('setting.videocfg_texture_detail'); T = 'Detalhe de modelo/textura: no máximo Médio'
               M = 'Textura alta ocupa mais memória de vídeo e pode causar engasgos em placa com pouca VRAM. Médio não muda a visibilidade.'
               N = { param($v) switch ($v['setting.videocfg_texture_detail']) { '0' { 'Baixo' } '1' { 'Médio' } '2' { 'Alto' } '3' { 'Muito alto' } default { '?' } } }
               A = { param($v) @{ Ok = ((ToInt $v['setting.videocfg_texture_detail']) -le 1); Novo = 'Médio'; Set = @{ 'setting.videocfg_texture_detail' = '1' } } } }
        )
        foreach ($d in $def) {
            $faltando = @($d.K | Where-Object { -not $v.ContainsKey($_) })
            if ($faltando.Count) { Log "Etapa7: chave ausente no cs2_video.txt ($($faltando -join ', ')); item $($d.Id) pulado"; continue }
            $itens += New-ItemVideo "video-$($d.Id)" $d.T $d.M $d.K $d.N $d.A $(-not $d.Opcional)
        }
    }

    # ---------- AUTOEXEC ----------
    $ae = Get-AutoexecPath
    if ($ae) {
        $hz = Get-HzPrincipal; $fps = Get-FpsMaxAlvo $hz
        $itens += New-Item4 'autoexec' 'Autoexec' "Autoexec com limite de FPS para o seu monitor (fps_max $fps)" `
            "Limite estável um pouco acima do Hz do monitor ($hz Hz) deixa o tempo entre quadros mais regular. Também liga os avisos de FPS/ping/perda na tela e a banda máxima. Se você já tem um autoexec, o app só acrescenta um bloco marcado e não mexe no resto." `
            { param($it) $t = if (Test-Path $it.Dados.Arq) { [IO.File]::ReadAllText($it.Dados.Arq) } else { '' }
              $tem = $t.Contains($MarcaIni); $m = [regex]::Match($t, '(?m)^\s*fps_max\s+(\d+)')
              @{ Atual = $(if ($tem) { "Bloco do app (fps_max $($m.Groups[1].Value))" } elseif ($t) { 'Autoexec seu, sem o bloco do app' } else { 'Não existe' }); Ok = ($tem -and $t.Contains("fps_max $($it.Dados.Fps) ")); Novo = "Bloco do app (fps_max $($it.Dados.Fps))" } } `
            { param($it) Backup-Arquivo 7 'autoexec' $it.Dados.Arq
              $t = if (Test-Path $it.Dados.Arq) { [IO.File]::ReadAllText($it.Dados.Arq) } else { '' }
              $t = [regex]::Replace($t, '(?s)\r?\n?' + [regex]::Escape($MarcaIni) + '.*?' + [regex]::Escape($MarcaFim) + '\r?\n?', "`r`n")
              $novo = ($t.TrimEnd() + "`r`n`r`n" + ((Get-BlocoAutoexec $it.Dados.Fps $it.Dados.Hz) -replace "`r?`n", "`r`n") + "`r`n").TrimStart()
              New-Item -ItemType Directory -Force -Path (Split-Path $it.Dados.Arq) | Out-Null
              [IO.File]::WriteAllText($it.Dados.Arq, $novo, $Utf8SemBom) } `
            $true '' $false @{ Arq = $ae; Fps = $fps; Hz = $hz }
    }

    # ---------- CONFIRA NO JOGO (sem certeza do valor no arquivo, entao e manual) ----------
    $g = 'Confira no jogo (Configurações > Vídeo)'
    $itens += New-Info4 $g 'Sombras dinâmicas: Todas' 'Com "Todas", aparecem as sombras dos jogadores criadas por qualquer luz (lâmpadas, fogo), não só pelo sol. É esta opção que mostra a sombra do inimigo antes dele aparecer.' 'info'
    $itens += New-Info4 $g 'Contraste dos jogadores: Ativado' 'Destaca os modelos dos jogadores contra o fundo.' 'info'
    $itens += New-Info4 $g 'HDR: Desempenho' 'Mais FPS, sem perder visibilidade.' 'info'
    $itens += New-Info4 $g 'FidelityFX Super Resolution: Desativado (maior qualidade)' 'O FSR reduz a resolução interna e deixa a imagem borrada de longe.' 'info'
    if ($script:Escolha43) {
        $itens += New-Info4 $g 'Modo: Tela cheia em janela · Proporção 4:3 · 1280x960' 'Abra o jogo pelo botão "Jogar em 4:3 esticado" abaixo: ele troca a resolução do Windows só enquanto o CS2 estiver aberto. Se aparecer barra preta dos lados: painel NVIDIA > Ajustar tamanho e posição da área de trabalho > Tela cheia, dimensionamento na GPU (AMD: Escalonamento de GPU ligado + Modo de escala: Tela cheia).' 'info'
    } else {
        $itens += New-Info4 $g 'Modo: Tela cheia em janela · resolução nativa do monitor' 'Junto com a "Otimização para jogos em janela" da Etapa 4, tem a mesma latência da tela cheia e o Alt+Tab é instantâneo.' 'info'
    }
    return $itens
}

# ---------- Jogar em 4:3 esticado (veio do Jogar-CS2 da v0.1) ----------
function Invoke-Jogar43 {
    $alvo = $null
    foreach ($l in [Cs2BoostTela]::Monitores()) {
        $p = $l -split '\|'
        $hz = [Cs2BoostTela]::MaiorHz($p[0], 1280, 960)
        if ($hz -gt 0 -and (-not $alvo -or $hz -gt $alvo.Hz)) { $alvo = @{ Saida = $p[0]; Hz = $hz } }
    }
    if (-not $alvo) { Say "Nenhum monitor aceita 1280x960.`n`nCrie essa resolução no painel da NVIDIA (Alterar resolução > Personalizar) ou da AMD (Resoluções personalizadas) e tente de novo." 'Warning'; return }
    if (Get-Process cs2 -ErrorAction SilentlyContinue) { Say 'O CS2 já está aberto. Feche o jogo e clique de novo.' 'Warning'; return }
    if (-not (Ask "A tela vai mudar para 1280x960 a $($alvo.Hz) Hz e o CS2 vai abrir.`n`nQuando você fechar o jogo, a resolução volta sozinha. Deixe o app aberto (ele fica minimizado).`n`nSe a tela ficar presa em 1280x960, use o botão ""Restaurar resolução"".`n`nPode abrir?" 'Jogar em 4:3 esticado')) { return }

    $r = [Cs2BoostTela]::MudarTemporario($alvo.Saida, 1280, 960, $alvo.Hz)
    if ($r -ne 0) { Log "Jogar43: Windows recusou a troca ($r)" }
    try {
        $ui.TxtStatus7.Text = 'Abrindo o CS2 pela Steam...'; Pump
        Open-AsUser 'steam://rungameid/730'
        $t = 0
        while (-not (Get-Process cs2 -ErrorAction SilentlyContinue) -and $t -lt 360) { Pump; Start-Sleep -Milliseconds 500; $t++ }
        if (Get-Process cs2 -ErrorAction SilentlyContinue) {
            $win.WindowState = 'Minimized'
            $ui.TxtStatus7.Text = 'CS2 aberto. Bom jogo! Quando fechar o jogo, a resolução volta sozinha.'
            while (Get-Process cs2 -ErrorAction SilentlyContinue) { Pump; Start-Sleep -Milliseconds 500 }
        } else {
            $ui.TxtStatus7.Text = 'O CS2 não abriu em 3 minutos. Voltei a resolução.'
        }
    } finally {
        foreach ($l in [Cs2BoostTela]::Monitores()) { [void][Cs2BoostTela]::Restaurar(($l -split '\|')[0]) }
        $win.WindowState = 'Normal'; $win.Activate() | Out-Null
        if ($ui.TxtStatus7.Text -like 'CS2 aberto*') { $ui.TxtStatus7.Text = 'Jogo fechado. Resolução normal restaurada.' }
    }
}

# =====================================================================
#  ORGANIZAR A PASTA: move versoes anteriores do app para a pasta "...antigas"
# =====================================================================
function Move-VersoesAntigas {
    try {
        if ($ExePath -and (Test-Path -LiteralPath $ExePath)) {
            # aberto pelo .exe: a pasta e a do .exe; "minha versao" = nome do .exe sem extensao
            $raiz = Split-Path $ExePath -Parent
            $minha = [IO.Path]::GetFileNameWithoutExtension($ExePath)
        } else {
            $minha = Split-Path $PSScriptRoot -Leaf
            $raiz = Split-Path $PSScriptRoot -Parent
        }
        $dest = Get-ChildItem -LiteralPath $raiz -Directory -ErrorAction Stop | Where-Object { $_.Name -match 'antigas' } | Select-Object -First 1
        if (-not $dest) { return }
        $velhos = @(Get-ChildItem -LiteralPath $raiz -ErrorAction Stop | Where-Object { $_.Name -like 'Boost Performance CS2_v.*' -and $_.Name -notin @($minha, "$minha.zip", "$minha.exe") })
        if (-not $velhos.Count) { return }
        $lista = ($velhos | ForEach-Object { "• $($_.Name)" }) -join "`n"
        if (-not (Ask "Encontrei versões anteriores do app nesta pasta:`n`n$lista`n`nMover para ""$($dest.Name)""?" 'Organizar pasta')) { return }
        foreach ($v in $velhos) {
            $alvo = Join-Path $dest.FullName $v.Name
            if (Test-Path -LiteralPath $alvo) { Remove-Item -LiteralPath $alvo -Recurse -Force }   # copia igual que ja estava la
            Move-Item -LiteralPath $v.FullName -Destination $alvo
            Log "Versao antiga movida: $($v.Name)"
        }
    } catch { Log "Mover versoes antigas: $($_.Exception.Message)"; Say "Não deu para mover as versões antigas: $($_.Exception.Message)" 'Warning' }
}
Move-VersoesAntigas

# =====================================================================
#  INTERFACE (WPF)
# =====================================================================
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Boost Performance CS2" Width="1180" Height="780" MinWidth="980" MinHeight="620"
        WindowStartupLocation="CenterScreen" Background="#0F1115" FontFamily="Segoe UI" FontSize="14" Foreground="#E6E8EE">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#2A2F3A"/>
      <Setter Property="Foreground" Value="#E6E8EE"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="0,0,10,0"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primario" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#F5A524"/>
      <Setter Property="Foreground" Value="#14161B"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#1A1E26"/>
      <Setter Property="CornerRadius" Value="8"/>
      <Setter Property="Padding" Value="18,14"/>
      <Setter Property="Margin" Value="0,0,0,12"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="250"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>

    <!-- BARRA LATERAL -->
    <Border Grid.Column="0" Background="#14171D">
      <DockPanel>
        <StackPanel DockPanel.Dock="Top" Margin="22,24,22,18">
          <TextBlock Text="Boost Performance" FontSize="21" FontWeight="Bold" Foreground="#F5A524"/>
          <TextBlock Text="CS2" FontSize="21" FontWeight="Bold" Foreground="#E6E8EE" Margin="0,-4,0,0"/>
          <TextBlock x:Name="TxtVersao" Text="v0.2" Foreground="#7D8594" FontSize="12" Margin="0,2,0,0"/>
        </StackPanel>
        <StackPanel DockPanel.Dock="Bottom" Margin="22,10,22,20">
          <TextBlock Text="Nada é aplicado sem você clicar em Executar." TextWrapping="Wrap" Foreground="#7D8594" FontSize="12"/>
          <TextBlock Margin="0,14,0,0" Text="Gostou do aplicativo?" FontSize="14" FontWeight="Bold" Foreground="#E6E8EE"/>
          <TextBlock Margin="0,4,0,0" Foreground="#9AA3B2" FontSize="12" TextWrapping="Wrap">Envie seu feedback em meu <Hyperlink x:Name="LinkDnl" Foreground="#F5A524" ToolTip="Abre o perfil do criador (DNL) na Steam">Perfil da Steam</Hyperlink></TextBlock>
          <TextBlock Margin="0,2,0,0" Foreground="#9AA3B2" FontSize="12" TextWrapping="Wrap">Apoie o desenvolvimento com uma <Hyperlink x:Name="LinkSkin" Foreground="#F5A524" ToolTip="Abre uma proposta de troca na Steam">Skin de CS</Hyperlink></TextBlock>
        </StackPanel>
        <ListBox x:Name="ListaEtapas" Background="Transparent" BorderThickness="0" Foreground="#E6E8EE"
                 ScrollViewer.HorizontalScrollBarVisibility="Disabled">
          <ListBox.ItemContainerStyle>
            <Style TargetType="ListBoxItem">
              <Setter Property="Padding" Value="14,10"/>
              <Setter Property="Cursor" Value="Hand"/>
              <Setter Property="Template">
                <Setter.Value>
                  <ControlTemplate TargetType="ListBoxItem">
                    <Border x:Name="bd" Background="Transparent" CornerRadius="6" Padding="{TemplateBinding Padding}" Margin="10,2">
                      <ContentPresenter/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#1D222B"/></Trigger>
                      <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="#262C37"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </Setter.Value>
              </Setter>
            </Style>
          </ListBox.ItemContainerStyle>
        </ListBox>
      </DockPanel>
    </Border>

    <!-- CONTEUDO: ETAPA 1 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa1" Margin="32,26,32,20">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>

      <StackPanel Grid.Row="0" Margin="0,0,0,14">
        <TextBlock Text="ETAPA 1 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Diagnóstico do PC" FontSize="26" FontWeight="Bold" Margin="0,2,0,0"/>
      </StackPanel>

      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Leio processador, placa de vídeo, memória, placa-mãe, discos, Windows, monitores e programas abertos.<LineBreak/>
            • Procuro a Steam, o CS2, o mapa de benchmark e confiro os requisitos da FACEIT.<LineBreak/>
            • <Bold>Nada é alterado no PC.</Bold> Leva cerca de 30 segundos (a janela pode parar um instante).
          </TextBlock>
          <TextBlock Margin="0,10,0,0" Foreground="#7D8594" FontSize="12"
                     Text="Administrador: já concedido  ·  Tela pisca: não  ·  Precisa reiniciar: não  ·  Desfazer: não há o que desfazer"/>
        </StackPanel>
      </Border>

      <StackPanel Grid.Row="2" Margin="0,4,0,12">
        <StackPanel Orientation="Horizontal">
          <Button x:Name="BtnExecutar" Content="Executar diagnóstico" Style="{StaticResource Primario}"/>
          <Button x:Name="BtnPular" Content="Pular etapa"/>
        </StackPanel>
        <TextBlock x:Name="TxtStatus" Margin="0,10,0,4" Foreground="#9AA3B2" Text=""/>
        <ProgressBar x:Name="Progresso" Height="4" Minimum="0" Maximum="10" Value="0" Background="#232833" Foreground="#F5A524" BorderThickness="0" Visibility="Collapsed"/>
      </StackPanel>

      <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelResultados"/>
      </ScrollViewer>

      <WrapPanel Grid.Row="4" x:Name="PainelAcoes" Margin="0,12,0,0" Visibility="Collapsed">
        <Button x:Name="BtnClaude" Content="Analisar com o Claude" Margin="0,0,10,8"/>
        <Button x:Name="BtnCopiar" Content="Copiar resultado" Margin="0,0,10,8"/>
        <Button x:Name="BtnMapa" Content="Abrir mapa na Oficina" Margin="0,0,10,8"/>
        <Button x:Name="BtnPresentMon" Content="Baixar medidor de FPS" Margin="0,0,10,8"/>
        <Button x:Name="BtnPasta" Content="Abrir pasta dos resultados" Margin="0,0,10,8"/>
        <Button x:Name="BtnAvancar" Content="Avançar para a Etapa 2  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 4 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa4" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>

      <StackPanel Grid.Row="0" Margin="0,0,0,14">
        <TextBlock Text="ETAPA 4 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Windows e rede" FontSize="26" FontWeight="Bold" Margin="0,2,0,0"/>
      </StackPanel>

      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Primeiro eu verifico o PC e listo tudo o que pode melhorar, com o motivo de cada item. <Bold>Nessa hora nada muda.</Bold><LineBreak/>
            • Você marca o que quer. Ao clicar em Aplicar, crio um ponto de restauração do Windows e aplico um item por vez.<LineBreak/>
            • Se você marcar itens de rede, meço a conexão antes e depois e mostro a comparação (ping, jitter, perda e rede ocupada).<LineBreak/>
            • Tudo fica guardado para o botão "Desfazer etapa 4". Não mexo no Windows Defender nem nas proteções exigidas pela FACEIT.
          </TextBlock>
          <TextBlock Margin="0,10,0,0" Foreground="#7D8594" FontSize="12" TextWrapping="Wrap"
                     Text="Administrador: já concedido  ·  Internet: cai uns segundos se mexer na placa de rede  ·  Tela: pisca se mudar o Hz  ·  Reiniciar: só alguns itens (marcados)"/>
        </StackPanel>
      </Border>

      <StackPanel Grid.Row="2" Margin="0,4,0,12">
        <StackPanel Orientation="Horizontal">
          <Button x:Name="BtnVerificar4" Content="Verificar o PC" Style="{StaticResource Primario}"/>
          <Button x:Name="BtnAplicar4" Content="Aplicar selecionados" IsEnabled="False"/>
          <Button x:Name="BtnDesfazer4" Content="Desfazer etapa 4"/>
          <Button x:Name="BtnTesteRede4" Content="Testar rede agora"/>
        </StackPanel>
        <StackPanel Margin="0,10,0,0">
          <CheckBox x:Name="ChkTesteRede4" IsChecked="True" Foreground="#C5CAD3" Margin="0,0,0,4"
                    Content="Medir a rede antes e depois quando eu aplicar itens de rede (cerca de 1 minuto cada teste)"/>
          <CheckBox x:Name="ChkCarga4" IsChecked="True" Foreground="#C5CAD3"
                    Content="Incluir o teste com a rede ocupada (bufferbloat): baixa e descarta até ~250 MB por teste"/>
        </StackPanel>
        <TextBlock x:Name="TxtStatus4" Margin="0,10,0,4" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
        <ProgressBar x:Name="Progresso4" Height="4" Minimum="0" Maximum="10" Value="0" Background="#232833" Foreground="#F5A524" BorderThickness="0" Visibility="Collapsed"/>
      </StackPanel>

      <ScrollViewer Grid.Row="3" x:Name="ScrollItens4" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelItens4"/>
      </ScrollViewer>

      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancar4" Content="Avançar para a Etapa 5  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPAS 2 e 8 (BENCHMARK) -->
    <Grid Grid.Column="1" x:Name="PainelBenchEtapa" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0" Margin="0,0,0,14">
        <TextBlock x:Name="TxtBenchNum" Text="ETAPA 2 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock x:Name="TxtBenchTitulo" Text="Benchmark" FontSize="26" FontWeight="Bold" Margin="0,2,0,0"/>
      </StackPanel>
      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Confiro se algo está atrapalhando (Windows Update, antivírus, programas pesados).<LineBreak/>
            • Abro o CS2 (ou uso o que já está aberto) no mapa "CS2 FPS BENCHMARK" da Oficina: ele roda sozinho por uns 2 minutos. Não mexa no PC. Se o mapa não abrir sozinho, deixo o comando copiado para você colar no console.<LineBreak/>
            • O medidor de FPS (PresentMon, da Intel) grava cada quadro. Quando o resultado aparecer, feche o CS2: eu calculo FPS médio, 1% low, 0,1% low, tempo por quadro, uso de CPU e placa de vídeo e o gargalo.<LineBreak/>
            • O teste usa os seus gráficos atuais e não muda nada no PC.
          </TextBlock>
          <StackPanel x:Name="PainelModo8" Orientation="Horizontal" Margin="0,12,0,0" Visibility="Collapsed">
            <TextBlock Text="Este teste é:" Foreground="#C5CAD3" VerticalAlignment="Center" Margin="0,0,14,0"/>
            <RadioButton x:Name="RbDepois" GroupName="Modo" IsChecked="True" Content="Depois de tudo" Foreground="#E6E8EE" Margin="0,0,18,0" VerticalAlignment="Center"/>
            <RadioButton x:Name="RbIntermediario" GroupName="Modo" Content="Intermediário (depois do Windows, antes dos gráficos)" Foreground="#E6E8EE" VerticalAlignment="Center"/>
          </StackPanel>
        </StackPanel>
      </Border>
      <StackPanel Grid.Row="2" Margin="0,4,0,12">
        <WrapPanel>
          <Button x:Name="BtnRodarB" Content="Rodar benchmark" Style="{StaticResource Primario}" Margin="0,0,10,6"/>
          <Button x:Name="BtnTerminouB" Content="O teste terminou" Visibility="Collapsed" Margin="0,0,10,6"/>
          <Button x:Name="BtnCancelarB" Content="Cancelar" Visibility="Collapsed" Margin="0,0,10,6"/>
          <Button x:Name="BtnClaudeB" Content="Analisar com o Claude" Visibility="Collapsed" Margin="0,0,10,6"/>
        </WrapPanel>
        <TextBlock x:Name="TxtStatusB" Margin="0,8,0,0" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
      </StackPanel>
      <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelBench"/>
      </ScrollViewer>
      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancarB" Content="Avançar  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 7 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa7" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0" Margin="0,0,0,14">
        <TextBlock Text="ETAPA 7 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Gráficos do CS2" FontSize="26" FontWeight="Bold" Margin="0,2,0,0"/>
      </StackPanel>
      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Leio as configurações de vídeo do CS2 e mostro o que pode dar mais FPS <Bold>sem tirar visibilidade</Bold> (o app nunca abaixa as sombras).<LineBreak/>
            • Você marca o que quer. Guardo uma cópia dos arquivos e aplico com o CS2 fechado.<LineBreak/>
            • Instalo o autoexec com o limite de FPS certo para o seu monitor. Não mexo em sensibilidade, mira, binds ou viewmodel.
          </TextBlock>
          <StackPanel Orientation="Horizontal" Margin="0,12,0,0">
            <TextBlock Text="Resolução:" Foreground="#C5CAD3" VerticalAlignment="Center" Margin="0,0,14,0"/>
            <RadioButton x:Name="RbNativa" GroupName="Res" Content="Nativa do monitor" Foreground="#E6E8EE" Margin="0,0,18,0" VerticalAlignment="Center"/>
            <RadioButton x:Name="Rb43" GroupName="Res" Content="4:3 esticado (1280x960)" Foreground="#E6E8EE" VerticalAlignment="Center"/>
          </StackPanel>
          <TextBlock Margin="0,10,0,0" Foreground="#7D8594" FontSize="12" TextWrapping="Wrap"
                     Text="CS2: precisa estar fechado para aplicar  ·  Desfazer: volta os arquivos do jogo como estavam  ·  Seguro para VAC e FACEIT (só arquivos de configuração)"/>
        </StackPanel>
      </Border>
      <StackPanel Grid.Row="2" Margin="0,4,0,12">
        <WrapPanel>
          <Button x:Name="BtnVerificar7" Content="Verificar" Style="{StaticResource Primario}" Margin="0,0,10,6"/>
          <Button x:Name="BtnAplicar7" Content="Aplicar selecionados" IsEnabled="False" Margin="0,0,10,6"/>
          <Button x:Name="BtnDesfazer7" Content="Desfazer etapa 7" Margin="0,0,10,6"/>
          <Button x:Name="BtnJogar43" Content="Jogar em 4:3 esticado" Visibility="Collapsed" Margin="0,0,10,6"/>
          <Button x:Name="BtnRestaurarRes" Content="Restaurar resolução" Margin="0,0,10,6"/>
        </WrapPanel>
        <TextBlock x:Name="TxtStatus7" Margin="0,8,0,0" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
      </StackPanel>
      <ScrollViewer Grid.Row="3" x:Name="ScrollItens7" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelItens7"/>
      </ScrollViewer>
      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancar7" Content="Avançar para a Etapa 8  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 3 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa3" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0">
        <TextBlock Text="ETAPA 3 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Drivers" FontSize="26" FontWeight="Bold" Margin="0,2,0,14"/>
      </StackPanel>
      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Confiro os drivers que mais pesam no CS2: <Bold>placa de vídeo</Bold>, <Bold>placa de rede</Bold> e <Bold>chipset</Bold>, além da placa-mãe e da BIOS.<LineBreak/>
            • Também procuro aparelhos sem driver no Gerenciador de Dispositivos.<LineBreak/>
            • <Bold>Não instalo nada.</Bold> No final ficam os links oficiais para você baixar o que precisar.
          </TextBlock>
          <TextBlock Margin="0,10,0,0" Foreground="#7D8594" FontSize="12" TextWrapping="Wrap"
                     Text="Só leitura: nada no PC é alterado  ·  Depois de instalar um driver, reinicie o PC e clique em Verificar de novo"/>
        </StackPanel>
      </Border>
      <StackPanel Grid.Row="2">
        <WrapPanel Margin="0,4,0,0">
          <Button x:Name="BtnVerificar3" Content="Verificar de novo" Margin="0,0,10,8"/>
          <Button x:Name="BtnCopiar3" Content="Copiar modelos do hardware" Margin="0,0,10,8"/>
        </WrapPanel>
        <TextBlock x:Name="TxtStatus3" Margin="0,4,0,6" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
      </StackPanel>
      <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelItens3"/>
      </ScrollViewer>
      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancar3" Content="Avançar para a Etapa 4  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 5 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa5" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0">
        <TextBlock Text="ETAPA 5 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Steam" FontSize="26" FontWeight="Bold" Margin="0,2,0,14"/>
      </StackPanel>
      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Leio as <Bold>opções de inicialização do CS2</Bold> e aponto os parâmetros antigos ou que atrapalham (muitos foram copiados de vídeos do CS:GO e não servem mais).<LineBreak/>
            • Mostro a linha nova e você escolhe: <Bold>Automático</Bold> (fecho a Steam, guardo uma cópia, edito e abro de novo) ou <Bold>Manual</Bold> (copio a linha e abro a tela certa da Steam para você colar).<LineBreak/>
            • No final, um checklist das opções da própria Steam que valem conferir.
          </TextBlock>
          <WrapPanel Margin="0,12,0,0">
            <RadioButton x:Name="RbAuto5" Content="Automático" IsChecked="True" Foreground="#E6E8EE" Margin="0,0,22,0"/>
            <RadioButton x:Name="RbManual5" Content="Manual (passo a passo)" Foreground="#E6E8EE"/>
          </WrapPanel>
          <StackPanel x:Name="PainelConta5" Orientation="Horizontal" Margin="0,10,0,0" Visibility="Collapsed">
            <TextBlock Text="Conta da Steam:" Foreground="#C5CAD3" VerticalAlignment="Center" Margin="0,0,10,0"/>
            <ComboBox x:Name="CmbConta5" MinWidth="260"/>
            <TextBlock Text="(detectei a que mais joga CS2; é ela que entra sozinha quando o app abre a Steam)" Foreground="#7D8594" FontSize="12" VerticalAlignment="Center" Margin="10,0,0,0"/>
          </StackPanel>
          <CheckBox x:Name="ChkCondebug5" IsChecked="True" Foreground="#C5CAD3" Margin="0,10,0,0"
                    Content="Deixar o -condebug fixo (o benchmark funciona até com o CS2 já aberto; só grava o console num arquivo)"/>
        </StackPanel>
      </Border>
      <StackPanel Grid.Row="2">
        <WrapPanel Margin="0,4,0,0">
          <Button x:Name="BtnAplicar5" Content="Aplicar a linha nova" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
          <Button x:Name="BtnVerificar5" Content="Verificar de novo" Margin="0,0,10,8"/>
          <Button x:Name="BtnDesfazer5" Content="Desfazer" Margin="0,0,10,8"/>
        </WrapPanel>
        <TextBlock x:Name="TxtStatus5" Margin="0,4,0,6" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
      </StackPanel>
      <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelItens5"/>
      </ScrollViewer>
      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancar5" Content="Avançar para a Etapa 6  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 6 -->
    <Grid Grid.Column="1" x:Name="PainelEtapa6" Margin="32,26,32,20" Visibility="Collapsed">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0">
        <TextBlock Text="ETAPA 6 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
        <TextBlock Text="Painel NVIDIA" FontSize="26" FontWeight="Bold" Margin="0,2,0,14"/>
      </StackPanel>
      <Border Grid.Row="1" Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Leio o perfil do <Bold>Counter-Strike 2</Bold> direto no driver da NVIDIA e mostro só o que vale mudar, com o motivo.<LineBreak/>
            • <Bold>Não altero nada</Bold>: você muda no Painel de Controle NVIDIA, em Gerenciar as configurações 3D &gt; Configurações do programa &gt; Counter-Strike 2.<LineBreak/>
            • Depois de mudar, clique em Verificar de novo para conferir.
          </TextBlock>
        </StackPanel>
      </Border>
      <StackPanel Grid.Row="2">
        <WrapPanel Margin="0,4,0,0">
          <Button x:Name="BtnAbrirNv6" Content="Abrir o Painel de Controle NVIDIA" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
          <Button x:Name="BtnVerificar6" Content="Verificar de novo" Margin="0,0,10,8"/>
        </WrapPanel>
        <TextBlock x:Name="TxtStatus6" Margin="0,4,0,6" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
      </StackPanel>
      <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="PainelItens6"/>
      </ScrollViewer>
      <WrapPanel Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="BtnAvancar6" Content="Avançar para a Etapa 7  →" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
      </WrapPanel>
    </Grid>

    <!-- CONTEUDO: ETAPA 9 -->
    <StackPanel Grid.Column="1" x:Name="PainelEtapa9" Margin="32,26,32,20" Visibility="Collapsed">
      <TextBlock Text="ETAPA 9 DE 9" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
      <TextBlock Text="Relatório" FontSize="26" FontWeight="Bold" Margin="0,2,0,14"/>
      <Border Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="O que vai acontecer" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
          <TextBlock TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22">
            • Monto uma página com o resumo do seu PC, os gargalos, <Bold>tudo o que o app mudou</Bold> (com antes e depois) e os gráficos da rede antes e depois.<LineBreak/>
            • No final, o que ainda vale fazer na BIOS ou no hardware (XMP/EXPO, Resizable BAR, dual channel, SSD, cabo de rede), com ganho esperado e risco.<LineBreak/>
            • A página abre no navegador e fica salva. Funciona sem internet.
          </TextBlock>
          <TextBlock Margin="0,10,0,0" Foreground="#7D8594" FontSize="12" TextWrapping="Wrap"
                     Text="Só leitura: nada no PC é alterado  ·  Os gráficos de FPS usam os benchmarks das etapas 2 e 8"/>
        </StackPanel>
      </Border>
      <WrapPanel Margin="0,4,0,0">
        <Button x:Name="BtnGerar9" Content="Gerar relatório" Style="{StaticResource Primario}" Margin="0,0,10,8"/>
        <Button x:Name="BtnAbrir9" Content="Abrir o último" IsEnabled="False" Margin="0,0,10,8"/>
        <Button x:Name="BtnClaude9" Content="Analisar com o Claude" Margin="0,0,10,8"/>
        <Button x:Name="BtnPasta9" Content="Abrir pasta dos resultados" Margin="0,0,10,8"/>
      </WrapPanel>
      <TextBlock x:Name="TxtStatus9" Margin="0,8,0,0" Foreground="#9AA3B2" TextWrapping="Wrap" Text=""/>
    </StackPanel>

    <!-- CONTEUDO: ETAPAS AINDA NAO DISPONIVEIS -->
    <StackPanel Grid.Column="1" x:Name="PainelEmBreve" Margin="32,26,32,20" Visibility="Collapsed">
      <TextBlock x:Name="TxtEmBreveNum" Foreground="#7D8594" FontSize="12" FontWeight="SemiBold"/>
      <TextBlock x:Name="TxtEmBreveTitulo" FontSize="26" FontWeight="Bold" Margin="0,2,0,14"/>
      <Border Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Text="Chega na próxima versão do app" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8" Foreground="#F5A524"/>
          <TextBlock x:Name="TxtEmBreveDesc" TextWrapping="Wrap" Foreground="#C5CAD3" LineHeight="22"/>
        </StackPanel>
      </Border>
    </StackPanel>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$win = [Windows.Markup.XamlReader]::Load($reader)
function El($n) { $win.FindName($n) }

$ui = @{}
foreach ($n in 'TxtVersao', 'LinkDnl', 'LinkSkin', 'ListaEtapas', 'PainelEtapa1', 'PainelEmBreve', 'TxtEmBreveNum', 'TxtEmBreveTitulo', 'TxtEmBreveDesc',
               'BtnExecutar', 'BtnPular', 'TxtStatus', 'Progresso', 'PainelResultados', 'PainelAcoes',
               'BtnClaude', 'BtnCopiar', 'BtnMapa', 'BtnPresentMon', 'BtnPasta', 'BtnAvancar',
               'PainelEtapa4', 'BtnVerificar4', 'BtnAplicar4', 'BtnDesfazer4', 'BtnAvancar4', 'TxtStatus4', 'Progresso4', 'ScrollItens4', 'PainelItens4', 'BtnTesteRede4', 'ChkTesteRede4', 'ChkCarga4',
               'PainelEtapa7', 'BtnVerificar7', 'BtnAplicar7', 'BtnDesfazer7', 'BtnJogar43', 'BtnRestaurarRes', 'TxtStatus7', 'ScrollItens7', 'PainelItens7', 'BtnAvancar7', 'RbNativa', 'Rb43',
               'PainelEtapa6', 'BtnAbrirNv6', 'BtnVerificar6', 'TxtStatus6', 'PainelItens6', 'BtnAvancar6',
               'PainelEtapa5', 'PainelConta5', 'CmbConta5', 'RbAuto5', 'RbManual5', 'ChkCondebug5', 'BtnAplicar5', 'BtnVerificar5', 'BtnDesfazer5', 'TxtStatus5', 'PainelItens5', 'BtnAvancar5',
               'PainelEtapa3', 'BtnVerificar3', 'BtnCopiar3', 'TxtStatus3', 'PainelItens3', 'BtnAvancar3',
               'PainelEtapa9', 'BtnGerar9', 'BtnAbrir9', 'BtnClaude9', 'BtnPasta9', 'TxtStatus9',
               'PainelBenchEtapa', 'TxtBenchNum', 'TxtBenchTitulo', 'PainelModo8', 'RbDepois', 'RbIntermediario', 'BtnRodarB', 'BtnTerminouB', 'BtnCancelarB', 'BtnClaudeB', 'TxtStatusB', 'PainelBench', 'BtnAvancarB') { $ui[$n] = El $n }
$ui.TxtVersao.Inlines.Clear()
$ui.TxtVersao.Inlines.Add((New-Object System.Windows.Documents.Run("$AppVersaoTxt  ·  ")))
$lnkLeia = New-Object System.Windows.Documents.Hyperlink((New-Object System.Windows.Documents.Run('LEIA-ME')))
$lnkLeia.Foreground = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#F5A524'); $lnkLeia.ToolTip = 'Abre o guia do app'
$lnkLeia.Add_Click({
    $arq = Join-Path $PSScriptRoot 'LEIA-ME.txt'
    if (Test-Path -LiteralPath $arq) { Start-Process notepad.exe -ArgumentList "`"$arq`"" } else { Say 'Não encontrei o LEIA-ME.txt junto do app.' 'Warning' }
})
$ui.TxtVersao.Inlines.Add($lnkLeia)
$ui.TxtVersao.Inlines.Add((New-Object System.Windows.Documents.Run('  ·  assistente em etapas')))
$UrlAutor = 'https://steamcommunity.com/id/danninu/'
$IdSteamAutor = '76561198002084764'     # perfil danninu (partner 41819036 do link de troca)
$UrlTroca = 'https://steamcommunity.com/tradeoffer/new/?partner=41819036&token=cgl2ahhk'
$ui.LinkDnl.Add_Click({ Open-AsUser $UrlAutor })
$ui.LinkSkin.Add_Click({ Open-AsUser $UrlTroca })

$conv = New-Object System.Windows.Media.BrushConverter
function Brush($hex) { $conv.ConvertFromString($hex) }
$Cores = @{ ok = '#3FB950'; aviso = '#D29922'; ruim = '#F85149'; info = '#5B6372'; alto = '#F85149'; medio = '#D29922'; baixo = '#58A6FF' }

# ---------- barra lateral ----------
$Etapas = @(
    @{ N = 1; T = 'Diagnóstico';          D = '' },
    @{ N = 2; T = 'Benchmark "antes"';    D = "• Abre o CS2 direto no mapa de benchmark e mede FPS médio, 1% low, 0,1% low e frametime com o PresentMon.`n• Confere se o Windows Update ou outro programa está atrapalhando.`n• Salva como resultado ""antes"" e oferece enviar ao Claude." },
    @{ N = 3; T = 'Drivers';              D = "• Confere os drivers de vídeo, rede e chipset, a placa-mãe e a BIOS, e procura aparelhos sem driver.`n• Não instala nada: no final entrega os links oficiais de download." },
    @{ N = 4; T = 'Windows e rede';              D = "• Lista tudo o que pretende mudar e aplica um item por vez, com o motivo: plano de energia, gravação da Game Bar, agendamento de GPU, otimizações para jogos em janela, GPU dedicada para o CS2, efeitos visuais, apps em segundo plano, programas na inicialização (você escolhe), pausa do Windows Update e taxa de atualização do monitor.`n• Cria ponto de restauração antes e guarda tudo para o botão Desfazer.`n• Não mexe no Windows Defender nem em proteções exigidas pela FACEIT." },
    @{ N = 5; T = 'Steam';                D = "• Limpa as opções de inicialização do CS2 (Automático ou Manual), com cópia para desfazer.`n• Checklist das opções da Steam que valem conferir." },
    @{ N = 6; T = 'Painel NVIDIA';        D = "• Lê o perfil do CS2 no driver da NVIDIA (sem alterar nada) e devolve um checklist do que vale mudar." },
    @{ N = 7; T = 'Gráficos do CS2';      D = "• Ajusta os gráficos para FPS e visibilidade (com backup) e instala o autoexec com o limite de FPS certo para o seu monitor.`n• Pergunta antes de usar 4:3 esticado e traz o botão ""Jogar em 4:3"" que volta a resolução sozinho.`n• Não mexe em sensibilidade, mira, binds ou viewmodel." },
    @{ N = 8; T = 'Benchmark "depois"';   D = "• Mesmo mapa e mesma medição da Etapa 2.`n• Calcula o ganho em números e porcentagem e mostra se o gargalo mudou.`n• Botão para mandar diagnóstico + antes + depois ao Claude de uma vez." },
    @{ N = 9; T = 'Relatório';            D = "• Página com gráficos de antes e depois, todas as alterações feitas e o que mais fez efeito.`n• Recomendações de BIOS (XMP/EXPO, Resizable BAR) com ganho esperado e risco." }
)
$script:Pontos = @{}
foreach ($e in $Etapas) {
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 9; $dot.Height = 9; $dot.Margin = '0,0,12,0'; $dot.VerticalAlignment = 'Center'
    $dot.Fill = Brush $(if ($e.N -eq 1) { '#F5A524' } else { '#3A404C' })
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = "$($e.N).  $($e.T)"
    if ($e.N -notin 1, 2, 3, 4, 5, 6, 7, 8, 9) { $tb.Foreground = Brush '#8A92A1' }
    [void]$sp.Children.Add($dot); [void]$sp.Children.Add($tb)
    $script:Pontos[$e.N] = $dot
    [void]$ui.ListaEtapas.Items.Add($sp)
}

$ui.ListaEtapas.Add_SelectionChanged({
    $i = $ui.ListaEtapas.SelectedIndex
    if ($i -lt 0) { return }
    $e = $Etapas[$i]
    $ui.PainelEtapa1.Visibility = $(if ($e.N -eq 1) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa3.Visibility = $(if ($e.N -eq 3) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa5.Visibility = $(if ($e.N -eq 5) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa6.Visibility = $(if ($e.N -eq 6) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa4.Visibility = $(if ($e.N -eq 4) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa7.Visibility = $(if ($e.N -eq 7) { 'Visible' } else { 'Collapsed' })
    $ui.PainelEtapa9.Visibility = $(if ($e.N -eq 9) { 'Visible' } else { 'Collapsed' })
    $ui.PainelBenchEtapa.Visibility = $(if ($e.N -in 2, 8) { 'Visible' } else { 'Collapsed' })
    if ($e.N -in 2, 8) { Set-ModoBench $e.N }
    $ui.PainelEmBreve.Visibility = $(if ($e.N -in 1, 2, 3, 4, 5, 6, 7, 8, 9) { 'Collapsed' } else { 'Visible' })
    if ($e.N -eq 7 -and -not $script:Verificado7) { $win.Dispatcher.BeginInvoke([Action]{ Invoke-Verificar7 }) | Out-Null }
    if ($e.N -eq 4 -and -not $script:Verificado4) {
        # a verificacao e so leitura: roda sozinha na primeira vez que abre a etapa
        $win.Dispatcher.BeginInvoke([Action]{ Invoke-Verificar4 }) | Out-Null
    }
    if ($e.N -eq 6 -and -not $script:Verificado6) { $win.Dispatcher.BeginInvoke([Action]{ Invoke-Verificar6 }) | Out-Null }
    if ($e.N -eq 5 -and -not $script:Verificado5) { $win.Dispatcher.BeginInvoke([Action]{ Invoke-Verificar5 }) | Out-Null }
    if ($e.N -eq 3 -and -not $script:Verificado3) { $win.Dispatcher.BeginInvoke([Action]{ Invoke-Verificar3 }) | Out-Null }
    if ($e.N -notin 1, 2, 3, 4, 5, 6, 7, 8, 9) {
        $ui.TxtEmBreveNum.Text = "ETAPA $($e.N) DE 9"
        $ui.TxtEmBreveTitulo.Text = $e.T
        $ui.TxtEmBreveDesc.Text = $e.D
    }
})
$ui.ListaEtapas.SelectedIndex = 0

# ---------- desenho dos resultados ----------
function New-Text($t, $cor = '#E6E8EE', $tam = 14, $peso = 'Normal') {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $t; $tb.Foreground = Brush $cor; $tb.FontSize = $tam; $tb.FontWeight = $peso; $tb.TextWrapping = 'Wrap'
    return $tb
}

function Show-Resultados {
    $p = $ui.PainelResultados
    $p.Children.Clear()

    # Card de resumo
    $card = New-Object System.Windows.Controls.Border
    $card.Style = $win.FindResource('Card'); $card.BorderBrush = Brush '#F5A524'; $card.BorderThickness = '1'
    $st = New-Object System.Windows.Controls.StackPanel
    [void]$st.Children.Add((New-Text 'Resumo: prováveis gargalos' '#F5A524' 16 'SemiBold'))
    $ordem = @{ alto = 0; medio = 1; baixo = 2 }
    $lista = @($script:Achados | Sort-Object { $ordem[$_.N] })
    if ($lista.Count -eq 0) {
        $ok = New-Text 'Nenhum problema grave encontrado. O próximo passo é medir o FPS no benchmark (Etapa 2).' $Cores.ok 14
        $ok.Margin = '0,8,0,0'; [void]$st.Children.Add($ok)
    }
    $rotulo = @{ alto = 'IMPORTANTE'; medio = 'MÉDIO'; baixo = 'LEVE' }
    foreach ($a in $lista) {
        $g = New-Object System.Windows.Controls.StackPanel; $g.Margin = '0,10,0,0'
        $l1 = New-Text "●  $($rotulo[$a.N])  ·  $($a.T)" $Cores[$a.N] 14 'SemiBold'
        $l2 = New-Text $a.D '#AEB5C1' 13; $l2.Margin = '22,2,0,0'
        [void]$g.Children.Add($l1); [void]$g.Children.Add($l2); [void]$st.Children.Add($g)
    }
    $nota = New-Text 'Se o gargalo é o processador ou a placa de vídeo, só o benchmark da Etapa 2 confirma.' '#7D8594' 12
    $nota.Margin = '0,12,0,0'; [void]$st.Children.Add($nota)
    $card.Child = $st; [void]$p.Children.Add($card)

    # Cards de cada secao
    foreach ($s in $script:Sections) {
        $c = New-Object System.Windows.Controls.Border
        $c.Style = $win.FindResource('Card')
        $sp = New-Object System.Windows.Controls.StackPanel
        $t = New-Text $s.T '#E6E8EE' 15 'SemiBold'; $t.Margin = '0,0,0,6'
        [void]$sp.Children.Add($t)
        foreach ($r in $s.Rows) {
            $g = New-Object System.Windows.Controls.Grid
            $g.Margin = '0,4,0,0'
            foreach ($w in 20, 250) { $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = $w; [void]$g.ColumnDefinitions.Add($cd) }
            $cdx = New-Object System.Windows.Controls.ColumnDefinition; $cdx.Width = '*'; [void]$g.ColumnDefinitions.Add($cdx)
            $d = New-Text '●' $Cores[$r.S] 12
            $l = New-Text $r.L '#9AA3B2' 14
            $v = New-Text $r.V $(if ($r.S -eq 'ruim') { '#FF8A80' } else { '#E6E8EE' }) 14
            [System.Windows.Controls.Grid]::SetColumn($l, 1); [System.Windows.Controls.Grid]::SetColumn($v, 2)
            [void]$g.Children.Add($d); [void]$g.Children.Add($l); [void]$g.Children.Add($v)
            [void]$sp.Children.Add($g)
        }
        $c.Child = $sp; [void]$p.Children.Add($c)
    }
}

# ---------- executar diagnostico ----------
$ui.BtnExecutar.Add_Click({
    $ui.BtnExecutar.IsEnabled = $false; $ui.BtnPular.IsEnabled = $false
    $ui.PainelAcoes.Visibility = 'Collapsed'
    $ui.PainelResultados.Children.Clear()
    $script:Diag = [ordered]@{ Data = (Get-Date).ToString('s'); VersaoApp = $AppVersion }
    $script:Sections.Clear(); $script:Achados.Clear()

    $passos = @(
        @{ T = 'Lendo o processador...';                      F = { Diag-Processador } },
        @{ T = 'Lendo a placa de vídeo e o driver...';        F = { Diag-Video } },
        @{ T = 'Lendo a memória RAM...';                      F = { Diag-Memoria } },
        @{ T = 'Lendo a placa-mãe...';                        F = { Diag-PlacaMae } },
        @{ T = 'Procurando Steam, CS2 e mapa de benchmark...'; F = { Diag-Steam } },
        @{ T = 'Lendo os discos...';                          F = { Diag-Discos } },
        @{ T = 'Lendo o Windows e o plano de energia...';     F = { Diag-Windows } },
        @{ T = 'Conferindo requisitos da FACEIT...';          F = { Diag-Faceit } },
        @{ T = 'Lendo monitores e taxa de atualização...';    F = { Diag-Monitores } },
        @{ T = 'Lendo a placa de rede...';                   F = { Diag-Rede } },
        @{ T = 'Vendo programas abertos e na inicialização...'; F = { Diag-SegundoPlano; Diag-Inicializacao } }
    )
    $ui.Progresso.Maximum = $passos.Count; $ui.Progresso.Value = 0; $ui.Progresso.Visibility = 'Visible'
    $falhas = @()
    foreach ($p in $passos) {
        $ui.TxtStatus.Text = $p.T; Pump
        try { & $p.F } catch { $falhas += $p.T; Log "ERRO em '$($p.T)': $($_.Exception.Message)" }
        $ui.Progresso.Value += 1; Pump
    }

    # salva resultados
    try {
        $script:Diag.Achados = @($script:Achados | ForEach-Object { [ordered]@{ Nivel = $_.N; Texto = $_.T; Dica = $_.D } })
        $script:Diag | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $ResultDir 'diagnostico.json') -Encoding UTF8
        Get-DiagText | Set-Content (Join-Path $ResultDir 'diagnostico.txt') -Encoding UTF8
    } catch { Log "ERRO ao salvar: $($_.Exception.Message)" }

    Show-Resultados
    $ui.Progresso.Visibility = 'Collapsed'
    $ui.TxtStatus.Text = if ($falhas.Count) { "Diagnóstico concluído, mas não consegui ler: $($falhas -join ' / ') (detalhes em log.txt)" } else { 'Diagnóstico concluído. Nada foi alterado no PC.' }
    $ui.BtnMapa.Visibility = $(if ($script:Info.MapaOk -or -not $script:Info.Cs2Root) { 'Collapsed' } else { 'Visible' })
    $ui.BtnPresentMon.Visibility = $(if ($script:Info.PresentMon) { 'Collapsed' } else { 'Visible' })
    $ui.PainelAcoes.Visibility = 'Visible'
    $ui.BtnExecutar.Content = 'Executar de novo'
    $ui.BtnExecutar.IsEnabled = $true; $ui.BtnPular.IsEnabled = $true
    $script:Pontos[1].Fill = Brush $Cores.ok
    Log "Diagnostico concluido. Achados: $($script:Achados.Count). Falhas: $($falhas.Count)"
})

$ui.BtnPular.Add_Click({
    if (Ask "Pular o diagnóstico?`n`nAs próximas etapas usam essas informações (ex.: Hz do monitor e placa de vídeo). Dá para voltar aqui depois.") {
        $script:Pontos[1].Fill = Brush $Cores.aviso
        $ui.ListaEtapas.SelectedIndex = 1
    }
})

$ui.BtnAvancar.Add_Click({ $ui.ListaEtapas.SelectedIndex = 1 })

$ui.BtnCopiar.Add_Click({
    [System.Windows.Clipboard]::SetText((Get-DiagText))
    $ui.TxtStatus.Text = 'Resultado copiado. Cole onde quiser com Ctrl+V.'
})

$ui.BtnClaude.Add_Click({ Send-ToClaude (Get-ClaudePrompt) })

$ui.BtnPasta.Add_Click({ Open-AsUser $ResultDir })

$ui.BtnMapa.Add_Click({
    Say "Vou abrir a página do mapa ""CS2 FPS Benchmark"" na Oficina da Steam.`n`nClique em ""Inscrever-se"" e espere a Steam baixar (é pequeno). Depois clique em ""Executar de novo"" aqui para conferir."
    Open-AsUser "steam://url/CommunityFilePage/$BenchMapId"
})

function Install-PresentMon($status) {
    # devolve o caminho do PresentMon (ou $null). So baixa depois de o usuario confirmar.
    $existente = Get-ChildItem $ToolsDir -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($existente) { return $existente.FullName }
    # versoes antigas guardavam na pasta do app: reaproveita
    $antigo = Get-ChildItem (Join-Path $PSScriptRoot 'ferramentas') -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($antigo) { New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null; Copy-Item $antigo.FullName $ToolsDir -Force; return (Join-Path $ToolsDir $antigo.Name) }
    try {
        $status.Text = 'Consultando a versão mais recente no GitHub oficial da Intel...'; Pump
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/GameTechDev/PresentMon/releases/latest' -Headers @{ 'User-Agent' = 'BoostPerformanceCS2' } -UseBasicParsing
        $asset = $rel.assets | Where-Object { $_.name -match '^PresentMon-[\d\.]+-x64\.exe$' } | Select-Object -First 1
        if (-not $asset) {
            Say 'Não achei o arquivo certo na página oficial. Vou abrir a página para você baixar o "PresentMon-x.x.x-x64.exe" e colocar na pasta "ferramentas" do Boost Performance CS2.' 'Warning'
            New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
            Open-AsUser 'https://github.com/GameTechDev/PresentMon/releases'
            Open-AsUser $ToolsDir
            return $null
        }
        $mb = '{0:N1}' -f ($asset.size / 1MB)
        $ok = Ask ("Posso baixar o medidor de FPS?`n`n" +
                   "Programa: PresentMon (gratuito, feito pela Intel)`n" +
                   "Origem: github.com/GameTechDev/PresentMon (oficial)`n" +
                   "Arquivo: $($asset.name)  ($mb MB)`n" +
                   "Destino: $ToolsDir`n`n" +
                   "Ele só lê o tempo de cada quadro pelo Windows. Não mexe no CS2 (seguro para VAC e FACEIT).") 'Baixar medidor de FPS'
        if (-not $ok) { $status.Text = 'Download cancelado.'; return $null }

        New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
        $dest = Join-Path $ToolsDir $asset.name
        $status.Text = "Baixando $($asset.name) ($mb MB)..."; Pump
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'BoostPerformanceCS2')
        $wc.DownloadFile($asset.browser_download_url, $dest)
        Unblock-File $dest -ErrorAction SilentlyContinue

        if ((Get-Item $dest).Length -ne $asset.size) { Remove-Item $dest -Force; throw 'O arquivo baixado veio com tamanho diferente do original. Apaguei por segurança.' }
        $sig = Get-AuthenticodeSignature $dest
        if ($sig.Status -eq 'Valid') {
            $quem = ($sig.SignerCertificate.Subject -split ',')[0] -replace '^CN=', ''
            $status.Text = "Medidor de FPS pronto. Assinatura digital válida: $quem."
        } elseif ($sig.Status -eq 'NotSigned') {
            $status.Text = 'Medidor de FPS pronto (veio do GitHub oficial, mas sem assinatura digital).'
        } else {
            Remove-Item $dest -Force
            throw "A assinatura digital do arquivo não confere ($($sig.Status)). Apaguei por segurança."
        }
        $script:Info.PresentMon = $dest
        $ui.BtnPresentMon.Visibility = 'Collapsed'
        Log "PresentMon baixado: $dest ($($sig.Status))"
        return $dest
    } catch {
        Log "ERRO PresentMon: $($_.Exception.Message)"
        $status.Text = 'Não deu para baixar o medidor de FPS.'
        Say "Não deu para baixar o medidor de FPS:`n$($_.Exception.Message)`n`nConfira a internet e tente de novo." 'Warning'
        return $null
    }
}
$ui.BtnPresentMon.Add_Click({ [void](Install-PresentMon $ui.TxtStatus) })

# =====================================================================
#  ETAPAS 2 e 8 - BENCHMARK (mapa "CS2 FPS BENCHMARK" da Oficina)
#  - O mapa comeca o teste sozinho ao carregar e, no fim, escreve no
#    console: "[VProf] FPS: Avg=..., P1=..." (lido do console.log via -condebug).
#  - O PresentMon (Intel) grava o tempo de cada quadro do cs2.exe.
#  - O app usa so os ~115 s do teste (antes do resultado aparecer).
# =====================================================================
$script:BenchModo = 'antes'        # antes | depois | intermediario
$script:BenchCancelar = $false
$script:BenchTerminou = $false
$DuracaoBench = 115                 # segundos medidos pelo mapa

function Get-BenchArq($modo) { return (Join-Path $ResultDir "bench-$modo.json") }
function Get-Bench($modo) { return (Get-JsonArq "bench-$modo.json") }

function Get-Percentil($ordenado, $p) {
    if (-not $ordenado.Count) { return $null }
    $i = [math]::Min($ordenado.Count - 1, [math]::Max(0, [int][math]::Ceiling($p * $ordenado.Count) - 1))
    return $ordenado[$i]
}

function Read-PresentMonCsv($csv, $janelaFimSeg, $segAteFechar) {
    # $janelaFimSeg: segundos entre o inicio do PresentMon e o fim do teste (relogio do PC)
    # $segAteFechar: segundos entre o fim do teste e o CS2 fechar (usado se nao houver CPUStartTime)
    # devolve as metricas dos quadros do cs2 dentro da janela [fim-115s, fim]
    $linhas = [IO.File]::ReadAllLines($csv)
    if ($linhas.Count -lt 3) { throw 'O medidor de FPS não gravou quadros (o CS2 rodou?).' }
    $cab = $linhas[0].Split(',')
    $iApp = [array]::IndexOf($cab, 'Application')
    $iFt = -1; foreach ($n in 'FrameTime', 'MsBetweenPresents', 'msBetweenPresents') { $iFt = [array]::IndexOf($cab, $n); if ($iFt -ge 0) { break } }
    $iGpu = -1; foreach ($n in 'GPUBusy', 'msGPUActive', 'MsGPUActive') { $iGpu = [array]::IndexOf($cab, $n); if ($iGpu -ge 0) { break } }
    $iIni = -1; foreach ($n in 'CPUStartTime', 'TimeInSeconds') { $iIni = [array]::IndexOf($cab, $n); if ($iIni -ge 0) { break } }
    $rel = New-Object System.Collections.Generic.List[double]
    if ($iFt -lt 0) { throw "Formato do PresentMon não reconhecido (colunas: $($linhas[0].Substring(0, [math]::Min(120, $linhas[0].Length))))" }
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $ft = New-Object System.Collections.Generic.List[double]
    $gb = New-Object System.Collections.Generic.List[double]
    $t = New-Object System.Collections.Generic.List[double]
    $acum = 0.0
    for ($k = 1; $k -lt $linhas.Count; $k++) {
        $c = $linhas[$k].Split(',')
        if ($c.Count -le $iFt) { continue }
        if ($iApp -ge 0 -and $c[$iApp] -notlike 'cs2*') { continue }
        $v = 0.0
        if (-not [double]::TryParse($c[$iFt], [Globalization.NumberStyles]::Float, $ci, [ref]$v) -or $v -le 0) { continue }
        $acum += $v / 1000.0
        $ft.Add($v); $t.Add($acum)
        $r = [double]::NaN; if ($iIni -ge 0 -and $c.Count -gt $iIni) { [void][double]::TryParse($c[$iIni], [Globalization.NumberStyles]::Float, $ci, [ref]$r) }; $rel.Add($r)
        $g = 0.0
        if ($iGpu -ge 0 -and $c.Count -gt $iGpu -and [double]::TryParse($c[$iGpu], [Globalization.NumberStyles]::Float, $ci, [ref]$g)) { $gb.Add($g) } else { $gb.Add([double]::NaN) }
    }
    if ($ft.Count -lt 100) { throw 'Poucos quadros gravados para calcular o resultado.' }
    # Janela do teste. Antes (v.14) a soma dos tempos de quadro comecava no 1o quadro do CS2, que sai uns
    # 10-40 s depois do PresentMon iniciar: a janela ficava deslocada e pegava o fim do mapa/saida (FPS e 1% low errados).
    $okRel = ($iIni -ge 0) -and -not [double]::IsNaN($rel[0]) -and -not [double]::IsNaN($rel[$rel.Count - 1])
    if ($okRel) {
        $span = $rel[$rel.Count - 1] - $rel[0]
        $div = if ($acum -gt 0 -and $span / $acum -gt 100) { 1000.0 } else { 1.0 }    # ms ou segundos
        for ($k = 0; $k -lt $t.Count; $k++) { $t[$k] = $rel[$k] / $div }
        $fim = $janelaFimSeg; $como = 'relogio do PresentMon'
    } else {
        # sem relogio: alinha pelo fim (o ultimo quadro e o CS2 fechando)
        $fim = $acum - [math]::Max(0, $segAteFechar); $como = 'alinhado pelo fechamento'
    }
    if ($fim -gt $t[$t.Count - 1]) { $fim = $t[$t.Count - 1] }
    $ini = [math]::Max(0, $fim - $DuracaoBench)
    Log ("Benchmark: janela {0:N1}-{1:N1} s ({2}), gravado ate {3:N1} s" -f $ini, $fim, $como, $t[$t.Count - 1])
    $sel = New-Object System.Collections.Generic.List[double]; $selG = New-Object System.Collections.Generic.List[double]
    for ($k = 0; $k -lt $ft.Count; $k++) { if ($t[$k] -ge $ini -and $t[$k] -le $fim) { $sel.Add($ft[$k]); if (-not [double]::IsNaN($gb[$k])) { $selG.Add($gb[$k]) } } }
    if ($sel.Count -lt 100) { throw 'Poucos quadros dentro do período do teste.' }

    $soma = 0.0; foreach ($x in $sel) { $soma += $x }
    $ord = $sel.ToArray(); [array]::Sort($ord); [array]::Reverse($ord)   # do pior (maior) para o melhor
    $n1 = [math]::Max(1, [int]($ord.Count * 0.01)); $n01 = [math]::Max(1, [int]($ord.Count * 0.001))
    $s1 = 0.0; for ($k = 0; $k -lt $n1; $k++) { $s1 += $ord[$k] }
    $s01 = 0.0; for ($k = 0; $k -lt $n01; $k++) { $s01 += $ord[$k] }
    $asc = $sel.ToArray(); [array]::Sort($asc)
    $gpuPct = $null
    if ($selG.Count -gt 50) { $sg = 0.0; foreach ($x in $selG) { $sg += $x }; $gpuPct = [math]::Round(100 * ($sg / $selG.Count) / ($soma / $sel.Count)) }
    return [ordered]@{
        Quadros        = $sel.Count
        Segundos       = [math]::Round($soma / 1000, 1)
        FpsMedio       = [math]::Round($sel.Count / ($soma / 1000), 1)
        Low1           = [math]::Round(1000 / ($s1 / $n1), 1)
        Low01          = [math]::Round(1000 / ($s01 / $n01), 1)
        FrametimeMedio = [math]::Round($soma / $sel.Count, 2)
        FrametimeP99   = [math]::Round((Get-Percentil $asc 0.99), 2)
        GpuOcupadaPct  = $gpuPct     # % do tempo de cada quadro em que a placa de video estava trabalhando
    }
}

function Get-UsoAgora($pidCs2) {
    $cpu = $null; $gpu = $null
    try { $cpu = [int](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime } catch {}
    try {
        $eng = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop |
            Where-Object { $_.Name -like "pid_$($pidCs2)_*engtype_3D" }
        if ($eng) { $gpu = [math]::Min(100, [int](($eng | Measure-Object UtilizationPercentage -Sum).Sum)) }
    } catch {}
    return @{ T = (Get-Date); Cpu = $cpu; Gpu = $gpu }
}

function Get-Atrapalhando {
    # programas que podem atrapalhar a medicao (Windows Update, antivirus fazendo varredura, apps pesados)
    $avisos = @()
    $nomes = @{ 'TiWorker' = 'Windows Update (instalando)'; 'TrustedInstaller' = 'Windows Update (instalando)'; 'MoUsoCoreWorker' = 'Windows Update (baixando)'; 'wuauclt' = 'Windows Update'; 'MsMpEng' = 'Windows Defender (varredura)'; 'MpCmdRun' = 'Windows Defender (varredura)'; 'SearchIndexer' = 'Indexação de arquivos' }
    $a = @{}; foreach ($p in Get-Process -ErrorAction SilentlyContinue) { $a[$p.Id] = $p.CPU }
    Start-Sleep -Milliseconds 1500
    $nucleos = [Environment]::ProcessorCount
    foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
        if (-not $a.ContainsKey($p.Id) -or $null -eq $p.CPU) { continue }
        $pct = (($p.CPU - $a[$p.Id]) / 1.5) * 100 / $nucleos
        if ($pct -ge 8 -and $p.ProcessName -notmatch '^(Idle|System|powershell|dwm|cs2|steam.*)$') {
            $nome = if ($nomes.ContainsKey($p.ProcessName)) { $nomes[$p.ProcessName] } else { $p.ProcessName }
            $avisos += "$nome usando ~$([math]::Round($pct))% do processador"
        }
    }
    return @($avisos | Select-Object -Unique)
}

function Get-FotoConfig {
    # o que estava configurado na hora do teste (para o relatorio separar Windows x graficos)
    $f = [ordered]@{ Quando = (Get-Date).ToString('s') }
    try { if (-not $script:VideoArq) { $script:VideoArq = Find-Cs2Video }; if ($script:VideoArq) { $v = Read-VideoCfg $script:VideoArq; $f.Video = [ordered]@{}; foreach ($k in ($v.Keys | Sort-Object)) { $f.Video[$k] = $v[$k] } } } catch {}
    Load-Estado
    $f.AjustesWindows = @($script:Backups | Where-Object { $_.Etapa -eq 4 } | ForEach-Object { $_.Item } | Select-Object -Unique).Count
    $f.AjustesGraficos = @($script:Backups | Where-Object { $_.Etapa -eq 7 }).Count
    return $f
}

function Get-MapasDoVpk($arq) {
    # Le o "indice" de um pacote .vpk (formato da Valve) e devolve os mapas que estao dentro (maps/<nome>.vpk).
    # O pacote da Oficina se chama <id>.vpk, mas o mapa la dentro tem outro nome: e esse que o map_workshop precisa.
    $mapas = @()
    $fs = $null
    try {
        $fs = [IO.File]::OpenRead($arq)
        $br = New-Object IO.BinaryReader($fs)
        if ($br.ReadUInt32() -ne 0x55AA1234) { return @() }
        $versao = $br.ReadUInt32(); $tamArvore = $br.ReadUInt32()
        if ($versao -eq 2) { [void]$br.ReadBytes(16) }
        $fimArvore = $fs.Position + $tamArvore
        $lerTexto = {
            $sb = New-Object System.Text.StringBuilder
            while ($true) { $b = $br.ReadByte(); if ($b -eq 0) { break }; [void]$sb.Append([char]$b) }
            $sb.ToString()
        }
        while ($fs.Position -lt $fimArvore) {
            $ext = & $lerTexto; if ($ext -eq '') { break }
            while ($true) {
                $caminho = & $lerTexto; if ($caminho -eq '') { break }
                while ($true) {
                    $nome = & $lerTexto; if ($nome -eq '') { break }
                    [void]$br.ReadBytes(4)                       # CRC
                    $pre = $br.ReadUInt16()                      # bytes guardados no indice
                    [void]$br.ReadBytes(12)                      # arquivo, posicao, tamanho, terminador
                    if ($pre -gt 0) { [void]$br.ReadBytes($pre) }
                    if ($ext -eq 'vpk' -and $caminho -match '(^|/)maps$') { $mapas += $nome }
                }
            }
        }
    } catch { Log "Ler vpk ${arq}: $($_.Exception.Message)" }
    finally { if ($fs) { $fs.Close() } }
    return $mapas
}

function Get-MapaBench {
    # Procura o mapa de benchmark na pasta da Oficina e descobre o NOME do mapa dentro do pacote.
    $steam = Find-Steam
    if (-not $steam) { return $null }
    foreach ($lib in (Get-SteamLibraries $steam)) {
        $pasta = Join-Path $lib "steamapps\workshop\content\730\$BenchMapId"
        if (-not (Test-Path $pasta)) { continue }
        $pacotes = @(Get-ChildItem $pasta -Filter '*.vpk' -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -notmatch '_\d{3}$' })
        foreach ($p in $pacotes) {
            $mapas = @(Get-MapasDoVpk $p.FullName)
            Log "Benchmark: pacote $($p.Name) contem mapas: $($mapas -join ', ')"
            if ($mapas.Count) {
                $escolhido = @($mapas | Where-Object { $_ -match 'bench' }) + $mapas | Select-Object -First 1
                return @{ Pasta = $pasta; Nome = $escolhido; Pacote = $p.Name }
            }
        }
        return @{ Pasta = $pasta; Nome = $null; Pacote = (@($pacotes | ForEach-Object Name) -join ', ') }
    }
    return $null
}

function Get-LogsCs2 {
    # arquivos de log que o CS2 pode estar gravando: console.log (-condebug) e o do comando con_logfile
    $pasta = Join-Path $script:Info.Cs2Root 'game\csgo'
    return @(Get-ChildItem $pasta -Filter '*.log' -File -ErrorAction SilentlyContinue)
}

function Get-TamanhoReal($arq) {
    # O tamanho da listagem da pasta fica "congelado" enquanto o CS2 esta escrevendo no arquivo.
    # Abrindo o arquivo, o tamanho e o real.
    try { $fs = [IO.File]::Open($arq, 'Open', 'Read', 'ReadWrite, Delete'); $n = $fs.Length; $fs.Close(); return $n } catch { return 0 }
}

function Get-TamanhosLogs {
    $t = @{}; foreach ($f in (Get-LogsCs2)) { $t[$f.FullName] = Get-TamanhoReal $f.FullName }; return $t
}

function Get-TextoNovoLogs($tamanhosIni) {
    # junta o texto que os logs do CS2 ganharam desde o inicio do teste
    $sb = New-Object System.Text.StringBuilder
    foreach ($f in (Get-LogsCs2)) {
        $ini = if ($tamanhosIni.ContainsKey($f.FullName)) { [long]$tamanhosIni[$f.FullName] } else { 0 }
        try {
            $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite, Delete')
            if ($fs.Length -lt $ini) { $ini = 0; $tamanhosIni[$f.FullName] = 0 }   # o CS2 recriou o arquivo ao abrir
            if ($fs.Length -gt $ini) {
                [void]$fs.Seek($ini, 'Begin')
                [void]$sb.Append((New-Object IO.StreamReader($fs)).ReadToEnd())
            }
            $fs.Close()
        } catch {}
    }
    return $sb.ToString()
}

function Find-ResultadoBench($tamanhosIni) {
    # procura o relatorio do VProf no texto NOVO dos logs:
    #   [VProf] Summary of 85163 frames and 115 1-second intervals. ...
    #   [VProf] FPS: Avg=744.5, P1=307.0
    # So vale se cobrir o teste inteiro (>= 60 intervalos de 1 s): o CS2 tambem imprime um relatorio curto
    # quando a pessoa sai do mapa antes (visto no teste: "2 1-second intervals").
    $txt = Get-TextoNovoLogs $tamanhosIni
    $ci = [Globalization.CultureInfo]::InvariantCulture
    foreach ($m in [regex]::Matches($txt, 'FPS:\s*Av(?:g|erage)\s*=\s*([\d.]+)\s*,\s*P1\s*=\s*([\d.]+)')) {
        $antes = $txt.Substring([math]::Max(0, $m.Index - 600), [math]::Min(600, $m.Index))
        $mi = [regex]::Matches($antes, 'Summary of (\d+) frames and (\d+) 1-second intervals')
        $intervalos = if ($mi.Count) { [int]$mi[$mi.Count - 1].Groups[2].Value } else { 999 }
        $quadrosMapa = if ($mi.Count) { [int]$mi[$mi.Count - 1].Groups[1].Value } else { $null }
        if ($intervalos -lt 60) { if (-not $script:AvisouCurto) { $script:AvisouCurto = $true; Log "Benchmark: relatorio curto ignorado ($intervalos s): $($m.Value)" }; continue }
        return @{ Avg = [double]::Parse($m.Groups[1].Value, $ci); P1 = [double]::Parse($m.Groups[2].Value, $ci); Segundos = $intervalos; Quadros = $quadrosMapa }
    }
    return $null
}

function Send-ComandoConsole($comando, $modo) {
    # traz o CS2 para frente e:
    #   'tecla'       -> aperta Scroll Lock (atalho temporario criado pelo app que abre o mapa; nao depende do console)
    #   'console'     -> tecla do console + Ctrl+V + Enter
    #   'console-esc' -> Esc (fecha o console se estiver aberto sem foco) + tecla do console + Ctrl+V + Enter
    $p = Get-Process cs2 -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    if (-not $p) { Log 'Benchmark: janela do CS2 nao encontrada'; return $false }
    try { [System.Windows.Clipboard]::SetText($comando) } catch {}
    if (-not [Cs2BoostTeclado]::Focar($p.MainWindowHandle)) { Log 'Benchmark: o Windows nao deixou trazer o CS2 para frente'; return $false }
    if ($modo -eq 'tecla') {
        [Cs2BoostTeclado]::PressionarVk(0x91)                       # Scroll Lock
        Start-Sleep -Milliseconds 200
        [Cs2BoostTeclado]::PressionarVk(0x91)                       # de novo, so para devolver a luz do Scroll Lock como estava
    } else {
        if ($modo -eq 'console-esc') { [Cs2BoostTeclado]::PressionarVk(0x1B); Start-Sleep -Milliseconds 500 }
        [Cs2BoostTeclado]::PressionarPosicao(0x29); Start-Sleep -Milliseconds 700
        [Cs2BoostTeclado]::Colar(); Start-Sleep -Milliseconds 300
        [Cs2BoostTeclado]::PressionarVk(0x0D)
    }
    Log "Benchmark: comando enviado ao CS2 (modo: $modo)"
    return $true
}

if (-not ('Cs2BoostVdf' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
public static class Cs2BoostVdf {
    static int LerString(string t, int i, out string s) {
        var sb = new StringBuilder(); i++;
        while (i < t.Length) {
            char c = t[i];
            if (c == '\\' && i + 1 < t.Length) { sb.Append(t[i + 1]); i += 2; continue; }
            if (c == '"') { s = sb.ToString(); return i + 1; }
            sb.Append(c); i++;
        }
        s = sb.ToString(); return i;
    }
    public static int Fechamento(string t, int abre) {
        int d = 0;
        for (int i = abre; i < t.Length; i++) {
            char c = t[i];
            if (c == '"') { string s; i = LerString(t, i, out s) - 1; continue; }
            if (c == '{') d++;
            else if (c == '}') { d--; if (d == 0) return i; }
        }
        return -1;
    }
    // filho direto do bloco que abre em 'abre': {tipo (0 valor, 1 bloco), ini, fim}
    public static int[] Filho(string t, int abre, string chave) {
        int fecha = Fechamento(t, abre); if (fecha < 0) return null;
        int i = abre + 1;
        while (i < fecha) {
            char c = t[i];
            if (c == '"') {
                string k; int j = LerString(t, i, out k);
                int p = j; while (p < fecha && char.IsWhiteSpace(t[p])) p++;
                if (p < fecha && t[p] == '{') { int f = Fechamento(t, p); if (string.Equals(k, chave, StringComparison.OrdinalIgnoreCase)) return new int[] { 1, p, f }; i = f + 1; continue; }
                if (p < fecha && t[p] == '"') { string v; int e = LerString(t, p, out v); if (string.Equals(k, chave, StringComparison.OrdinalIgnoreCase)) return new int[] { 0, p + 1, e - 1 }; i = e; continue; }
                i = p; continue;
            }
            if (c == '/' && i + 1 < fecha && t[i + 1] == '/') { while (i < fecha && t[i] != '\n') i++; continue; }
            i++;
        }
        return null;
    }
}
"@
}

$ContaPrefArq = Join-Path $AppDir 'conta-steam.txt'    # conta escolhida na Etapa 5 (vale para o login automatico do benchmark)
function Get-SteamContaRecente {
    # conta escolhida pelo usuario na Etapa 5; se nao escolheu, a que mais jogou CS2 (detectado sozinho)
    $steam = Find-Steam; if (-not $steam) { return $null }
    $vdf = Join-Path $steam 'config\loginusers.vdf'
    if (-not (Test-Path $vdf)) { return $null }
    $txt = [IO.File]::ReadAllText($vdf)
    $todas = @()
    foreach ($m in [regex]::Matches($txt, '(?s)"(\d{17})"\s*\{(.*?)\}')) {
        $bloco = $m.Groups[2].Value
        $todas += [pscustomobject]@{ Id64 = [UInt64]$m.Groups[1].Value; Nome = [regex]::Match($bloco, '"AccountName"\s*"([^"]+)"').Groups[1].Value
            Apelido = [regex]::Match($bloco, '"PersonaName"\s*"([^"]*)"').Groups[1].Value; Recente = ($bloco -match '"MostRecent"\s*"1"')
            Quando = [int64]("0" + [regex]::Match($bloco, '"Timestamp"\s*"(\d+)"').Groups[1].Value) }
    }
    # horas de CS2 de cada conta (localconfig.vdf > apps > 730 > Playtime, em minutos): a conta principal e a que mais joga
    foreach ($ct in $todas) {
        $min = 0; $ult = 0
        try {
            $lc = Join-Path $steam "userdata\$([UInt64]$ct.Id64 - [UInt64]76561197960265728)\config\localconfig.vdf"
            if (Test-Path $lc) {
                $t = [IO.File]::ReadAllText($lc); $no = $t.IndexOf('{')
                foreach ($k in 'Software', 'Valve', 'Steam', 'apps', '730') { if ($no -lt 0) { break }; $f = [Cs2BoostVdf]::Filho($t, $no, $k); $no = if ($f -and $f[0] -eq 1) { $f[1] } else { -1 } }
                if ($no -ge 0) {
                    $f = [Cs2BoostVdf]::Filho($t, $no, 'Playtime'); if ($f -and $f[0] -eq 0) { $min = [int64]("0" + $t.Substring($f[1], $f[2] - $f[1])) }
                    $f = [Cs2BoostVdf]::Filho($t, $no, 'LastPlayed'); if ($f -and $f[0] -eq 0) { $ult = [int64]("0" + $t.Substring($f[1], $f[2] - $f[1])) }
                }
            }
        } catch {}
        $ct | Add-Member -NotePropertyName MinutosCs2 -NotePropertyValue $min -Force
        $ct | Add-Member -NotePropertyName UltimoCs2 -NotePropertyValue $ult -Force
    }
    $script:ContasSteam = $todas
    $pref = $null; try { if (Test-Path $ContaPrefArq) { $pref = ([IO.File]::ReadAllText($ContaPrefArq)).Trim() } } catch {}
    $c = @($todas | Where-Object { $pref -and "$($_.Id64)" -eq $pref }) + @($todas | Sort-Object MinutosCs2, UltimoCs2 -Descending) | Select-Object -First 1
    if ($c) { $c | Add-Member -NotePropertyName AccountId -NotePropertyValue ([UInt64]$c.Id64 - [UInt64]76561197960265728) -Force; $c | Add-Member -NotePropertyName Arquivo -NotePropertyValue $vdf -Force; $c | Add-Member -NotePropertyName Total -NotePropertyValue $todas.Count -Force }
    return $c
}

function Set-SteamUltimaConta {
    # Com 2+ contas, a Steam fechada abre na tela "escolha a conta" e o benchmark fica parado.
    # v.17 so mudava o AutoLoginUser no Registro e nao bastou: a Steam tambem olha o "AllowAutoLogin" da conta
    # no loginusers.vdf (fica 0 depois de "trocar de conta") e o RememberPassword no Registro.
    try {
        if (Get-Process steam -ErrorAction SilentlyContinue) { return }
        $c = Get-SteamContaRecente
        if (-not $c -or -not $c.Nome) { return }
        $reg = 'HKCU:\Software\Valve\Steam'
        if ((Get-RegValue $reg 'AutoLoginUser') -ne $c.Nome) { Set-ItemProperty $reg 'AutoLoginUser' $c.Nome }
        if ((Get-RegValue $reg 'RememberPassword') -ne 1) { Set-ItemProperty $reg 'RememberPassword' 1 -Type DWord }
        # v.19 nao bastou: a Steam entra sozinha na conta marcada como "MostRecent" no loginusers.vdf.
        # Agora a conta escolhida fica com MostRecent/AllowAutoLogin/RememberPassword = 1 e as outras com MostRecent = 0.
        $txt = [IO.File]::ReadAllText($c.Arquivo); $orig = $txt
        $txt = [regex]::Replace($txt, '(?s)"(\d{17})"(\s*)\{(.*?)\}', {
            param($m)
            $bloco = $m.Groups[3].Value; $eu = ($m.Groups[1].Value -eq "$($c.Id64)")
            $pares = if ($eu) { @{ MostRecent = '1'; AllowAutoLogin = '1'; RememberPassword = '1' } } else { @{ MostRecent = '0' } }
            foreach ($k in $pares.Keys) {
                if ($bloco -match ('"' + $k + '"\s*"\d"')) { $bloco = [regex]::Replace($bloco, '"' + $k + '"(\s*)"\d"', ('"' + $k + '"$1"' + $pares[$k] + '"')) }
                elseif ($eu) { $bloco = $bloco.TrimEnd() + "`n`t`t`"$k`"`t`t`"$($pares[$k])`"`n`t" }
            }
            '"' + $m.Groups[1].Value + '"' + $m.Groups[2].Value + '{' + $bloco + '}'
        })
        if ($txt -ne $orig) {
            $bak = "$($c.Arquivo).boost-original"
            if (-not (Test-Path $bak)) { Copy-Item -LiteralPath $c.Arquivo -Destination $bak -Force }
            [IO.File]::WriteAllText($c.Arquivo, $txt, (New-Object System.Text.UTF8Encoding($false)))
        }
        $conf = [regex]::Match([IO.File]::ReadAllText($c.Arquivo), '(?s)"' + $c.Id64 + '"\s*\{(.*?)\}').Groups[1].Value
        Log "Steam: entra sozinha em $($c.Nome) ($($c.MinutosCs2) min de CS2; $($c.Total) contas). Registro AutoLoginUser=$(Get-RegValue $reg 'AutoLoginUser'); MostRecent=$([regex]::Match($conf, '"MostRecent"\s*"(\d)"').Groups[1].Value) AllowAutoLogin=$([regex]::Match($conf, '"AllowAutoLogin"\s*"(\d)"').Groups[1].Value)"
    } catch { Log "Steam: nao deu para escolher a conta ($($_.Exception.Message))" }
}

function Start-Cs2ComParametros($parametros) {
    Set-SteamUltimaConta
    # O link steam://run/730//... NAO repassa os parametros ao CS2 (visto no teste: o -condebug nao pegou).
    # "steam.exe -applaunch 730 <parametros>" repassa. Para o jogo nao abrir como administrador,
    # o comando vai num .cmd temporario aberto pelo Explorer (que roda como o usuario normal).
    $steamExe = Join-Path (Find-Steam) 'steam.exe'
    $cmd = Join-Path $AppDir 'abrir-cs2.cmd'
    $txt = "@echo off`r`nstart `"`" `"$steamExe`" -applaunch 730 $parametros`r`n"
    [IO.File]::WriteAllText($cmd, $txt, [Text.Encoding]::ASCII)
    Open-AsUser $cmd
    Log "Benchmark: CS2 aberto por steam.exe -applaunch 730 $parametros"
}

function Write-CfgBench($comando) {
    # Atalho temporario: ao abrir pelo app, o CS2 executa boost_bind.cfg (liga o Scroll Lock ao boost_bench.cfg).
    # O boost_bench.cfg desfaz o atalho e abre o mapa. Os dois arquivos sao apagados no fim do teste.
    $pasta = Join-Path $script:Info.Cs2Root 'game\csgo\cfg'
    $bench = "// Criado pelo Boost Performance CS2 (pode apagar). Abre o mapa de benchmark.`r`nunbind scrolllock`r`n" + (($comando -split ';\s*') -join "`r`n") + "`r`n"
    $bind = "// Criado pelo Boost Performance CS2 (pode apagar). Atalho temporario do benchmark.`r`nbind scrolllock `"exec boost_bench`"`r`n"
    [IO.File]::WriteAllText((Join-Path $pasta 'boost_bench.cfg'), $bench, $Utf8SemBom)
    [IO.File]::WriteAllText((Join-Path $pasta 'boost_bind.cfg'), $bind, $Utf8SemBom)
}
function Remove-CfgBench {
    $pasta = Join-Path $script:Info.Cs2Root 'game\csgo\cfg'
    foreach ($n in 'boost_bench.cfg', 'boost_bind.cfg') { Remove-Item (Join-Path $pasta $n) -ErrorAction SilentlyContinue }
}

function Invoke-Benchmark {
    $modo = $script:BenchModo
    $st = $ui.TxtStatusB
    # ---------- pre-requisitos ----------
    if (-not $script:Info.Cs2Root) { [void](Build-Itens7) }   # tambem acha o CS2
    if (-not $script:Info.Cs2Root) { Say 'Não encontrei o CS2. Rode o Diagnóstico (Etapa 1).' 'Warning'; return }
    $steam = Find-Steam
    $mapa = Get-MapaBench
    if (-not $mapa) {
        if (Ask "O mapa de benchmark ainda não está instalado.`n`nVou abrir a página dele na Oficina: clique em ""Inscrever-se"", espere a Steam baixar e depois clique em ""Rodar benchmark"" de novo.`n`nAbrir agora?") { Open-AsUser "steam://url/CommunityFilePage/$BenchMapId" }
        return
    }
    # (o nome do mapa dentro do pacote fica so no log: a abertura usa a sequencia do menu)
    $pm = Install-PresentMon $st
    if (-not $pm) { return }

    $jaAberto = [bool](Get-Process cs2 -ErrorAction SilentlyContinue)
    if ($jaAberto) {
        $linha = ''; try { $linha = "$((Get-CimInstance Win32_Process -Filter "Name='cs2.exe'" | Select-Object -First 1).CommandLine)" } catch {}
        Log "Benchmark: CS2 ja aberto. Linha: $linha"
        if ($linha -notmatch '-condebug') {
            if (Ask "O CS2 já está aberto, mas sem o registro do console (-condebug). Assim eu não consigo abrir o mapa nem ler o resultado sozinho.`n`nPosso FECHAR o CS2 e abrir de novo do jeito certo? (Recomendado)`n`nSim = fecho e abro de novo  ·  Não = sigo com o jogo aberto e você cola o comando e avisa quando terminar." 'CS2 já está aberto') {
                $ui.TxtStatusB.Text = 'Fechando o CS2...'; Pump
                foreach ($pc in @(Get-Process cs2 -ErrorAction SilentlyContinue)) { try { [void]$pc.CloseMainWindow() } catch {} }
                $t = 0; while ((Get-Process cs2 -ErrorAction SilentlyContinue) -and $t -lt 40) { Pump; Start-Sleep -Milliseconds 500; $t++ }
                Get-Process cs2 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                $t = 0; while ((Get-Process cs2 -ErrorAction SilentlyContinue) -and $t -lt 20) { Pump; Start-Sleep -Milliseconds 500; $t++ }
                Start-Sleep -Seconds 2
                $jaAberto = [bool](Get-Process cs2 -ErrorAction SilentlyContinue)
                if ($jaAberto) { Say 'Não consegui fechar o CS2. Feche o jogo e clique em Rodar benchmark de novo.' 'Warning'; return }
                Log 'Benchmark: CS2 fechado para reabrir com -condebug'
            }
        }
    }
    # comando de console com o ID E o nome do mapa (so o ID nao funciona)
    # Sequencia IGUAL a do menu "Mapas da Oficina" (tirada do console do Danilo): o menu carrega o de_dust2 com o
    # pacote do benchmark por cima, e e isso que roda o roteiro do teste (maps/fpsheavenbenchmark.cfg).
    # O "benchmark_mainmap" que existe dentro do pacote abre, mas sem o passeio de camera (tela azul).
    $mapaBase = 'de_dust2'
    $seqMenu = @('sv_skirmish_id 0', 'sv_game_mode_flags 16', 'game_type 3', 'game_mode 0', "mapgroup @workshop/$BenchMapId/$mapaBase", "nextlevel $mapaBase", "map $mapaBase customgamemode=$BenchMapId nomapvalidation=true")
    $cmdConsole = $seqMenu -join '; '
    Log "Benchmark: sequencia do menu: $cmdConsole"
    Log "Benchmark: mapa '$($mapa.Nome)' em $($mapa.Pasta)"

    $st.Text = 'Conferindo se algo está atrapalhando...'; Pump
    $atr = @(Get-Atrapalhando)
    $txtAtr = if ($atr.Count) { "`n`nAtenção, isso pode atrapalhar a medição:`n" + (($atr | ForEach-Object { "• $_" }) -join "`n") + "`nSe puder, espere terminar ou feche antes." } else { '' }
    $nomeModo = @{ antes = 'ANTES'; depois = 'DEPOIS'; intermediario = 'INTERMEDIÁRIO' }[$modo]
    if ($jaAberto) {
        $msg = "Vou rodar o benchmark $nomeModo com o CS2 que já está aberto.`n`n" +
               "1. O app vai trazer o CS2 para frente e digitar sozinho no console:`n   $cmdConsole`n   Não mexa no teclado e no mouse nesse momento.`n" +
               "2. O mapa abre e o teste roda sozinho por uns 2 minutos. Não mexa no mouse nem no teclado.`n" +
               "3. Quando o resultado aparecer no console, o app avisa. Aí é só fechar o CS2.`n`n" +
               "Atenção: o app só lê o resultado sozinho se o CS2 foi aberto com -condebug (o app faz isso quando ele mesmo abre o jogo). Se não avisar, use o botão ""O teste terminou"" quando o resultado aparecer.`n" +
               "Se o console não abrir: Configurações > Jogo > Ativar console do desenvolvedor = Sim.$txtAtr`n`nPode começar?"
    } else {
        $msg = "Vou rodar o benchmark $nomeModo.`n`n" +
               "1. A Steam pode perguntar se aceita abrir o CS2 com parâmetros: clique em OK/Continuar.`n" +
               "2. Quando o CS2 chegar no menu, o app abre o mapa de teste sozinho (aperta o Scroll Lock, que vira um atalho temporário, e, se precisar, digita no console). Não mexa no teclado e no mouse nesse momento.`n" +
               "3. O teste roda sozinho por uns 2 minutos. Não mexa no mouse nem no teclado.`n" +
               "4. Quando o resultado aparecer no console, o app avisa. Aí é só fechar o CS2.`n`n" +
               "Deixe o notebook na tomada e feche navegador, Discord e outros programas.$txtAtr`n`nPode começar?"
    }
    if (-not (Ask $msg "Benchmark $nomeModo")) { return }

    $ui.BtnRodarB.IsEnabled = $false; $ui.BtnTerminouB.Visibility = 'Collapsed'; $ui.BtnCancelarB.Visibility = 'Visible'
    $script:BenchCancelar = $false; $script:BenchTerminou = $false; $script:BenchFechou = $null
    $ui.PainelBench.Children.Clear(); [void]$ui.PainelBench.Children.Add((New-Text 'Teste em andamento... o resultado aparece aqui quando você fechar o CS2.' '#7D8594' 13))
    $pasta = Join-Path $ResultDir 'bench'; New-Item -ItemType Directory -Force -Path $pasta | Out-Null
    $csv = Join-Path $pasta ("{0}-{1:yyyyMMdd-HHmm}.csv" -f $modo, (Get-Date))
    $tamIni = Get-TamanhosLogs
    $proc = $null; $amostras = New-Object System.Collections.ArrayList
    $resultadoMapa = $null; $fimSeg = $null; $avisouSemMapa = $false; $avisouSemLog = $false; $script:AvisouCurto = $false
    try {
        $foto = Get-FotoConfig
        try { [System.Windows.Clipboard]::SetText($cmdConsole) } catch {}
        if (-not $jaAberto) {
            $st.Text = 'Abrindo o CS2 pela Steam...'; Pump
            Write-CfgBench $cmdConsole
            # o mapa vai junto na abertura (antes, o link steam:// descartava os parametros e isso nunca foi testado de verdade)
            # A sequencia vai num .cfg (boost_bench.cfg): na linha de abertura o "customgamemode=..." do comando map
            # se perdia (abriu o de_dust2 normal, com bots). Dentro do .cfg cada linha vai inteira.
            Start-Cs2ComParametros '-condebug +exec boost_bench'
            $script:EnviouSemLog = $false
        }
        $t = 0
        while (-not ($c = Get-Process cs2 -ErrorAction SilentlyContinue | Select-Object -First 1) -and $t -lt 360 -and -not $script:BenchCancelar) {
            Pump; Start-Sleep -Milliseconds 500; $t++
            if ($t -eq 50) { $st.Text = 'O CS2 ainda não abriu. Se a Steam estiver pedindo para escolher a conta (ou o código do Steam Guard), clique na sua conta: eu continuo sozinho depois.' }
        }
        if ($script:BenchCancelar) { throw 'Benchmark cancelado.' }
        if (-not $c) { throw 'O CS2 não abriu em 3 minutos.' }

        # medidor de FPS
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $pm
        $psi.Arguments = "--process_name cs2.exe --output_file `"$csv`" --terminate_on_proc_exit --stop_existing_session"
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $tIni = Get-Date
        $st.Text = "Esperando o teste. Se o CS2 ficar no menu: abra o console (' ou ~), Ctrl+V e Enter (comando já copiado: $cmdConsole). O teste leva uns 2 minutos depois que o mapa abre. Não mexa no PC."
        $ultimaAmostra = Get-Date; $ultimaBusca = Get-Date
        $estadoMapa = 'aguardando'; $tMenu = $null; $tTent = $null; $tMount = $null; $ultimoIMount = -1; $tentativas = 0; $ultimaMapa = Get-Date
        # aberto pelo app: 1o o atalho (Scroll Lock), depois o console. Ja aberto: so o console.
        $modosEnvio = if ($jaAberto) { @('console', 'console-esc') } else { @('tecla', 'console', 'console-esc') }
        $script:EnviouSemLog = $false
        while ((Get-Process -Id $c.Id -ErrorAction SilentlyContinue) -and -not $script:BenchCancelar) {
            Pump; Start-Sleep -Milliseconds 400
            $agora = Get-Date
            if (($agora - $ultimaAmostra).TotalSeconds -ge 2) { [void]$amostras.Add((Get-UsoAgora $c.Id)); $ultimaAmostra = Get-Date }
            if (-not $avisouSemLog -and ($agora - $tIni).TotalSeconds -ge 45) {
                $cresceu = (Get-TextoNovoLogs $tamIni).Length -gt 0
                if (-not $cresceu) { $avisouSemLog = $true; $st.Text = 'Atenção: o CS2 não está gravando o log do console (ele foi aberto sem -condebug), então não vou perceber o fim do teste sozinho. Quando o resultado aparecer no console (depois de uns 2 minutos de teste), clique em "O teste terminou".'; Log ('Benchmark: CS2 sem -condebug (log nao cresce). Logs em game\csgo: ' + ((Get-LogsCs2 | ForEach-Object { "$($_.Name) $(Get-TamanhoReal $_.FullName) bytes, alterado $($_.LastWriteTime.ToString('dd/MM HH:mm:ss'))" }) -join '; ')) }
            }
            # ---- abrir o mapa: espera o menu e digita o comando no console (ate 2 tentativas) ----
            if ($estadoMapa -notin 'ok', 'manual' -and ($agora - $ultimaMapa).TotalSeconds -ge 1) {
                $ultimaMapa = $agora
                $novo = Get-TextoNovoLogs $tamIni
                $temLog = $novo.Length -gt 0
                $iMount = $novo.LastIndexOf("Mounting addon '$BenchMapId'")
                if ($iMount -ge 0 -and $novo.Substring($iMount) -match 'c_game_mode int\( 1 ') { Log 'Benchmark: mapa abriu no modo Competitivo (nao deveria)' }
                $falhou = ($iMount -ge 0) -and ($novo.Substring($iMount) -match 'CLIENT_NO_MAP|Failed to mount world vpk')
                if ($iMount -ge 0 -and -not $falhou) {
                    if ($iMount -ne $ultimoIMount) { $tMount = $agora; $ultimoIMount = $iMount }
                    if (($agora - $tMount).TotalSeconds -ge 8) { $estadoMapa = 'ok'; $st.Text = 'Mapa aberto! O teste está rodando sozinho (uns 2 minutos). Não mexa no PC.' }
                } else {
                    if (-not $tMenu -and ($jaAberto -or $novo -match 'CSGO_GAME_UI_STATE_MAINMENU' -or (-not $temLog -and ($agora - $tIni).TotalSeconds -ge 40))) { $tMenu = $agora }
                    if ($tMenu -and ($agora - $tMenu).TotalSeconds -ge 6 -and (-not $tTent -or ($agora - $tTent).TotalSeconds -ge 12)) {
                        if (-not $temLog -and -not $script:EnviouSemLog) {
                            # sem log nao da para conferir nem para saber se o atalho existe: tenta o console uma vez
                            $script:EnviouSemLog = $true; $tentativas++
                            $st.Text = 'Abrindo o mapa pelo console do CS2... não mexa no teclado e no mouse.'; Pump
                            [void](Send-ComandoConsole $cmdConsole $(if ($jaAberto) { 'console' } else { 'console-esc' }))
                            $tTent = Get-Date
                        } elseif ($tentativas -ge $modosEnvio.Count -or -not $temLog) {
                            $estadoMapa = 'manual'
                            try { [System.Windows.Clipboard]::SetText($cmdConsole) } catch {}
                            $st.Text = $(if ($temLog) { "Não consegui abrir o mapa sozinho." } else { "Mandei o comando, mas sem o log do CS2 não consigo conferir se o mapa abriu." }) + " Se o mapa não abriu: no CS2, abra o console (' ou ~), Ctrl+V e Enter (comando copiado: $cmdConsole), ou Jogar > Mapas da Oficina > CS2 FPS BENCHMARK > Começar. O app continua medindo."
                        } else {
                            $modoEnvio = $modosEnvio[$tentativas]
                            $tentativas++
                            $st.Text = "Abrindo o mapa no CS2 (tentativa $tentativas de $($modosEnvio.Count))... não mexa no teclado e no mouse."; Pump
                            [void](Send-ComandoConsole $cmdConsole $modoEnvio)
                            $tTent = Get-Date
                        }
                    }
                }
            }
            # o botao "O teste terminou" so aparece depois de tempo suficiente para o teste ter rodado
            if (-not $fimSeg -and ($agora - $tIni).TotalSeconds -ge 125 -and $ui.BtnTerminouB.Visibility -ne 'Visible') { $ui.BtnTerminouB.Visibility = 'Visible' }
            if (-not $resultadoMapa -and ($agora - $ultimaBusca).TotalSeconds -ge 1.5) {
                $ultimaBusca = $agora
                $resultadoMapa = Find-ResultadoBench $tamIni
                if ($resultadoMapa) {
                    $fimSeg = ($agora - $tIni).TotalSeconds
                    $ui.BtnTerminouB.Visibility = 'Collapsed'
                    $st.Text = "Teste concluído! Resultado do mapa: média $($resultadoMapa.Avg) FPS, 1% low $($resultadoMapa.P1). Pode FECHAR O CS2 agora: o app calcula o resto."
                    [System.Media.SystemSounds]::Asterisk.Play()
                    try { $win.Activate() | Out-Null } catch {}
                }
            }
            if ($script:BenchTerminou -and -not $fimSeg) {
                $script:BenchTerminou = $false
                if (Ask "Você viu o resultado no console do CS2 (uma linha como ""FPS: Avg=..., P1=..."")?`n`nSe clicar Sim sem o teste ter terminado, o resultado sai errado." 'O teste terminou?') {
                    $fimSeg = (((Get-Date) - $tIni).TotalSeconds) - 3
                    $ui.BtnTerminouB.Visibility = 'Collapsed'
                    $st.Text = 'Certo. Pode FECHAR O CS2 agora: o app calcula o resto.'
                }
            }
        }
        if ($script:BenchCancelar) { throw 'Benchmark cancelado.' }

        $script:BenchFechou = Get-Date
        $st.Text = 'Calculando...'; Pump
        if ($proc -and -not $proc.WaitForExit(15000)) { try { $proc.Kill() } catch {} }
        Start-Sleep -Milliseconds 500
        if (-not $resultadoMapa) { $resultadoMapa = Find-ResultadoBench $tamIni }   # o log pode ter sido gravado so ao fechar
        if (-not $fimSeg -and $resultadoMapa) { throw 'O resultado só foi gravado depois que o jogo fechou, então não deu para saber o momento exato do fim do teste. Rode de novo e espere o aviso do app antes de fechar o CS2.' }
        if (-not $fimSeg) { throw 'O teste não terminou (o resultado não apareceu). O mapa precisa rodar até o fim, uns 2 minutos, antes de fechar o jogo.' }
        if (-not (Test-Path $csv)) { throw 'O medidor de FPS não gravou o arquivo.' }
        if (((Get-Date) - $tIni).TotalSeconds -lt 60) { throw 'O jogo ficou aberto por muito pouco tempo para medir.' }

        $segAteFechar = if ($script:BenchFechou) { ($script:BenchFechou - $tIni.AddSeconds($fimSeg)).TotalSeconds } else { 0 }
        $met = Read-PresentMonCsv $csv ($fimSeg - 1) $segAteFechar
        if ($resultadoMapa.Quadros) { Log "Benchmark: quadros na janela $($met.Quadros) x contados pelo mapa $($resultadoMapa.Quadros)" }
        $tFim = $tIni.AddSeconds($fimSeg); $tJan = $tFim.AddSeconds(-$DuracaoBench)
        $janela = @($amostras | Where-Object { $_.T -ge $tJan -and $_.T -le $tFim })
        $cpu = @($janela | Where-Object { $null -ne $_.Cpu } | ForEach-Object { $_.Cpu }); $gpu = @($janela | Where-Object { $null -ne $_.Gpu } | ForEach-Object { $_.Gpu })
        $met.UsoCpuPct = if ($cpu.Count) { [math]::Round(($cpu | Measure-Object -Average).Average) } else { $null }
        $met.UsoGpuContadorPct = if ($gpu.Count) { [math]::Round(($gpu | Measure-Object -Average).Average) } else { $null }
        # O contador do Windows (GPU Engine) mede so uma parte da placa e oscila: dava ~50% com a placa cheia.
        # O "GPU Busy" do PresentMon mede quanto do tempo de cada quadro a placa trabalhou: e o numero confiavel.
        $met.UsoGpuPct = if ($null -ne $met.GpuOcupadaPct) { [math]::Min(100, $met.GpuOcupadaPct) } else { $met.UsoGpuContadorPct }
        $met.Gargalo = if ($null -ne $met.UsoGpuPct) { if ($met.UsoGpuPct -ge 85) { 'gpu' } else { 'cpu' } } else { $null }
        $res = [ordered]@{ Modo = $modo; Quando = (Get-Date).ToString('s'); Mapa = $resultadoMapa; Metricas = $met; Config = $foto; Csv = $csv; Atrapalhando = $atr; JogoJaAberto = $jaAberto }
        Save-Json $res "bench-$modo.json"
        Log "Benchmark ${modo}: $($res | ConvertTo-Json -Depth 3 -Compress)"
        Show-Bench
        $st.Text = "Benchmark $nomeModo salvo."
        $n = if ($modo -eq 'antes') { 2 } else { 8 }
        $script:Pontos[$n].Fill = Brush $Cores.ok
    } catch {
        Log "Benchmark ${modo}: $($_.Exception.Message)"
        $st.Text = "Não deu: $($_.Exception.Message)"
        if ($proc -and -not $proc.HasExited) { try { $proc.Kill() } catch {} }
    } finally {
        try { Remove-CfgBench } catch {}
        try { if (-not $ui.PainelBench.Children.Count -or $ui.PainelBench.Children[0].Text -like 'Teste em andamento*') { Show-Bench } } catch {}
        $ui.BtnRodarB.IsEnabled = $true; $ui.BtnTerminouB.Visibility = 'Collapsed'; $ui.BtnCancelarB.Visibility = 'Collapsed'
    }
}

# ---------- exibicao ----------
function Get-TextoGargalo($m) {
    if (-not $m) { return '—' }
    $base = switch ($m.Gargalo) { 'gpu' { 'Placa de vídeo' } 'cpu' { 'Processador/memória' } default { 'Não deu para saber' } }
    if ($null -ne $m.GpuOcupadaPct) { $base += " (vídeo ocupado $($m.GpuOcupadaPct)% do tempo)" }
    return $base
}

function Show-Bench {
    $p = $ui.PainelBench; $p.Children.Clear()
    $a = Get-Bench 'antes'; $i = Get-Bench 'intermediario'; $d = Get-Bench 'depois'
    $cols = @(); foreach ($par in @(@('Antes', $a), @('Intermediário', $i), @('Depois', $d))) { if ($par[1]) { $cols += , $par } }
    if (-not $cols.Count) { [void]$p.Children.Add((New-Text 'Nenhum benchmark rodado ainda.' '#7D8594' 13)); return }

    $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.BorderBrush = Brush '#F5A524'; $card.BorderThickness = '1'
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text 'Resultado do benchmark' '#F5A524' 16 'SemiBold'))
    $g = New-Object System.Windows.Controls.Grid; $g.Margin = '0,8,0,0'
    $nCols = 1 + $cols.Count + $(if ($a -and $d) { 1 } else { 0 })
    for ($k = 0; $k -lt $nCols; $k++) { $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = $(if ($k -eq 0) { '2*' } else { '1.2*' }); [void]$g.ColumnDefinitions.Add($cd) }
    $med = @(
        @('FPS médio', 'FpsMedio', '', 1),
        @('1% low (os piores momentos)', 'Low1', '', 1),
        @('0,1% low (travadinhas)', 'Low01', '', 1),
        @('Tempo médio por quadro', 'FrametimeMedio', ' ms', -1),
        @('Tempo por quadro (99%)', 'FrametimeP99', ' ms', -1),
        @('Uso do processador', 'UsoCpuPct', '%', 0),
        @('Uso da placa de vídeo', 'UsoGpuPct', '%', 0)
    )
    $linhas = @(, (@('Medida') + @($cols | ForEach-Object { "$($_[0]) ($(Format-Data $_[1].Quando 'dd/MM'))" }) + $(if ($a -and $d) { @('Ganho') } else { @() })))
    foreach ($m in $med) {
        $l = @($m[0]); foreach ($c in $cols) { $l += (Fmt $c[1].Metricas.($m[1]) $m[2]) }
        if ($a -and $d) {
            $va = $a.Metricas.($m[1]); $vd = $d.Metricas.($m[1])
            if ($null -ne $va -and $null -ne $vd -and [double]$va -ne 0 -and $m[3] -ne 0) {
                $pct = [math]::Round(100 * ([double]$vd - [double]$va) / [double]$va, 1)
                $melhor = ($m[3] -gt 0 -and $pct -gt 0) -or ($m[3] -lt 0 -and $pct -lt 0)
                $l += @{ T = $(if ($pct -gt 0) { "+$pct%" } else { "$pct%" }); C = $(if ([math]::Abs($pct) -lt 2) { '#9AA3B2' } elseif ($melhor) { $Cores.ok } else { $Cores.ruim }) }
            } else { $l += '' }
        }
        $linhas += , $l
    }
    $lg = @('Gargalo provável'); foreach ($c in $cols) { $lg += (Get-TextoGargalo $c[1].Metricas) }; if ($a -and $d) { $lg += '' }; $linhas += , $lg
    $lm = @('Resultado do próprio mapa (média / 1%)'); foreach ($c in $cols) { $lm += $(if ($c[1].Mapa) { "$($c[1].Mapa.Avg) / $($c[1].Mapa.P1)" } else { '—' }) }; if ($a -and $d) { $lm += '' }; $linhas += , $lm

    for ($r = 0; $r -lt $linhas.Count; $r++) {
        $rd = New-Object System.Windows.Controls.RowDefinition; $rd.Height = 'Auto'; [void]$g.RowDefinitions.Add($rd)
        for ($c = 0; $c -lt $linhas[$r].Count; $c++) {
            $cel = $linhas[$r][$c]
            $txt = if ($cel -is [hashtable]) { $cel.T } else { "$cel" }
            $cor = if ($cel -is [hashtable]) { $cel.C } elseif ($r -eq 0) { '#7D8594' } elseif ($c -eq 0) { '#AEB5C1' } else { '#E6E8EE' }
            $tb = New-Text $txt $cor 13 $(if ($r -eq 0 -or $cel -is [hashtable]) { 'SemiBold' } else { 'Normal' }); $tb.Margin = '0,3,12,3'
            [System.Windows.Controls.Grid]::SetRow($tb, $r); [System.Windows.Controls.Grid]::SetColumn($tb, $c); [void]$g.Children.Add($tb)
        }
    }
    [void]$sp.Children.Add($g)
    $obs = '1% low e 0,1% low mostram as quedas: são eles que você sente como "travada". Diferenças de até 2-3% entre dois testes são variação normal.'
    if ($a -and $d) {
        $graf = ($a.Config.Video | ConvertTo-Json -Compress) -ne ($d.Config.Video | ConvertTo-Json -Compress)
        $obs += if ($graf) { ' Entre o ANTES e o DEPOIS os gráficos do CS2 mudaram: o ganho junta Windows + gráficos. Para separar, rode um INTERMEDIÁRIO (depois da Etapa 4, antes da 7) numa próxima vez.' } else { ' Os gráficos do CS2 eram os mesmos nos dois testes: a diferença veio dos ajustes do Windows/rede.' }
    }
    $o = New-Text $obs '#7D8594' 12; $o.Margin = '0,8,0,0'; [void]$sp.Children.Add($o)
    $card.Child = $sp; [void]$p.Children.Add($card)
}

function Get-BenchTexto {
    $sb = New-Object System.Text.StringBuilder
    foreach ($modo in 'antes', 'intermediario', 'depois') {
        $b = Get-Bench $modo; if (-not $b) { continue }
        $m = $b.Metricas
        [void]$sb.AppendLine("Benchmark $($modo.ToUpper()) ($(Format-Data $b.Quando)): FPS médio $($m.FpsMedio), 1% low $($m.Low1), 0,1% low $($m.Low01), frametime médio $($m.FrametimeMedio) ms (99%: $($m.FrametimeP99) ms), CPU $(Fmt $m.UsoCpuPct '%'), GPU $(Fmt $m.UsoGpuPct '%'), vídeo ocupado $(Fmt $m.GpuOcupadaPct '%') do tempo do quadro, gargalo provável: $(Get-TextoGargalo $m). Mapa: $(if ($b.Mapa) { "Avg $($b.Mapa.Avg) / P1 $($b.Mapa.P1)" } else { '—' }). Ajustes do Windows ativos: $($b.Config.AjustesWindows); ajustes de gráficos: $($b.Config.AjustesGraficos).")
    }
    return $sb.ToString()
}

function Set-ModoBench($n) {
    $script:BenchModo = if ($n -eq 2) { 'antes' } elseif ($ui.RbIntermediario.IsChecked) { 'intermediario' } else { 'depois' }
    $ui.TxtBenchNum.Text = "ETAPA $n DE 9"
    $ui.TxtBenchTitulo.Text = if ($n -eq 2) { 'Benchmark "antes"' } else { 'Benchmark "depois"' }
    $ui.PainelModo8.Visibility = $(if ($n -eq 8) { 'Visible' } else { 'Collapsed' })
    $ui.BtnClaudeB.Visibility = $(if ($n -eq 8) { 'Visible' } else { 'Collapsed' })
    $ui.BtnAvancarB.Content = if ($n -eq 2) { 'Avançar para a Etapa 3  →' } else { 'Avançar para a Etapa 9  →' }
    $script:BenchEtapa = $n
    Show-Bench
}

# =====================================================================
#  TESTE DE REDE (antes / depois) - usado na Etapa 4
#  Mede o trecho PC -> roteador (o que os ajustes da placa mudam),
#  PC -> internet e a internet com a rede ocupada (bufferbloat).
# =====================================================================
$AlvoInternet = '1.1.1.1'
$UrlCarga     = 'https://speed.cloudflare.com/__down?bytes=250000000'   # download de teste, descartado (nada e salvo)

function Save-Json($obj, $nome) {
    try { $obj | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $ResultDir $nome) -Encoding UTF8 } catch { Log "Save-Json ${nome}: $($_.Exception.Message)" }
}

function Get-Gateway {
    try {
        $r = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
             Sort-Object { $_.RouteMetric + $_.InterfaceMetric } | Select-Object -First 1
        if ($r) { return "$($r.NextHop)" }
    } catch {}
    return $null
}

function Get-Estatistica($rtts, $enviados, $perdidos) {
    if ($rtts.Count -eq 0) {
        return [ordered]@{ Enviados = $enviados; Perda = $(if ($enviados) { 100 } else { $null }); Media = $null; Jitter = $null; Pior = $null }
    }
    $media = ($rtts | Measure-Object -Average).Average
    $soma = 0.0
    for ($i = 1; $i -lt $rtts.Count; $i++) { $soma += [math]::Abs($rtts[$i] - $rtts[$i - 1]) }
    $jit = if ($rtts.Count -gt 1) { $soma / ($rtts.Count - 1) } else { 0 }
    return [ordered]@{
        Enviados = $enviados
        Perda    = [math]::Round(100.0 * $perdidos / [math]::Max($enviados, 1), 1)
        Media    = [math]::Round($media, 1)
        Jitter   = [math]::Round($jit, 1)
        Pior     = ($rtts | Measure-Object -Maximum).Maximum
    }
}

function Measure-Ping($alvo, $qtd, $intervaloMs, $enquanto = $null) {
    $p = New-Object System.Net.NetworkInformation.Ping
    $rtts = New-Object System.Collections.Generic.List[double]
    $enviados = 0; $perdidos = 0
    for ($i = 0; $i -lt $qtd; $i++) {
        if ($enquanto -and -not (& $enquanto)) { break }
        $enviados++
        try {
            $r = $p.Send($alvo, 1000)
            if ($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $rtts.Add([double]$r.RoundtripTime) } else { $perdidos++ }
        } catch { $perdidos++ }
        Pump
        Start-Sleep -Milliseconds $intervaloMs
    }
    $p.Dispose()
    return (Get-Estatistica $rtts $enviados $perdidos)
}

function Measure-Carga($alvo) {
    # curl.exe ja vem no Windows 10 (1803+) e 11. O download vai para NUL: nada fica salvo.
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (-not (Test-Path $curl)) { return $null }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $curl
    $psi.Arguments = "-s -o NUL --max-time 15 -w %{size_download} `"$UrlCarga`""
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    Start-Sleep -Milliseconds 1500    # deixa o download "encher" a conexao
    $est = Measure-Ping $alvo 70 100 { -not $proc.HasExited }
    if (-not $proc.HasExited) { try { $proc.Kill() } catch {} }
    [void]$proc.WaitForExit(3000)
    $mb = $null
    try { $bytes = [double]($proc.StandardOutput.ReadToEnd().Trim()); if ($bytes -gt 0) { $mb = [math]::Round($bytes / 1MB) } } catch {}
    $est.MBBaixados = $mb
    if ($est.Enviados -lt 10) { $est.Valido = $false } else { $est.Valido = $true }
    return $est
}

function Wait-Rede {
    $p = New-Object System.Net.NetworkInformation.Ping
    for ($i = 0; $i -lt 45; $i++) {
        try { if ($p.Send($AlvoInternet, 1000).Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $p.Dispose(); Start-Sleep -Seconds 3; return $true } } catch {}
        Pump; Start-Sleep -Milliseconds 700
    }
    $p.Dispose()
    return $false
}

function Test-Rede($titulo, $carga) {
    $gw = Get-Gateway
    $res = [ordered]@{ Quando = (Get-Date).ToString('s'); Gateway = $gw; Roteador = $null; Internet = $null; Carga = $null }
    if ($gw) { $ui.TxtStatus4.Text = "${titulo}: medindo até o roteador ($gw)... (100 pings)"; Pump; $res.Roteador = Measure-Ping $gw 100 100 }
    $ui.TxtStatus4.Text = "${titulo}: medindo até a internet ($AlvoInternet)... (100 pings)"; Pump
    $res.Internet = Measure-Ping $AlvoInternet 100 100
    if ($carga) {
        $ui.TxtStatus4.Text = "${titulo}: medindo com a rede ocupada (download de teste por até 15 s)..."; Pump
        $res.Carga = Measure-Carga $AlvoInternet
    }
    Log ("Teste de rede '$titulo': " + ($res | ConvertTo-Json -Depth 4 -Compress))
    return $res
}

# ---------- exibicao ----------
function Format-Val($v, $suf) { if ($null -eq $v) { return '—' } ; return "$v$suf" }

function Get-Bufferbloat($teste) {
    if (-not $teste -or -not $teste.Carga -or -not $teste.Carga.Valido -or $null -eq $teste.Carga.Media -or $null -eq $teste.Internet.Media) { return $null }
    return [math]::Round([double]$teste.Carga.Media - [double]$teste.Internet.Media, 1)
}
function Get-NotaBufferbloat($v) {
    if ($null -eq $v) { return '' }
    if ($v -le 5) { return ' (ótimo)' } elseif ($v -le 30) { return ' (bom)' } elseif ($v -le 60) { return ' (regular)' } else { return ' (ruim)' }
}

function Show-TesteRede($a, $d, $tituloA, $tituloD) {
    # Linhas: rotulo, valor antes, valor depois, sufixo, limite para considerar diferenca
    $linhas = @()
    foreach ($seg in @(@('Roteador', 'Até o roteador'), @('Internet', 'Até a internet'))) {
        $sa = $a.($seg[0]); $sd = if ($d) { $d.($seg[0]) } else { $null }
        if (-not $sa -and -not $sd) { continue }
        $linhas += , @("$($seg[1]): ping médio", $sa.Media, $sd.Media, ' ms', 1)
        $linhas += , @("$($seg[1]): jitter (variação)", $sa.Jitter, $sd.Jitter, ' ms', 1)
        $linhas += , @("$($seg[1]): pior ping", $sa.Pior, $sd.Pior, ' ms', 3)
        $linhas += , @("$($seg[1]): perda de pacotes", $sa.Perda, $sd.Perda, ' %', 0.5)
    }
    $ba = Get-Bufferbloat $a; $bd = Get-Bufferbloat $d
    if ($null -ne $ba -or $null -ne $bd) {
        $linhas += , @('Rede ocupada: aumento do ping (bufferbloat)', $ba, $bd, ' ms', 3)
        $linhas += , @('Rede ocupada: perda de pacotes', $(if ($a.Carga) { $a.Carga.Perda } else { $null }), $(if ($d -and $d.Carga) { $d.Carga.Perda } else { $null }), ' %', 0.5)
    }

    $card = New-Object System.Windows.Controls.Border
    $card.Style = $win.FindResource('Card'); $card.BorderBrush = Brush '#58A6FF'; $card.BorderThickness = '1'
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text $(if ($d) { 'Teste de rede: antes e depois' } else { 'Teste de rede' }) '#58A6FF' 16 'SemiBold'))

    $g = New-Object System.Windows.Controls.Grid; $g.Margin = '0,8,0,0'
    $larg = if ($d) { @('2.4*', '1*', '1*', '1*') } else { @('2.4*', '1*') }
    foreach ($w in $larg) { $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = $w; [void]$g.ColumnDefinitions.Add($cd) }
    $cab = if ($d) { @('Medida', $tituloA, $tituloD, 'Diferença') } else { @('Medida', $tituloA) }

    $melhorou = 0; $piorou = 0
    $todas = @(, $cab) + $linhas
    for ($r = 0; $r -lt $todas.Count; $r++) {
        $rd = New-Object System.Windows.Controls.RowDefinition; $rd.Height = 'Auto'; [void]$g.RowDefinitions.Add($rd)
        $l = $todas[$r]
        if ($r -eq 0) { $cels = $l; $corLin = @('#7D8594') * $l.Count }
        else {
            $va = $l[1]; $vd = $l[2]; $suf = $l[3]; $lim = $l[4]
            $txtA = Format-Val $va $suf
            if ($l[0] -like '*bufferbloat*') { $txtA += Get-NotaBufferbloat $va }
            $cels = @($l[0], $txtA); $corLin = @('#AEB5C1', '#AEB5C1')
            if ($d) {
                $txtD = Format-Val $vd $suf
                if ($l[0] -like '*bufferbloat*') { $txtD += Get-NotaBufferbloat $vd }
                $dif = '—'; $corDif = '#7D8594'
                if ($null -ne $va -and $null -ne $vd) {
                    $delta = [math]::Round([double]$vd - [double]$va, 1)
                    if ([math]::Abs($delta) -lt $lim) { $dif = 'igual' }
                    elseif ($delta -lt 0) { $dif = "$delta$suf  melhor"; $corDif = $Cores.ok; $melhorou++ }
                    else { $dif = "+$delta$suf  pior"; $corDif = $Cores.ruim; $piorou++ }
                }
                $cels += @($txtD, $dif); $corLin += @('#E6E8EE', $corDif)
            }
        }
        for ($c = 0; $c -lt $cels.Count; $c++) {
            $tb = New-Text "$($cels[$c])" $corLin[$c] 13 $(if ($r -eq 0) { 'SemiBold' } else { 'Normal' }); $tb.Margin = '0,3,12,3'
            [System.Windows.Controls.Grid]::SetRow($tb, $r); [System.Windows.Controls.Grid]::SetColumn($tb, $c)
            [void]$g.Children.Add($tb)
        }
    }
    [void]$sp.Children.Add($g)

    if ($d) {
        $veredito = if ($melhorou -gt $piorou) { @("Melhorou em $melhorou medida(s).", $Cores.ok) }
                    elseif ($piorou -gt $melhorou) { @("Piorou em $piorou medida(s). Rode ""Testar rede agora"" mais uma vez para confirmar; se continuar pior, use ""Desfazer etapa 4"".", $Cores.ruim) }
                    else { @('Sem mudança perceptível. É o normal numa conexão que já estava boa: os ajustes ajudam mais quem tem perda de pacotes, jitter alto ou ping instável.', '#AEB5C1') }
        $v = New-Text $veredito[0] $veredito[1] 14 'SemiBold'; $v.Margin = '0,10,0,0'; [void]$sp.Children.Add($v)
    }
    $obs = 'Os servidores do CS2 (rede da Valve) não respondem a ping comum, então o teste mede o seu lado da conexão. Pequenas variações entre testes são normais.'
    if (($a.Carga -and $a.Carga.MBBaixados) -or ($d -and $d.Carga -and $d.Carga.MBBaixados)) {
        $mbA = if ($a.Carga) { $a.Carga.MBBaixados } else { $null }; $mbD = if ($d -and $d.Carga) { $d.Carga.MBBaixados } else { $null }
        $obs += " Download de teste: $(Format-Val $mbA ' MB')" + $(if ($d) { " / $(Format-Val $mbD ' MB')" } else { '' }) + ' (nada foi salvo).'
    }
    if (($a.Carga -and -not $a.Carga.Valido) -or ($d -and $d.Carga -and -not $d.Carga.Valido)) { $obs += ' O teste com a rede ocupada não conseguiu rodar direito (download não iniciou).' }
    $o = New-Text $obs '#7D8594' 12; $o.Margin = '0,8,0,0'; [void]$sp.Children.Add($o)

    $card.Child = $sp
    $ui.PainelItens4.Children.Insert(0, $card)
    $ui.ScrollItens4.ScrollToTop()
}

function Invoke-TesteRede4 {
    Set-Botoes4 $false; $ui.BtnTesteRede4.IsEnabled = $false
    try {
        $antes = $null; $f = Join-Path $ResultDir 'rede-antes.json'
        if (Test-Path $f) { try { $antes = Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
        $agora = Test-Rede 'Teste de rede' ([bool]$ui.ChkCarga4.IsChecked)
        Save-Json $agora "rede-$(Get-Date -Format 'yyyyMMdd-HHmm').json"
        if ($antes) {
            $quando = 'antes'
            $quando = Format-Data $antes.Quando
            Show-TesteRede $antes $agora "Antes ($quando)" 'Agora'
        } else {
            Show-TesteRede $agora $null 'Agora' $null
        }
        $ui.TxtStatus4.Text = 'Teste de rede concluído. O resultado está no topo da lista.'
    } catch {
        Log "Teste de rede: $($_.Exception.Message)"
        $ui.TxtStatus4.Text = "Não deu para testar a rede: $($_.Exception.Message)"
    }
    Set-Botoes4 $true; $ui.BtnTesteRede4.IsEnabled = $true
}

# =====================================================================
#  ETAPA 9 - RELATORIO (pagina HTML offline, abre no navegador)
# =====================================================================
function Get-JsonArq($nome) {
    $f = Join-Path $ResultDir $nome
    if (Test-Path $f) { try { return (Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { Log "Ler ${nome}: $($_.Exception.Message)" } }
    return $null
}
function Esc($s) { return [System.Net.WebUtility]::HtmlEncode("$s") }
function Fmt($v, $suf = '') { if ($null -eq $v) { return '—' } ; return "$v$suf" }

$NomesItens = @{
    'energia' = 'Plano de energia: Alto desempenho'; 'gamemode' = 'Modo de Jogo ligado'; 'gamedvr' = 'Gravação em segundo plano da Game Bar desligada'
    'hags' = 'Agendamento de GPU por hardware'; 'janela' = 'Otimizações para jogos em janela'; 'gpu' = 'CS2 na placa de vídeo dedicada'
    'efeitos' = 'Efeitos visuais leves'; 'segundoplano' = 'Apps da Store sem segundo plano'; 'update' = 'Windows Update pausado'
    'video' = 'Arquivo de vídeo do CS2'; 'autoexec' = 'Autoexec do app'
}
function Get-NomeItem($id) {
    if ($NomesItens.ContainsKey($id)) { return $NomesItens[$id] }
    if ($id -like 'monitor-*') { return "Hz máximo do monitor ($($id.Substring(8)))" }
    if ($id -like 'rede-energia-*') { return 'Economia de energia da placa de rede' }
    if ($id -like 'rede-irq-*') { return 'Moderação de interrupção' }
    if ($id -like 'rede-fluxo-*') { return 'Controle de fluxo' }
    if ($id -like 'rede-buffers-*') { return 'Buffers da placa de rede' }
    if ($id -like 'rede-rss-*') { return 'RSS da placa de rede' }
    if ($id -like 'rede-desligar-*') { return 'Windows não desliga a placa de rede' }
    if ($id -like 'inicio-*') { return 'Programa na inicialização: ' + (($id -split '-', 4)[3]) }
    return $id
}

function New-SvgComparacao($titulo, $rotulos, $antes, $depois, $suf) {
    $n = $rotulos.Count
    $w = 680; $x0 = 230; $larg = 340; $h = 46 + $n * 58
    $vals = @(@($antes) + @($depois) | Where-Object { $null -ne $_ } | ForEach-Object { [double]$_ })
    $max = if ($vals.Count) { ($vals | Measure-Object -Maximum).Maximum } else { 0 }
    if ($max -le 0) { $max = 1 }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<div class='chart'><h4>$(Esc $titulo)</h4><svg viewBox='0 0 $w $h' role='img' aria-label='$(Esc $titulo)'>")
    for ($i = 0; $i -lt $n; $i++) {
        $y = 14 + $i * 58
        [void]$sb.Append("<text x='0' y='$($y + 22)' class='lbl'>$(Esc $rotulos[$i])</text>")
        $pares = @(@('antes', $antes[$i], 0), @('depois', $depois[$i], 22))
        foreach ($p in $pares) {
            if ($null -eq $p[1]) { if ($p[0] -eq 'depois' -and $null -eq $depois[$i]) { continue } ; [void]$sb.Append("<text x='$x0' y='$($y + $p[2] + 14)' class='val'>—</text>"); continue }
            $bw = [math]::Max(2, [math]::Round(([double]$p[1] / $max) * $larg))
            [void]$sb.Append("<rect x='$x0' y='$($y + $p[2])' width='$bw' height='16' rx='3' class='b-$($p[0])'/>")
            [void]$sb.Append("<text x='$($x0 + $bw + 8)' y='$($y + $p[2] + 13)' class='val'>$($p[1])$suf</text>")
        }
    }
    [void]$sb.Append("</svg><div class='legend'><span class='sw b-antes'></span>Antes <span class='sw b-depois'></span>Depois</div></div>")
    return $sb.ToString()
}

function Get-DadosRelatorio {
    $d = [ordered]@{}
    $d.Diag = Get-JsonArq 'diagnostico.json'
    $d.Alteracoes = @(Get-Alteracoes)
    $d.RedeAntes = Get-JsonArq 'rede-antes.json'
    $d.RedeDepois = Get-JsonArq 'rede-depois.json'
    # se houve um "Testar rede agora" mais novo que o rede-depois, usa ele
    $ult = Get-ChildItem $ResultDir -Filter 'rede-2*.json' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($ult) {
        $dep = Join-Path $ResultDir 'rede-depois.json'
        if (-not (Test-Path $dep) -or $ult.LastWriteTime -gt (Get-Item $dep).LastWriteTime) { try { $d.RedeDepois = Get-Content $ult.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
    }
    Load-Estado
    $d.Backups = @($script:Backups)
    return $d
}

function Get-Recomendacoes($diag, $redeDep) {
    # cada uma: Titulo, Situacao, Ganho, Risco, Como
    $rec = @()
    if (-not $diag) { return $rec }
    $mem = $diag.Memoria
    if ($mem) {
        if ($mem.XMP -eq 'provavel_desligado') { $rec += @{ T = 'Ligar o XMP (Intel) / EXPO (AMD) na BIOS'; S = "Memória rodando a $($mem.VelocidadeMTs) MT/s: provavelmente abaixo da velocidade da etiqueta"; G = 'Alto. O CS2 depende muito da velocidade da memória, principalmente no FPS mínimo.'; R = 'Baixo. Se o PC não ligar ou travar, a placa-mãe costuma voltar sozinha; senão, "Load Optimized Defaults" ou limpar a CMOS.'; C = 'BIOS > procure "XMP", "EXPO" ou "DOCP" > Perfil 1 > salvar (F10).' } }
        elseif ($mem.XMP -eq 'verificar') { $rec += @{ T = 'Conferir o XMP/EXPO na BIOS'; S = "Memória a $($mem.VelocidadeMTs) MT/s: pode ser o padrão dela ou o XMP desligado"; G = 'Alto, se estiver desligado.'; R = 'Baixo (como acima).'; C = 'Compare com a velocidade escrita no pente/na nota fiscal.' } }
        if ($mem.Pentes -eq 1) { $rec += @{ T = 'Colocar um segundo pente de memória igual (dual channel)'; S = 'Só 1 pente instalado'; G = 'Alto no FPS mínimo do CS2.'; R = 'Nenhum. Compre igual ao atual (mesma capacidade e velocidade).'; C = 'Encaixe nos slots indicados no manual da placa-mãe (geralmente o 2º e o 4º).' } }
    }
    $gpus = @($diag.Video | Where-Object { -not $_.Integrada })
    foreach ($g in $gpus) {
        if ($g.ResizableBar -eq $true) { continue }
        if ($g.Fabricante -in 'AMD', 'Intel') { $rec += @{ T = 'Ligar o Resizable BAR (Above 4G Decoding + Re-Size BAR)'; S = "$($g.Nome)"; G = $(if ($g.Fabricante -eq 'Intel') { 'Alto: placas Intel Arc dependem dele.' } else { 'Médio (na AMD se chama Smart Access Memory).' }); R = 'Exige BIOS em modo UEFI (CSM desligado). Se o Windows foi instalado em modo Legacy, o PC não liga até religar o CSM.'; C = 'Confira antes no Diagnóstico: "Modo da BIOS" precisa ser UEFI.' } }
        elseif ($g.Fabricante -eq 'NVIDIA') { $rec += @{ T = 'Resizable BAR (opcional)'; S = "$($g.Nome)"; G = 'Pequeno no CS2: a NVIDIA só usa em jogos da lista dela.'; R = 'O mesmo do item acima (precisa de UEFI).'; C = 'Só vale se você já for mexer na BIOS.' } }
    }
    $f = $diag.Faceit
    if ($f -and (-not $f.SecureBoot -or -not $f.TPM2)) { $rec += @{ T = 'Ligar Secure Boot e TPM 2.0 (para jogar na FACEIT)'; S = 'Algum dos dois está desligado'; G = 'Não muda FPS: é exigência da FACEIT.'; R = 'Secure Boot exige disco GPT/UEFI. Em PC Legacy, converter antes (MBR2GPT).'; C = 'BIOS > Security/Boot > Secure Boot e fTPM/PTT.' } }
    foreach ($dk in @($diag.Discos)) { if ($dk.TemCs2 -and $dk.Tipo -like 'HD*') { $rec += @{ T = 'Mover o CS2 para um SSD'; S = 'O CS2 está num HD mecânico'; G = 'Médio: menos engasgos e carregamento bem mais rápido.'; R = 'Nenhum.'; C = 'Steam > CS2 > Gerenciar > Arquivos locais > Mover pasta de instalação.' } } }
    foreach ($r in @($diag.Rede)) {
        if ($r.WiFi) { $rec += @{ T = 'Jogar com cabo de rede'; S = "Conectado pelo Wi-Fi ($($r.Placa))"; G = 'Alto em estabilidade (jitter e perda de pacotes).'; R = 'Nenhum.'; C = 'Cabo Cat5e ou Cat6 direto no roteador.' } }
    }
    $ruim = $false
    if ($redeDep -and $redeDep.Internet) { if ([double]("0" + $redeDep.Internet.Perda) -gt 1 -or [double]("0" + $redeDep.Internet.Jitter) -gt 5) { $ruim = $true } }
    if ($ruim) { $rec += @{ T = 'Placa de rede PCIe 2.5G (só se o problema continuar)'; S = 'O teste de rede ainda mostra perda ou variação alta'; G = 'Médio, para quem está longe do servidor ou com placa muito simples (sugestão do vídeo do Ingenuo).'; R = 'Nenhum; custa pouco.'; C = 'Antes, troque o cabo e teste outra porta do roteador.' } }
    return $rec
}

function New-RelatorioHtml {
    $d = Get-DadosRelatorio
    $dg = $d.Diag
    $agora = Get-Date
    $sb = New-Object System.Text.StringBuilder
    $css = @'
:root{--bg:#0F1115;--card:#1A1E26;--tx:#E6E8EE;--mut:#9AA3B2;--dim:#7D8594;--acc:#F5A524;--ok:#3FB950;--bad:#F85149;--warn:#D29922;--blue:#58A6FF}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--tx);font:15px/1.55 "Segoe UI",system-ui,sans-serif}
.wrap{max-width:980px;margin:0 auto;padding:36px 24px 60px}
h1{font-size:30px;margin:0;color:var(--acc)}h1 span{color:var(--tx)}.sub{color:var(--dim);margin:4px 0 28px}
h2{font-size:19px;margin:34px 0 12px;padding-bottom:6px;border-bottom:1px solid #262C37}h4{margin:0 0 8px;font-size:15px;color:var(--mut);font-weight:600}
.card{background:var(--card);border-radius:10px;padding:16px 20px;margin-bottom:12px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px}
.kpi .l{color:var(--dim);font-size:12px;text-transform:uppercase;letter-spacing:.04em}.kpi .v{font-size:16px;font-weight:600;margin-top:2px}
table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:8px 10px;border-bottom:1px solid #262C37;vertical-align:top}th{color:var(--dim);font-weight:600;font-size:13px}
.tag{display:inline-block;padding:1px 8px;border-radius:4px;font-size:12px;font-weight:600}.alto{background:#3d1d1d;color:#FF8A80}.medio{background:#3a2e12;color:#F5C46B}.baixo{background:#12263d;color:#8CC4FF}
.ok{color:var(--ok)}.bad{color:var(--bad)}.mut{color:var(--mut)}.dim{color:var(--dim);font-size:13px}
.chart{background:var(--card);border-radius:10px;padding:14px 18px;margin-bottom:12px}svg{width:100%;height:auto}
.lbl{fill:#C5CAD3;font-size:13px}.val{fill:#E6E8EE;font-size:12px}.b-antes{fill:#5B6372;background:#5B6372}.b-depois{fill:#58A6FF;background:#58A6FF}
.legend{color:var(--dim);font-size:12px;margin-top:4px}.sw{display:inline-block;width:10px;height:10px;border-radius:2px;margin:0 4px 0 10px;vertical-align:middle}
.empty{border:1px dashed #333A46;border-radius:10px;padding:18px;color:var(--mut)}
'@
    [void]$sb.Append("<!DOCTYPE html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Relatório - $AppNome</title><style>$css</style></head><body><div class='wrap'>")
    [void]$sb.Append("<h1>Boost Performance <span>CS2</span></h1><div class='sub'>Relatório do PC $(Esc $env:COMPUTERNAME) · $($agora.ToString('dd/MM/yyyy HH:mm')) · app $AppVersaoTxt</div>")

    # ---------- Seu PC ----------
    [void]$sb.Append('<h2>Seu PC</h2>')
    if ($dg) {
        $gpu = (@($dg.Video | Where-Object { -not $_.Integrada }) + @($dg.Video) | Select-Object -First 1)
        $mon = @($dg.Monitores | Where-Object { $_.Primario }) + @($dg.Monitores) | Select-Object -First 1
        $kpis = @(
            @('Processador', $dg.Processador.Nome),
            @('Placa de vídeo', $gpu.Nome),
            @('Memória', "$($dg.Memoria.TotalGB) GB $($dg.Memoria.Tipo) a $($dg.Memoria.VelocidadeMTs) MT/s ($($dg.Memoria.Pentes) pente(s))"),
            @('Monitor principal', $(if ($mon) { "$($mon.Largura)x$($mon.Altura) a $($mon.Hz) Hz (máx. $($mon.HzMaximo) Hz)" } else { '—' })),
            @('Windows', "$($dg.Windows.Versao) $($dg.Windows.DisplayVersion)"),
            @('Rede', $((@($dg.Rede) | ForEach-Object { "$(if ($_.WiFi) { 'Wi-Fi' } else { 'Cabo' }) $($_.Velocidade)" }) -join ' · '))
        )
        [void]$sb.Append("<div class='grid'>")
        foreach ($k in $kpis) { [void]$sb.Append("<div class='card kpi'><div class='l'>$(Esc $k[0])</div><div class='v'>$(Esc $k[1])</div></div>") }
        [void]$sb.Append('</div>')
        $ach = @($dg.Achados)
        if ($ach.Count) {
            [void]$sb.Append("<div class='card'><h4>Prováveis gargalos encontrados no diagnóstico ($(Format-Data $dg.Data))</h4><table>")
            $nomeNivel = @{ alto = 'Importante'; medio = 'Médio'; baixo = 'Leve' }
            foreach ($a in ($ach | Sort-Object { @{ alto = 0; medio = 1; baixo = 2 }[$_.Nivel] })) {
                [void]$sb.Append("<tr><td style='width:110px'><span class='tag $($a.Nivel)'>$($nomeNivel[$a.Nivel])</span></td><td><b>$(Esc $a.Texto)</b><div class='dim'>$(Esc $a.Dica)</div></td></tr>")
            }
            [void]$sb.Append('</table></div>')
        }
    } else {
        [void]$sb.Append("<div class='empty'>Ainda não há diagnóstico. Rode a Etapa 1 e gere o relatório de novo.</div>")
    }

    # ---------- Desempenho (FPS) ----------
    [void]$sb.Append('<h2>FPS antes e depois</h2>')
    $bA = Get-Bench 'antes'; $bI = Get-Bench 'intermediario'; $bD = Get-Bench 'depois'
    $bFim = if ($bD) { $bD } else { $bI }
    if ($bA -and $bFim) {
        $nomeFim = if ($bD) { 'depois' } else { 'intermediário' }
        [void]$sb.Append((New-SvgComparacao "FPS (maior é melhor) · antes x $nomeFim" @('FPS médio', '1% low', '0,1% low') @($bA.Metricas.FpsMedio, $bA.Metricas.Low1, $bA.Metricas.Low01) @($bFim.Metricas.FpsMedio, $bFim.Metricas.Low1, $bFim.Metricas.Low01) ''))
        [void]$sb.Append("<div class='card'><table><tr><th>Medida</th><th>Antes</th>$(if ($bI -and $bD) { '<th>Intermediário</th>' })<th>Depois</th><th>Ganho</th></tr>")
        foreach ($m in @(@('FPS médio', 'FpsMedio', 1), @('1% low', 'Low1', 1), @('0,1% low', 'Low01', 1), @('Tempo médio por quadro (ms)', 'FrametimeMedio', -1), @('Uso do processador (%)', 'UsoCpuPct', 0), @('Uso da placa de vídeo (%)', 'UsoGpuPct', 0))) {
            $va = $bA.Metricas.($m[1]); $vf = $bFim.Metricas.($m[1]); $gan = ''
            if ($m[2] -ne 0 -and $null -ne $va -and $null -ne $vf -and [double]$va -ne 0) { $pct = [math]::Round(100 * ([double]$vf - [double]$va) / [double]$va, 1); $bom = ($m[2] * $pct) -gt 0; $gan = "<span class='$(if ([math]::Abs($pct) -lt 2) { 'mut' } elseif ($bom) { 'ok' } else { 'bad' })'>$(if ($pct -gt 0) { '+' })$pct%</span>" }
            [void]$sb.Append("<tr><td>$($m[0])</td><td class='mut'>$(Fmt $va)</td>$(if ($bI -and $bD) { "<td>$(Fmt $bI.Metricas.($m[1]))</td>" })<td>$(Fmt $vf)</td><td>$gan</td></tr>")
        }
        [void]$sb.Append("<tr><td>Gargalo provável</td><td class='mut'>$(Esc (Get-TextoGargalo $bA.Metricas))</td>$(if ($bI -and $bD) { "<td>$(Esc (Get-TextoGargalo $bI.Metricas))</td>" })<td>$(Esc (Get-TextoGargalo $bFim.Metricas))</td><td></td></tr></table>")
        if ($bI -and $bD) {
            $gW = [math]::Round([double]$bI.Metricas.FpsMedio - [double]$bA.Metricas.FpsMedio, 1); $gG = [math]::Round([double]$bD.Metricas.FpsMedio - [double]$bI.Metricas.FpsMedio, 1)
            [void]$sb.Append("<p>Separando o ganho de FPS médio: <b>Windows e rede: $(if ($gW -gt 0) { '+' })$gW FPS</b> · <b>gráficos do CS2: $(if ($gG -gt 0) { '+' })$gG FPS</b>.</p>")
        } elseif (($bA.Config.Video | ConvertTo-Json -Compress) -ne ($bFim.Config.Video | ConvertTo-Json -Compress)) {
            [void]$sb.Append("<p class='dim'>Os gráficos do CS2 mudaram entre os testes: o ganho junta Windows + gráficos. Para separar, rode um benchmark INTERMEDIÁRIO (Etapa 8) depois da Etapa 4 e antes da 7.</p>")
        } else {
            [void]$sb.Append("<p class='dim'>Os gráficos do CS2 eram os mesmos nos dois testes: a diferença veio dos ajustes do Windows e da rede.</p>")
        }
        [void]$sb.Append("<p class='dim'>1% low e 0,1% low são as quedas de FPS que você sente como travadas. Diferenças de até 2-3% entre dois testes são variação normal.</p></div>")
    } elseif ($bA) {
        [void]$sb.Append("<div class='empty'>Só há o benchmark ANTES ($(Format-Data $bA.Quando)): FPS médio $($bA.Metricas.FpsMedio), 1% low $($bA.Metricas.Low1). Rode o benchmark DEPOIS (Etapa 8) para ver o ganho.</div>")
    } else {
        [void]$sb.Append("<div class='empty'>Ainda não medido. Rode o benchmark ANTES (Etapa 2) e o DEPOIS (Etapa 8).</div>")
    }

    # ---------- Rede ----------
    [void]$sb.Append('<h2>Rede antes e depois</h2>')
    $ra = $d.RedeAntes; $rd = $d.RedeDepois
    if ($ra -and $rd) {
        $bbA = Get-Bufferbloat $ra; $bbD = Get-Bufferbloat $rd
        [void]$sb.Append((New-SvgComparacao 'Ping médio (menor é melhor)' @('Até o roteador', 'Até a internet', 'Rede ocupada') @($ra.Roteador.Media, $ra.Internet.Media, $(if ($ra.Carga) { $ra.Carga.Media } else { $null })) @($rd.Roteador.Media, $rd.Internet.Media, $(if ($rd.Carga) { $rd.Carga.Media } else { $null })) ' ms'))
        [void]$sb.Append((New-SvgComparacao 'Jitter: variação do ping (menor é melhor)' @('Até o roteador', 'Até a internet') @($ra.Roteador.Jitter, $ra.Internet.Jitter) @($rd.Roteador.Jitter, $rd.Internet.Jitter) ' ms'))
        [void]$sb.Append((New-SvgComparacao 'Perda de pacotes e bufferbloat (menor é melhor)' @('Perda até a internet', 'Perda com rede ocupada', 'Aumento do ping com rede ocupada') @($ra.Internet.Perda, $(if ($ra.Carga) { $ra.Carga.Perda } else { $null }), $bbA) @($rd.Internet.Perda, $(if ($rd.Carga) { $rd.Carga.Perda } else { $null }), $bbD) ''))
        [void]$sb.Append("<p class='dim'>Teste antes: $(Format-Data $ra.Quando) · depois: $(Format-Data $rd.Quando). Os servidores do CS2 não respondem a ping comum: o teste mede o seu lado da conexão (até o roteador e até a internet). Em conexão que já é boa, pouca diferença é o resultado normal.</p>")
    } elseif ($ra) {
        [void]$sb.Append("<div class='empty'>Só há o teste ANTES. Clique em ""Testar rede agora"" na Etapa 4 para completar a comparação.</div>")
    } else {
        [void]$sb.Append("<div class='empty'>Sem teste de rede ainda. Ele roda na Etapa 4 quando você aplica itens de rede (ou pelo botão ""Testar rede agora"").</div>")
    }

    # ---------- O que mais fez efeito ----------
    if ($ra -and $rd) {
        $efeitos = @()
        foreach ($m in @(@('Roteador', 'Jitter', 'Jitter até o roteador', ' ms'), @('Internet', 'Jitter', 'Jitter até a internet', ' ms'), @('Internet', 'Media', 'Ping médio até a internet', ' ms'), @('Internet', 'Perda', 'Perda de pacotes', ' %'), @('Internet', 'Pior', 'Pior ping', ' ms'))) {
            $va = $ra.($m[0]).($m[1]); $vd = $rd.($m[0]).($m[1])
            if ($null -ne $va -and $null -ne $vd) { $efeitos += [pscustomobject]@{ N = $m[2]; D = [math]::Round([double]$vd - [double]$va, 1); S = $m[3] } }
        }
        $bA = Get-Bufferbloat $ra; $bD = Get-Bufferbloat $rd
        if ($null -ne $bA -and $null -ne $bD) { $efeitos += [pscustomobject]@{ N = 'Aumento do ping com rede ocupada'; D = [math]::Round($bD - $bA, 1); S = ' ms' } }
        [void]$sb.Append("<h2>O que mais fez efeito na rede</h2><div class='card'><table><tr><th>Medida</th><th>Mudança</th></tr>")
        foreach ($e in ($efeitos | Sort-Object D)) {
            $cls = if ($e.D -lt -0.9) { 'ok' } elseif ($e.D -gt 0.9) { 'bad' } else { 'mut' }
            $txt = if ($e.D -lt -0.9) { "$($e.D)$($e.S) (melhorou)" } elseif ($e.D -gt 0.9) { "+$($e.D)$($e.S) (piorou)" } else { 'praticamente igual' }
            [void]$sb.Append("<tr><td>$(Esc $e.N)</td><td class='$cls'>$(Esc $txt)</td></tr>")
        }
        [void]$sb.Append("</table><p class='dim'>Ainda não dá para separar o efeito de cada ajuste do Windows no FPS: isso chega com os benchmarks das Etapas 2 e 8.</p></div>")
    }

    # ---------- Alteracoes ----------
    [void]$sb.Append('<h2>Tudo o que o app mudou</h2>')
    $alts = @($d.Alteracoes | Where-Object { $_ })
    if ($alts.Count) {
        [void]$sb.Append("<div class='card'><table><tr><th>Etapa</th><th>Item</th><th>Antes</th><th>Depois</th><th>Quando</th></tr>")
        foreach ($a in $alts) { [void]$sb.Append("<tr><td>$($a.Etapa)</td><td>$(Esc $a.Titulo)</td><td class='mut'>$(Esc $a.Antes)</td><td>$(Esc $a.Depois)</td><td class='dim'>$(Format-Data $a.Data)</td></tr>") }
        [void]$sb.Append('</table></div>')
    }
    $bk = @(Expand-Lista $d.Backups | Where-Object { $_.Tipo })
    if ($bk.Count) {
        $porItem = $bk | Group-Object { "$($_.Etapa)|$($_.Item)" }
        [void]$sb.Append("<div class='card'><h4>Ajustes que ainda podem ser desfeitos (botão Desfazer de cada etapa)</h4><table><tr><th>Etapa</th><th>Ajuste</th></tr>")
        foreach ($g in $porItem) { $p = $g.Name -split '\|', 2; [void]$sb.Append("<tr><td>$($p[0])</td><td>$(Esc (Get-NomeItem $p[1]))</td></tr>") }
        [void]$sb.Append('</table></div>')
    }
    if (-not $alts.Count -and -not $bk.Count) { [void]$sb.Append("<div class='empty'>Nenhuma alteração feita pelo app ainda.</div>") }

    # ---------- Recomendacoes ----------
    [void]$sb.Append('<h2>O que você ainda pode fazer manualmente</h2>')
    $rec = @(Get-Recomendacoes $dg $rd)
    if ($rec.Count) {
        [void]$sb.Append("<div class='card'><table><tr><th>O quê</th><th>Ganho esperado</th><th>Risco</th></tr>")
        foreach ($r in $rec) { [void]$sb.Append("<tr><td><b>$(Esc $r.T)</b><div class='dim'>$(Esc $r.S)</div><div class='dim'>Como: $(Esc $r.C)</div></td><td>$(Esc $r.G)</td><td>$(Esc $r.R)</td></tr>") }
        [void]$sb.Append('</table></div>')
    } else {
        [void]$sb.Append("<div class='empty'>$(if ($dg) { 'Nada importante pendente na BIOS ou no hardware.' } else { 'Rode o Diagnóstico (Etapa 1) para receber as recomendações.' })</div>")
    }
    [void]$sb.Append("<p class='dim' style='margin-top:30px'>O app não altera arquivos do jogo nem injeta nada no CS2 (seguro para VAC e FACEIT). Gerado por $AppNome $AppVersaoTxt · criado por <a href='$UrlAutor' style='color:#F5A524;text-decoration:none'>DNL</a>. Gostou? Apoie o desenvolvimento com uma <a href='$UrlTroca' style='color:#F5A524;text-decoration:none'>Skin de CS</a>.</p></div></body></html>")
    return @{ Html = $sb.ToString(); Dados = $d; Rec = $rec }
}

function Get-RelatorioTexto($r) {
    $d = $r.Dados
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("RELATÓRIO $AppNome $AppVersaoTxt - $((Get-Date).ToString('dd/MM/yyyy HH:mm'))")
    [void]$sb.Append((Get-BenchTexto))
    if ($d.Diag) {
        $g = @($d.Diag.Video | Where-Object { -not $_.Integrada }) + @($d.Diag.Video) | Select-Object -First 1
        [void]$sb.AppendLine("PC: $($d.Diag.Processador.Nome) | $($g.Nome) | $($d.Diag.Memoria.TotalGB) GB $($d.Diag.Memoria.Tipo) $($d.Diag.Memoria.VelocidadeMTs) MT/s ($($d.Diag.Memoria.Pentes) pente(s)) | $($d.Diag.Windows.Versao)")
        foreach ($a in @($d.Diag.Achados)) { [void]$sb.AppendLine("- Gargalo [$($a.Nivel)]: $($a.Texto)") }
    }
    if ($d.RedeAntes -and $d.RedeDepois) {
        foreach ($s in 'Roteador', 'Internet') {
            $a = $d.RedeAntes.$s; $b = $d.RedeDepois.$s
            if ($a -and $b) { [void]$sb.AppendLine("Rede até $($s.ToLower()): ping $($a.Media)->$($b.Media) ms, jitter $($a.Jitter)->$($b.Jitter) ms, pior $($a.Pior)->$($b.Pior) ms, perda $($a.Perda)->$($b.Perda) %") }
        }
        [void]$sb.AppendLine("Bufferbloat: $(Fmt (Get-Bufferbloat $d.RedeAntes) ' ms') -> $(Fmt (Get-Bufferbloat $d.RedeDepois) ' ms')")
    }
    foreach ($a in @($d.Alteracoes | Where-Object { $_ })) { [void]$sb.AppendLine("Mudança (etapa $($a.Etapa)): $($a.Titulo): $($a.Antes) -> $($a.Depois)") }
    foreach ($g in (@(Expand-Lista $d.Backups | Where-Object { $_.Tipo }) | Group-Object { "$($_.Etapa)|$($_.Item)" })) { $p = $g.Name -split '\|', 2; [void]$sb.AppendLine("Ajuste ativo (etapa $($p[0])): $(Get-NomeItem $p[1])") }
    foreach ($x in $r.Rec) { [void]$sb.AppendLine("Recomendação: $($x.T) - $($x.S)") }
    return $sb.ToString()
}

$script:UltimoRelatorio = $null
function Invoke-Gerar9 {
    $ui.BtnGerar9.IsEnabled = $false
    $ui.TxtStatus9.Text = 'Montando o relatório...'; Pump
    try {
        $r = New-RelatorioHtml
        $nome = "relatorio-$(Get-Date -Format 'yyyyMMdd-HHmm').html"
        $arq = Join-Path $ResultDir $nome
        [IO.File]::WriteAllText($arq, $r.Html, (New-Object System.Text.UTF8Encoding($true)))
        Copy-Item $arq (Join-Path $ResultDir 'relatorio.html') -Force
        $script:UltimoRelatorio = $r
        Open-AsUser $arq
        $ui.TxtStatus9.Text = "Relatório aberto no navegador. Salvo em: $arq"
        $ui.BtnClaude9.IsEnabled = $true; $ui.BtnAbrir9.IsEnabled = $true
        $script:Pontos[9].Fill = Brush $Cores.ok
        Log "Relatorio gerado: $arq"
    } catch {
        Log "Relatorio: $($_.Exception.Message)"
        $ui.TxtStatus9.Text = "Não deu para gerar o relatório: $($_.Exception.Message)"
    }
    $ui.BtnGerar9.IsEnabled = $true
}

# =====================================================================
#  ETAPA 4 - interface
# =====================================================================
$script:Verificado4 = $false
$script:OutroUsuario = $false

function New-Tag($t) {
    $b = New-Object System.Windows.Controls.Border
    $b.Background = Brush '#3A2E12'; $b.CornerRadius = '4'; $b.Padding = '6,1'; $b.Margin = '8,0,0,0'; $b.VerticalAlignment = 'Center'
    $b.Child = (New-Text $t '#F5C46B' 11 'SemiBold')
    return $b
}

function Show-Itens4 { Show-ItensLista $ui.PainelItens4 $script:Itens4 @('Sistema', 'Monitor', 'Rede', 'Programas que abrem com o Windows') }

if (-not ('Cs2BoostNv' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class Cs2BoostNv {
    [DllImport("nvapi64.dll", EntryPoint = "nvapi_QueryInterface", CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr QI(uint id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D0();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DSess(out IntPtr h);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DH(IntPtr h);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DFind(IntPtr h, IntPtr app, out IntPtr prof, IntPtr appStruct);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DGet(IntPtr h, IntPtr prof, uint id, IntPtr setting);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DProf(IntPtr h, out IntPtr prof);
    static Delegate F(uint id, Type t) { IntPtr p = QI(id); if (p == IntPtr.Zero) throw new Exception("NVAPI sem a funcao 0x" + id.ToString("X8")); return Marshal.GetDelegateForFunctionPointer(p, t); }
    const int TamSetting = 12320, TamApp = 16392;
    // origem: 2 = perfil do jogo, 1 = perfil global, 0 = nao definido (padrao do driver)
    public static string Ler(string exe, uint[] ids, uint[] valores, int[] origem) {
        IntPtr sess = IntPtr.Zero, nome = IntPtr.Zero, app = IntPtr.Zero, st = IntPtr.Zero;
        try {
            int r = ((D0)F(0x0150E828, typeof(D0)))(); if (r != 0) return "NvAPI_Initialize " + r;
            r = ((DSess)F(0x0694D52E, typeof(DSess)))(out sess); if (r != 0) return "CreateSession " + r;
            r = ((DH)F(0x375DBD6B, typeof(DH)))(sess); if (r != 0) return "LoadSettings " + r;
            nome = Marshal.AllocHGlobal(4096); for (int i = 0; i < 4096; i++) Marshal.WriteByte(nome, i, 0);
            byte[] b = System.Text.Encoding.Unicode.GetBytes(exe); Marshal.Copy(b, 0, nome, Math.Min(b.Length, 4094));
            app = Marshal.AllocHGlobal(TamApp); for (int i = 0; i < TamApp; i++) Marshal.WriteByte(app, i, 0);
            Marshal.WriteInt32(app, 0, TamApp | (3 << 16));
            IntPtr perfJogo; r = ((DFind)F(0xEEE566B2, typeof(DFind)))(sess, nome, out perfJogo, app); if (r != 0) perfJogo = IntPtr.Zero;
            IntPtr perfGlobal; r = ((DProf)F(0x617BFF9F, typeof(DProf)))(sess, out perfGlobal); if (r != 0) perfGlobal = IntPtr.Zero;
            DGet get = (DGet)F(0x73BF8338, typeof(DGet));
            st = Marshal.AllocHGlobal(TamSetting);
            for (int k = 0; k < ids.Length; k++) {
                origem[k] = 0; valores[k] = 0;
                IntPtr[] perfis = new IntPtr[] { perfJogo, perfGlobal };
                for (int q = 0; q < 2; q++) {
                    if (perfis[q] == IntPtr.Zero) continue;
                    for (int i = 0; i < TamSetting; i++) Marshal.WriteByte(st, i, 0);
                    Marshal.WriteInt32(st, 0, TamSetting | (1 << 16));
                    if (get(sess, perfis[q], ids[k], st) == 0) { valores[k] = (uint)Marshal.ReadInt32(st, 8220); origem[k] = 2 - q; break; }
                }
            }
            return null;
        } catch (Exception e) { return e.GetType().Name + ": " + e.Message; }
        finally {
            try { if (sess != IntPtr.Zero) ((DH)F(0xDAD9CFF8, typeof(DH)))(sess); } catch { }
            if (nome != IntPtr.Zero) Marshal.FreeHGlobal(nome); if (app != IntPtr.Zero) Marshal.FreeHGlobal(app); if (st != IntPtr.Zero) Marshal.FreeHGlobal(st);
        }
    }
}
"@
}

# =====================================================================
#  ETAPA 6 - PAINEL NVIDIA (so leitura, pelo NVAPI do proprio driver)
# =====================================================================
$script:Verificado6 = $false
$Nv = @{ Energia = [uint32]0x1057EB71; VSync = [uint32]0x00A879CF; Filtro = [uint32]0x00CE2691; FpsMax = [uint32]0x10835002; Hz = [uint32]0x0064B541 }

function Get-ItensNvidia {
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { "$($_.Name)" -match 'NVIDIA' })
    if (-not $gpus.Count) { return @{ Erro = 'Este PC não tem placa NVIDIA: esta etapa não se aplica. Pode avançar.'; Itens = @() } }
    $ids = [uint32[]]@($Nv.Energia, $Nv.VSync, $Nv.Filtro, $Nv.FpsMax, $Nv.Hz)
    $val = New-Object 'uint32[]' $ids.Count; $org = New-Object 'int[]' $ids.Count
    $erro = [Cs2BoostNv]::Ler('cs2.exe', $ids, $val, $org)
    if ($erro) { Log "Etapa6: NVAPI $erro" }
    $onde = { param($k) switch ($org[$k]) { 2 { 'no perfil do CS2' } 1 { 'no perfil global' } default { 'padrão do driver' } } }
    $itens = @()
    $hz = Get-HzPrincipal; $fpsAlvo = Get-FpsMaxAlvo $hz
    $notebook = [bool]$script:Info.Notebook
    if (-not $erro) {
        # 0 energia
        $v = $val[0]; $nome = switch ($v) { 0 { 'Adaptável' } 1 { 'Preferir desempenho máximo' } 2 { 'Controlado pelo driver' } 3 { 'Preferir desempenho consistente' } 4 { 'Preferir energia mínima' } 5 { 'Normal' } default { "valor $v" } }
        if ($org[0] -eq 0) { $nome = 'Normal' }
        $ok = ($org[0] -ne 0 -and $v -eq 1)
        $itens += [pscustomobject]@{ Titulo = 'Modo de gerenciamento de energia'; Agora = "$nome ($(& $onde 0))"; Rec = 'Preferir desempenho máximo'; Cor = $(if ($ok) { 'ok' } else { 'aviso' })
            Texto = $(if ($notebook) { 'Evita que a placa baixe o clock no meio da partida. Em notebook esquenta mais: aplique só no perfil do CS2, nunca no global.' } else { 'Evita que a placa baixe o clock no meio da partida (queda de FPS em momentos calmos que viram travada na troca de tiro). Aplique só no perfil do CS2.' }) }
        # 1 vsync
        $v = $val[1]; $nome = switch ($v) { 0x60925292 { 'Usar a configuração do aplicativo 3D' } 0x08416747 { 'Desativado' } 0x47814940 { 'Ativado' } 0x18888888 { 'Rápido' } default { $(if ($org[1] -eq 0) { 'Usar a configuração do aplicativo 3D' } else { 'Ativado (outro modo)' }) } }
        $ok = ($org[1] -eq 0) -or ($v -in 0x60925292, 0x08416747)
        $itens += [pscustomobject]@{ Titulo = 'Sincronização vertical (V-Sync)'; Agora = "$nome ($(& $onde 1))"; Rec = 'Desativado (ou "Usar a configuração do aplicativo 3D")'; Cor = $(if ($ok) { 'ok' } else { 'ruim' })
            Texto = 'Com o V-Sync forçado no driver, o CS2 fica preso no Hz do monitor e ganha atraso entre o mouse e a tela, mesmo com o V-Sync desligado no jogo.' }
        # 2 filtragem
        $v = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$val[2]), 0); if ($org[2] -eq 0) { $v = 0 }
        $nome = switch ($v) { -10 { 'Alta qualidade' } 0 { 'Qualidade' } 10 { 'Desempenho' } 20 { 'Alto desempenho' } default { "valor $v" } }
        $itens += [pscustomobject]@{ Titulo = 'Filtragem de textura - qualidade'; Agora = "$nome ($(& $onde 2))"; Rec = 'Alto desempenho'; Cor = $(if ($v -eq 20) { 'ok' } elseif ($v -eq 10) { 'info' } else { 'aviso' })
            Texto = 'Ganho pequeno, sem diferença visível no CS2.' }
        # 3 fps max
        $v = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$val[3]), 0)
        $ok = ($v -eq 0 -or $v -ge $fpsAlvo)
        $itens += [pscustomobject]@{ Titulo = 'Taxa de quadros máxima'; Agora = "$(if ($v -eq 0) { 'Desativado' } else { "$v FPS" }) ($(& $onde 3))"; Rec = 'Desativado'; Cor = $(if ($v -eq 0) { 'ok' } elseif ($ok) { 'info' } else { 'ruim' })
            Texto = $(if ($v -gt 0 -and $v -lt $fpsAlvo) { "Está segurando o CS2 em $v FPS, abaixo do limite do autoexec ($fpsAlvo). Deixe Desativado: o limite fica no autoexec (Etapa 7)." } else { 'O limite de FPS fica no autoexec do CS2 (Etapa 7). Limitar também no driver só soma atraso.' }) }
        # 4 hz
        $v = $val[4]
        $ok = ($org[4] -ne 0 -and $v -eq 1)
        $itens += [pscustomobject]@{ Titulo = 'Taxa de atualização preferencial'; Agora = "$(if ($ok) { 'Mais alta disponível' } else { 'Controlado pelo aplicativo' }) ($(& $onde 4))"; Rec = 'Mais alta disponível'; Cor = $(if ($ok) { 'ok' } else { 'info' })
            Texto = "Garante os $hz Hz do monitor em tela cheia. Se o jogo já abre em $hz Hz, pode deixar como está." }
    } else {
        $itens += [pscustomobject]@{ Titulo = 'Não consegui ler o perfil do CS2 no driver'; Agora = ''; Rec = ''; Cor = 'aviso'; Texto = 'Confira à mão os itens abaixo no Painel de Controle NVIDIA (Gerenciar as configurações 3D > Configurações do programa > Counter-Strike 2).' }
        foreach ($m in @(@('Modo de gerenciamento de energia', 'Preferir desempenho máximo'), @('Sincronização vertical', 'Desativado'), @('Filtragem de textura - qualidade', 'Alto desempenho'), @('Taxa de quadros máxima', 'Desativado'), @('Taxa de atualização preferencial', 'Mais alta disponível'))) {
            $itens += [pscustomobject]@{ Titulo = $m[0]; Agora = '?'; Rec = $m[1]; Cor = 'info'; Texto = '' }
        }
    }
    $itens += [pscustomobject]@{ Titulo = 'Modo de baixa latência'; Agora = ''; Rec = 'Desligado (ou deixe como está)'; Cor = 'info'
        Texto = 'Com o NVIDIA Reflex ligado dentro do CS2 (Etapa 7), esta opção é ignorada pelo jogo. Não precisa mexer.' }
    $itens += [pscustomobject]@{ Titulo = 'Vibração digital (opcional, gosto pessoal)'; Agora = ''; Rec = '60% a 80%'; Cor = 'info'
        Texto = 'Deixa as cores mais vivas e destaca os modelos dos jogadores contra o cenário. Não muda o FPS e é seguro com a FACEIT, mas vale para o Windows inteiro (fotos e vídeos também ficam mais saturados). Fica em Exibição > Ajustar configurações de cor da área de trabalho > Vibração digital. O padrão é 50%.' }
    return @{ Erro = $null; Itens = $itens; ErroNv = $erro }
}

function Invoke-Verificar6 {
    $ui.TxtStatus6.Text = 'Lendo o perfil do CS2 no driver da NVIDIA...'; Pump
    $p = $ui.PainelItens6; $p.Children.Clear()
    try {
        $r = Get-ItensNvidia
        if ($r.Erro) { $ui.TxtStatus6.Text = $r.Erro; $ui.BtnAbrirNv6.IsEnabled = $false; $script:Verificado6 = $true; return }
        $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card')
        $sp = New-Object System.Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Text 'Perfil do Counter-Strike 2' '#E6E8EE' 16 'SemiBold'))
        foreach ($it in $r.Itens) {
            $row = New-Object System.Windows.Controls.Grid; $row.Margin = '0,10,0,0'
            $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = 28; [void]$row.ColumnDefinitions.Add($c0)
            $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'; [void]$row.ColumnDefinitions.Add($c1)
            $simb = switch ($it.Cor) { 'ok' { '✓' } 'ruim' { '✗' } 'aviso' { '!' } default { 'i' } }
            [void]$row.Children.Add((New-Text $simb $Cores[$it.Cor] 16 'Bold'))
            $col = New-Object System.Windows.Controls.StackPanel; [System.Windows.Controls.Grid]::SetColumn($col, 1)
            [void]$col.Children.Add((New-Text $it.Titulo '#E6E8EE' 14 'SemiBold'))
            if ($it.Agora -or $it.Rec) {
                $txt = if ($it.Agora) { "Agora: $($it.Agora)    →    Recomendado: $($it.Rec)" } else { "Recomendado: $($it.Rec)" }
                $v = New-Text $txt $(if ($it.Cor -in 'ruim', 'aviso') { $Cores[$it.Cor] } else { '#9AA3B2' }) 13; $v.Margin = '0,2,0,0'; [void]$col.Children.Add($v)
            }
            if ($it.Texto) { $t = New-Text $it.Texto '#7D8594' 12; $t.Margin = '0,2,0,0'; [void]$col.Children.Add($t) }
            [void]$row.Children.Add($col); [void]$sp.Children.Add($row)
        }
        $card.Child = $sp; [void]$p.Children.Add($card)
        $n = @($r.Itens | Where-Object { $_.Cor -in 'ruim', 'aviso' }).Count
        $ui.TxtStatus6.Text = if ($r.ErroNv) { 'Não consegui ler o driver (detalhes no log.txt). Confira os itens à mão.' } elseif ($n) { "$n opção(ões) para mudar no Painel NVIDIA. Depois clique em Verificar de novo." } else { 'O perfil do CS2 já está certo.' }
        $script:Pontos[6].Fill = Brush $(if ($r.ErroNv) { $Cores.aviso } elseif ($n) { $Cores.aviso } else { $Cores.ok })
        Save-Json ([ordered]@{ Quando = (Get-Date).ToString('s'); Itens = @($r.Itens | ForEach-Object { [ordered]@{ Titulo = $_.Titulo; Agora = $_.Agora; Recomendado = $_.Rec; Estado = $_.Cor } }) }) 'nvidia.json'
        $script:Verificado6 = $true
        Log "Etapa6: $n para mudar; NVAPI: $(if ($r.ErroNv) { $r.ErroNv } else { 'ok' })"
    } catch { $ui.TxtStatus6.Text = "Não deu para conferir: $($_.Exception.Message)"; Log "Etapa6: $($_.Exception.Message)" }
}

function Open-PainelNvidia {
    $exe = @("$env:ProgramFiles\NVIDIA Corporation\Control Panel Client\nvcplui.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    $app = Get-AppxPackage -Name 'NVIDIACorp.NVIDIAControlPanel' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($app) { Open-AsUser "shell:AppsFolder\$($app.PackageFamilyName)!NVIDIACorp.NVIDIAControlPanel" }
    elseif ($exe) { Open-AsUser $exe }
    else { Say 'Não encontrei o Painel de Controle NVIDIA. Clique com o botão direito na área de trabalho > Painel de controle NVIDIA, ou instale pela Microsoft Store.' 'Warning' }
}

# =====================================================================
#  ETAPA 5 - STEAM (opcoes de inicializacao do CS2)
# =====================================================================
$script:Verificado5 = $false
# parametro -> @(acao, motivo). acao: tirar | inutil | manter | risco
$ParamsCs2 = @{
    '-threads'      = @('tirar', 'Forçar o número de threads costuma PIORAR o FPS mínimo no CS2. O jogo já escolhe sozinho.')
    '-high'         = @('tirar', 'Prioridade alta não dá FPS no CS2 e pode atrapalhar áudio, Discord e o próprio Windows.')
    '-tickrate'     = @('tirar', 'Só vale para servidor local. Online, quem manda é o servidor.')
    '+fps_max'      = @('tirar', 'O limite de FPS fica no autoexec (Etapa 7). Aqui ele briga com o do autoexec.')
    '-refresh'      = @('tirar', 'Não funciona no CS2: a frequência do monitor vem do Windows (Etapa 4).')
    '-freq'         = @('tirar', 'Não funciona no CS2: a frequência do monitor vem do Windows (Etapa 4).')
    '-allow_third_party_software' = @('risco', 'Tira o CS2 do Modo Confiável (Trusted Mode). Pode baixar o seu Trust Factor e não dá FPS.')
    '-novid'        = @('inutil', 'Era do CS:GO (pulava o vídeo de abertura). No CS2 não faz nada.')
    '-nojoy'        = @('inutil', 'Era do CS:GO. No CS2 não muda o desempenho.')
    '-d3d9ex'       = @('inutil', 'Era do CS:GO (DirectX 9). O CS2 usa DirectX 11/Vulkan.')
    '-nod3d9ex'     = @('inutil', 'Era do CS:GO (DirectX 9). O CS2 usa DirectX 11/Vulkan.')
    '+mat_queue_mode' = @('inutil', 'Comando do CS:GO. Não existe no CS2.')
    '-limitvsconst' = @('inutil', 'Era do CS:GO. Não existe no CS2.')
    '-softparticlesdefaultoff' = @('inutil', 'Era do CS:GO. Não existe no CS2.')
    '-forcenovsync' = @('inutil', 'Era do CS:GO. No CS2 o V-Sync é desligado no menu (Etapa 7).')
    '-noaafonts'    = @('inutil', 'Era do CS:GO. Não existe no CS2.')
    '+cl_forcepreload' = @('inutil', 'Era do CS:GO. Não faz diferença no CS2.')
    '-processheap'  = @('inutil', 'Era do CS:GO. Não faz diferença no CS2.')
    '-noforcemaccel' = @('inutil', 'Era do CS:GO. O CS2 lê o mouse direto (raw input).')
    '-noforcemparms' = @('inutil', 'Era do CS:GO. O CS2 lê o mouse direto (raw input).')
    '-noforcemspd'  = @('inutil', 'Era do CS:GO. O CS2 lê o mouse direto (raw input).')
    '-useforcedmparms' = @('inutil', 'Era do CS:GO. O CS2 lê o mouse direto (raw input).')
    '+r_dynamic'    = @('inutil', 'Era do CS:GO. Não muda nada no CS2.')
    '+cl_updaterate' = @('inutil', 'Era do CS:GO. No CS2 a rede é ajustada sozinha.')
    '+cl_cmdrate'   = @('inutil', 'Era do CS:GO. No CS2 a rede é ajustada sozinha.')
    '+cl_interp'    = @('inutil', 'Era do CS:GO. No CS2 use o buffer de rede do menu.')
    '+cl_interp_ratio' = @('inutil', 'Era do CS:GO. No CS2 use o buffer de rede do menu.')
    '+rate'         = @('inutil', 'O CS2 já usa a banda máxima (o autoexec do app também cuida disso).')
    '-heapsize'     = @('inutil', 'Era do CS:GO. Não existe no CS2.')
    '-dxlevel'      = @('inutil', 'Era do CS:GO. Não existe no CS2.')
    '-lv'           = @('inutil', 'Era do CS:GO (versão sem sangue). Não muda o desempenho.')
    '-condebug'     = @('manter', 'Grava o console num arquivo: é assim que o app lê o resultado do benchmark.')
    '-console'      = @('manter', 'Abre o console ao iniciar. Não pesa.')
    '-fullscreen'   = @('manter', 'Abre em tela cheia. Não pesa.')
    '-windowed'     = @('manter', 'Abre em janela (escolha sua).')
    '-sw'           = @('manter', 'Abre em janela (escolha sua).')
    '-w'            = @('manter', 'Largura da tela (escolha sua).')
    '-h'            = @('manter', 'Altura da tela (escolha sua).')
    '-language'     = @('manter', 'Idioma do jogo (escolha sua).')
    '-vulkan'       = @('manter', 'Usa Vulkan em vez de DirectX 11. Em alguns PCs ajuda, em outros piora: só mantenha se testou com o benchmark.')
    '+exec'         = @('manter', 'Executa um arquivo de configuração. Não pesa.')
}

function Split-ParamsCs2($linha) {
    # "-a -b 2 +cmd x y" -> @("-a", "-b 2", "+cmd x y")
    $lista = @(); $atual = $null
    foreach ($tk in @(([regex]::Matches("$linha", '"[^"]*"|\S+')) | ForEach-Object { $_.Value })) {
        if ($tk -match '^[-+][A-Za-z_]') { if ($atual) { $lista += $atual }; $atual = $tk }
        elseif ($atual) { $atual += " $tk" }
        else { $lista += $tk }
    }
    if ($atual) { $lista += $atual }
    return $lista
}

function Get-LocalConfigCs2 {
    # devolve @{ Arq; Texto; Opcoes (texto atual ou ''); Faixa (int[] do valor ou $null); Abre730 }
    $steam = Find-Steam; if (-not $steam) { throw 'Não encontrei a Steam.' }
    $c = Get-SteamContaRecente
    $arq = $null
    if ($c) { $x = Join-Path $steam "userdata\$($c.AccountId)\config\localconfig.vdf"; if (Test-Path $x) { $arq = $x } }
    if (-not $arq) { $arq = Get-ChildItem (Join-Path $steam 'userdata') -Filter localconfig.vdf -Recurse -Depth 2 -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName }
    if (-not $arq) { throw 'Não encontrei as configurações da sua conta na Steam (localconfig.vdf).' }
    $t = [IO.File]::ReadAllText($arq)
    $no = $t.IndexOf('{')
    foreach ($k in 'Software', 'Valve', 'Steam', 'apps', '730') {
        $f = [Cs2BoostVdf]::Filho($t, $no, $k)
        if (-not $f -or $f[0] -ne 1) { throw "Não achei o CS2 nas configurações da Steam (falta '$k'). Abra o CS2 uma vez pela Steam e tente de novo." }
        $no = $f[1]
    }
    $v = [Cs2BoostVdf]::Filho($t, $no, 'LaunchOptions')
    $opc = ''
    if ($v -and $v[0] -eq 0) { $opc = ($t.Substring($v[1], $v[2] - $v[1]) -replace '\\(.)', '$1') } else { $v = $null }
    return @{ Arq = $arq; Texto = $t; Opcoes = $opc.Trim(); Faixa = $v; Abre730 = $no; Conta = $c }
}

function Get-AnaliseOpcoes($opcoes, $comCondebug) {
    $itens = @(); $nova = @()
    foreach ($pr in (Split-ParamsCs2 $opcoes)) {
        $nome = ($pr -split '\s+')[0].ToLower()
        $regra = $ParamsCs2[$nome]
        if (-not $regra) { $itens += [pscustomobject]@{ P = $pr; Acao = 'desconhecido'; M = 'Não conheço este parâmetro: mantive.' }; $nova += $pr; continue }
        $itens += [pscustomobject]@{ P = $pr; Acao = $regra[0]; M = $regra[1] }
        if ($regra[0] -eq 'manter') { $nova += $pr }
    }
    if ($comCondebug -and -not ($nova | Where-Object { $_ -match '^-condebug\b' })) { $nova = @('-condebug') + $nova; $itens += [pscustomobject]@{ P = '-condebug'; Acao = 'novo'; M = 'Vou acrescentar: é assim que o app lê o resultado do benchmark, mesmo com o CS2 já aberto.' } }
    return @{ Itens = $itens; Nova = (($nova | Select-Object -Unique) -join ' ').Trim() }
}

function Show-Etapa5 {
    $p = $ui.PainelItens5; $p.Children.Clear()
    $cfg = $script:Cfg5; $an = $script:Analise5
    # ---- opcoes de inicializacao ----
    $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card')
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text 'Opções de inicialização do CS2' '#E6E8EE' 16 'SemiBold'))
    if ($cfg.Conta) { [void]$sp.Children.Add((New-Text "Conta: $($cfg.Conta.Apelido) ($($cfg.Conta.Nome))" '#7D8594' 12)) }
    $a = New-Text "Agora:   $(if ($cfg.Opcoes) { $cfg.Opcoes } else { '(vazio)' })" '#9AA3B2' 13; $a.Margin = '0,8,0,0'; $a.FontFamily = 'Consolas'; [void]$sp.Children.Add($a)
    $n = New-Text "Vai ficar:   $(if ($an.Nova) { $an.Nova } else { '(vazio)' })" $(if ($an.Nova -eq $cfg.Opcoes) { $Cores.ok } else { '#F5A524' }) 13 'SemiBold'; $n.Margin = '0,4,0,4'; $n.FontFamily = 'Consolas'; [void]$sp.Children.Add($n)
    foreach ($it in $an.Itens) {
        $row = New-Object System.Windows.Controls.Grid; $row.Margin = '0,8,0,0'
        $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = 28; [void]$row.ColumnDefinitions.Add($c0)
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'; [void]$row.ColumnDefinitions.Add($c1)
        $cor = switch ($it.Acao) { 'tirar' { 'ruim' } 'risco' { 'ruim' } 'inutil' { 'aviso' } 'novo' { 'ok' } 'manter' { 'ok' } default { 'info' } }
        $simb = switch ($it.Acao) { 'tirar' { '✗' } 'risco' { '✗' } 'inutil' { '–' } 'novo' { '+' } 'manter' { '✓' } default { 'i' } }
        [void]$row.Children.Add((New-Text $simb $Cores[$cor] 16 'Bold'))
        $col = New-Object System.Windows.Controls.StackPanel; [System.Windows.Controls.Grid]::SetColumn($col, 1)
        $acaoTxt = switch ($it.Acao) { 'tirar' { 'sai' } 'risco' { 'sai (risco)' } 'inutil' { 'sai (não faz nada)' } 'novo' { 'entra' } 'manter' { 'fica' } default { 'fica' } }
        $t1 = New-Text "$($it.P)   ·   $acaoTxt" '#E6E8EE' 14 'SemiBold'; $t1.FontFamily = 'Consolas'; [void]$col.Children.Add($t1)
        $m = New-Text $it.M '#7D8594' 12; $m.Margin = '0,2,0,0'; [void]$col.Children.Add($m)
        [void]$row.Children.Add($col); [void]$sp.Children.Add($row)
    }
    if (-not $an.Itens.Count) { [void]$sp.Children.Add((New-Text 'Sem parâmetros: ótimo, é o recomendado.' $Cores.ok 13)) }
    $card.Child = $sp; [void]$p.Children.Add($card)

    # ---- checklist da Steam (manual) ----
    $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card')
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text 'Confira na Steam (Steam > Configurações)' '#E6E8EE' 16 'SemiBold'))
    [void]$sp.Children.Add((New-Text 'Essas eu não mudo sozinho: a Steam guarda de um jeito que muda a cada atualização.' '#7D8594' 12))
    foreach ($ck in @(
        @('Gravação de jogos: "Não gravar" ou "Gravar manualmente"', 'A gravação em segundo plano grava o tempo todo e gasta placa de vídeo e disco. Fica em Configurações > Gravação de jogos.'),
        @('Downloads: desmarcar "Permitir downloads durante o jogo"', 'Evita que uma atualização baixe no meio da partida e cause travada ou ping alto. Fica em Configurações > Downloads.'),
        @('Contador de FPS da Steam: tanto faz', 'Pesa quase nada. O app mede o FPS pelo PresentMon, então pode deixar como preferir (Configurações > No jogo).'),
        @('Sobreposição (overlay) da Steam: pode deixar ligada', 'Desligar não dá FPS e você perde o chat e o navegador dentro do jogo.')
    )) {
        $row = New-Object System.Windows.Controls.StackPanel; $row.Margin = '0,10,0,0'
        [void]$row.Children.Add((New-Text "☐  $($ck[0])" '#E6E8EE' 14 'SemiBold'))
        $m = New-Text $ck[1] '#7D8594' 12; $m.Margin = '22,2,0,0'; [void]$row.Children.Add($m)
        [void]$sp.Children.Add($row)
    }
    $bt = New-Object System.Windows.Controls.Button; $bt.Content = 'Abrir as configurações da Steam'; $bt.HorizontalAlignment = 'Left'; $bt.Margin = '0,12,0,0'
    $bt.Add_Click({ Open-AsUser 'steam://open/settings' })
    [void]$sp.Children.Add($bt)
    $card.Child = $sp; [void]$p.Children.Add($card)
}

function Invoke-Verificar5($msg = $null) {
    $ui.TxtStatus5.Text = 'Lendo as configurações da Steam...'; Pump
    try {
        $script:Cfg5 = Get-LocalConfigCs2
        $contas = @($script:ContasSteam)
        if ($contas.Count -gt 1) {
            $script:MontandoConta5 = $true
            $ui.CmbConta5.Items.Clear()
            foreach ($ct in $contas) { [void]$ui.CmbConta5.Items.Add("$($ct.Apelido) ($($ct.Nome))  ·  $([math]::Round($ct.MinutosCs2 / 60)) h de CS2") }
            $ui.CmbConta5.SelectedIndex = [array]::IndexOf(@($contas | ForEach-Object { "$($_.Id64)" }), "$($script:Cfg5.Conta.Id64)")
            $ui.PainelConta5.Visibility = 'Visible'
            $script:MontandoConta5 = $false
        } else { $ui.PainelConta5.Visibility = 'Collapsed' }
        $script:Analise5 = Get-AnaliseOpcoes $script:Cfg5.Opcoes ([bool]$ui.ChkCondebug5.IsChecked)
        Show-Etapa5
        $igual = ($script:Analise5.Nova -eq $script:Cfg5.Opcoes)
        $ui.BtnAplicar5.IsEnabled = -not $igual
        $ui.TxtStatus5.Text = if ($msg) { $msg } elseif ($igual) { 'As opções de inicialização já estão certas.' } else { 'Confira a linha nova e clique em "Aplicar a linha nova".' }
        if ($igual) { $script:Pontos[5].Fill = Brush $Cores.ok }
        $script:Verificado5 = $true
        Log "Etapa5: atual='$($script:Cfg5.Opcoes)' nova='$($script:Analise5.Nova)' arquivo=$($script:Cfg5.Arq)"
    } catch {
        $ui.BtnAplicar5.IsEnabled = $false
        $ui.TxtStatus5.Text = "Não deu para ler: $($_.Exception.Message)"
        Log "Etapa5: $($_.Exception.Message)"
    }
}

function Stop-SteamEsperar {
    if (-not (Get-Process steam -ErrorAction SilentlyContinue)) { return $true }
    $exe = Join-Path (Find-Steam) 'steam.exe'
    # pelo Explorer (como usuario normal), igual a abertura do CS2: a Steam do usuario recebe o pedido de fechar
    $cmd = Join-Path $AppDir 'fechar-steam.cmd'
    [IO.File]::WriteAllText($cmd, "@echo off`r`nstart `"`" `"$exe`" -shutdown`r`n", [Text.Encoding]::ASCII)
    Open-AsUser $cmd
    $t = 0; while ((Get-Process steam -ErrorAction SilentlyContinue) -and $t -lt 60) { Pump; Start-Sleep -Milliseconds 500; $t++ }
    if (Get-Process steam -ErrorAction SilentlyContinue) { return $false }
    Start-Sleep -Seconds 1; return $true
}

function Write-OpcoesCs2($cfg, $nova) {
    $esc = ($nova -replace '\\', '\\' -replace '"', '\"')
    $t = $cfg.Texto
    if ($cfg.Faixa) { $t = $t.Substring(0, $cfg.Faixa[1]) + $esc + $t.Substring($cfg.Faixa[2]) }
    else { $t = $t.Substring(0, $cfg.Abre730 + 1) + "`n`t`t`t`t`t`t`"LaunchOptions`"`t`t`"$esc`"" + $t.Substring($cfg.Abre730 + 1) }
    [IO.File]::WriteAllText($cfg.Arq, $t, (New-Object System.Text.UTF8Encoding($false)))
}

function Invoke-Aplicar5 {
    if (-not $script:Analise5) { Invoke-Verificar5; if (-not $script:Analise5) { return } }
    $nova = $script:Analise5.Nova; $antes = $script:Cfg5.Opcoes
    if ($ui.RbManual5.IsChecked) {
        try { [System.Windows.Clipboard]::SetText($nova) } catch {}
        Say "A linha nova foi COPIADA:`n`n$(if ($nova) { $nova } else { '(vazia: apague tudo)' })`n`nVou abrir as propriedades do CS2 na Steam:`n1. Em Geral > Opções de inicialização, apague o que estiver lá.`n2. Cole (Ctrl+V).`n3. Feche a janela. Pronto.`n`nSe a janela não abrir: Biblioteca > botão direito no Counter-Strike 2 > Propriedades."
        Open-AsUser 'steam://gameproperties/730'
        $ui.TxtStatus5.Text = 'Depois de colar na Steam, clique em "Verificar de novo" (a Steam pode demorar a gravar; se não mudar, feche a Steam e verifique).'
        Add-Alteracao 5 'Opções de inicialização do CS2 (manual)' $antes $nova
        return
    }
    if (Get-Process cs2 -ErrorAction SilentlyContinue) { Say 'Feche o CS2 antes de aplicar.' 'Warning'; return }
    if (-not (Ask "Vou FECHAR a Steam, guardar uma cópia das configurações, trocar as opções de inicialização do CS2 e abrir a Steam de novo.`n`nAgora:  $(if ($antes) { $antes } else { '(vazio)' })`nFica:     $(if ($nova) { $nova } else { '(vazio)' })`n`nPode continuar?" 'Etapa 5 - Steam')) { return }
    $ui.BtnAplicar5.IsEnabled = $false
    try {
        $ui.TxtStatus5.Text = 'Fechando a Steam...'; Pump
        if (-not (Stop-SteamEsperar)) { throw 'A Steam não fechou. Feche pela bandeja (perto do relógio) e tente de novo.' }
        $cfg = Get-LocalConfigCs2          # le de novo: a Steam grava o arquivo ao fechar
        Backup-Arquivo 5 'opcoes' $cfg.Arq
        Write-OpcoesCs2 $cfg $nova
        $conf = Get-LocalConfigCs2
        if ($conf.Opcoes -ne $nova) { throw "A gravação não conferiu (ficou: '$($conf.Opcoes)')." }
        Add-Alteracao 5 'Opções de inicialização do CS2' $antes $nova
        Log "Etapa5: opcoes '$antes' -> '$nova'"
        $ui.TxtStatus5.Text = 'Abrindo a Steam de novo...'; Pump
        Set-SteamUltimaConta
        Open-AsUser (Join-Path (Find-Steam) 'steam.exe')
        Invoke-Verificar5 'Pronto! As opções de inicialização foram trocadas e a Steam está abrindo de novo.'
        $script:Pontos[5].Fill = Brush $Cores.ok
    } catch {
        $ui.TxtStatus5.Text = "Não deu: $($_.Exception.Message)"
        Log "Etapa5: $($_.Exception.Message)"
        if (-not (Get-Process steam -ErrorAction SilentlyContinue)) { Open-AsUser (Join-Path (Find-Steam) 'steam.exe') }
    } finally { $ui.BtnAplicar5.IsEnabled = $true }
}

function Invoke-Desfazer5 {
    Load-Estado
    $bs = @($script:Backups | Where-Object { $_.Etapa -eq 5 })
    if (-not $bs.Count) { Say 'Não há nada da etapa 5 para desfazer (no modo Manual, volte a linha antiga na própria Steam).'; return }
    if (Get-Process cs2 -ErrorAction SilentlyContinue) { Say 'Feche o CS2 antes.' 'Warning'; return }
    if (-not (Ask 'Vou fechar a Steam, voltar as configurações como estavam antes do app e abrir a Steam de novo. Continuar?' 'Desfazer etapa 5')) { return }
    try {
        if (-not (Stop-SteamEsperar)) { throw 'A Steam não fechou.' }
        foreach ($b in $bs) { if ($b.Tipo -eq 'file') { Restore-Arquivo $b }; [void]$script:Backups.Remove($b) }
        Save-Estado
        Open-AsUser (Join-Path (Find-Steam) 'steam.exe')
        $script:Pontos[5].Fill = Brush '#3A404C'
        Invoke-Verificar5 'As configurações da Steam voltaram como estavam.'
    } catch { $ui.TxtStatus5.Text = "Não deu: $($_.Exception.Message)"; Log "Desfazer5: $($_.Exception.Message)" }
}

# =====================================================================
#  ETAPA 3 - DRIVERS (so leitura: mostra o estado e os links oficiais)
# =====================================================================
$script:Verificado3 = $false
$LinksOficiais = @{
    NvidiaApp = @{ T = 'NVIDIA App (instala e atualiza o driver GeForce)'; U = 'https://www.nvidia.com/pt-br/software/nvidia-app/' }
    NvidiaDrv = @{ T = 'Drivers NVIDIA (busca manual)';                     U = 'https://www.nvidia.com/pt-br/drivers/' }
    Amd       = @{ T = 'AMD: drivers de vídeo (Radeon) e de chipset (Ryzen)'; U = 'https://www.amd.com/pt/support/download/drivers.html' }
    Intel     = @{ T = 'Intel: assistente que detecta e atualiza drivers Intel'; U = 'https://www.intel.com.br/content/www/br/pt/support/detect.html' }
}
function Get-UrlBusca($q) { return 'https://www.google.com/search?q=' + [uri]::EscapeDataString($q) }

function Get-ProgramaInstalado($padrao) {
    foreach ($raiz in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall') {
        foreach ($k in @(Get-ChildItem $raiz -ErrorAction SilentlyContinue)) {
            $n = Get-RegValue $k.PSPath 'DisplayName'
            if ($n -and $n -like $padrao) { return [pscustomobject]@{ Nome = "$n"; Versao = "$(Get-RegValue $k.PSPath 'DisplayVersion')" } }
        }
    }
    return $null
}

function New-Item3($grupo, $titulo, $valor, $cor, $texto, $links = @()) {
    return [pscustomobject]@{ Grupo = $grupo; Titulo = $titulo; Valor = $valor; Cor = $cor; Texto = $texto; Links = @($links | Where-Object { $_ -and $_.U }) }
}

function Get-Drivers3 {
    $itens = @()
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $script:Info.Notebook) { $script:Info.Notebook = Test-Notebook }
    $notebook = [bool]$script:Info.Notebook
    $b = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1
    $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
    $fabPlaca = "$($b.Manufacturer)".Trim(); $modPlaca = "$($b.Product)".Trim()
    $revPlaca = "$($b.Version)".Trim()
    if ($revPlaca -notmatch '^(rev\.?\s*)?\d+(\.\d+)?$') { $revPlaca = $null }    # muitas placas gravam "x.x" ou Default string
    if ($notebook -and $cs) { $fabPlaca = "$($cs.Manufacturer)".Trim(); $modPlaca = "$($cs.Model)".Trim() }
    $siteFab = @{ T = "Página de suporte: $fabPlaca $modPlaca"; U = (Get-UrlBusca "$fabPlaca $modPlaca suporte drivers download") }
    $mc = [regex]::Match("$modPlaca", '\b([ABXZH]\d{3})')
    $chipsetPlaca = if ($mc.Success) { $mc.Groups[1].Value } else { $null }
    $esp = New-Object System.Collections.Generic.List[string]
    $cpu0 = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $os0 = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue | Select-Object -First 1
    $esp.Add("Processador: $("$($cpu0.Name)".Trim())")
    $esp.Add("$(if ($notebook) { 'Notebook' } else { 'Placa-mãe' }): $fabPlaca $modPlaca$(if ($revPlaca) { " rev $revPlaca" } elseif (-not $notebook) { ' (revisão: confira na placa)' })$(if ($chipsetPlaca) { " - chipset $chipsetPlaca" }) - BIOS $("$($bios.SMBIOSBIOSVersion)".Trim())")
    $esp.Add("Sistema: $("$($os0.Caption)".Trim()) $($os0.OSArchitecture) (build $($os0.BuildNumber))")

    # ---------- placa de video ----------
    $drvs = @(); try { $drvs = @(Get-CimInstance Win32_PnPSignedDriver -Filter "DeviceClass='DISPLAY'") } catch {}
    $vcs = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $temDedicada = [bool]($vcs | Where-Object { "$($_.Name)" -match 'NVIDIA|Radeon RX|Radeon Pro|Arc' })
    foreach ($vc in $vcs) {
        $nome = "$($vc.Name)".Trim()
        $drv = $drvs | Where-Object { $_.DeviceID -eq $vc.PNPDeviceID } | Select-Object -First 1
        $fab = if ($nome -match 'NVIDIA') { 'NVIDIA' } elseif ($nome -match 'AMD|Radeon') { 'AMD' } elseif ($nome -match 'Intel') { 'Intel' } else { 'Outro' }
        $integrada = ($fab -eq 'Intel' -and $nome -notmatch 'Arc') -or ($fab -eq 'AMD' -and $nome -match 'Radeon\(TM\) Graphics|Radeon Graphics|Vega \d')
        $prov = if ($drv) { "$($drv.DriverProviderName)" } else { '' }
        $generico = ($nome -match 'Basic Display|Microsoft Basic') -or ($prov -match '^Microsoft')
        $data = $null; try { if ($drv -and $drv.DriverDate) { $data = [datetime]$drv.DriverDate } elseif ($vc.DriverDate) { $data = [datetime]$vc.DriverDate } } catch {}
        $dias = if ($data) { [int]((Get-Date) - $data).TotalDays } else { $null }
        $ver = "$($vc.DriverVersion)"
        if ($fab -eq 'NVIDIA' -and $ver) { $d = $ver -replace '\.', ''; if ($d.Length -ge 5) { $u = $d.Substring($d.Length - 5); $ver = '{0}.{1}' -f $u.Substring(0, 3), $u.Substring(3) } }
        $txtData = if ($data) { " de $($data.ToString('dd/MM/yyyy'))" } else { '' }
        $links = switch ($fab) { 'NVIDIA' { @($LinksOficiais.NvidiaApp, $LinksOficiais.NvidiaDrv) } 'AMD' { @($LinksOficiais.Amd) } 'Intel' { @($LinksOficiais.Intel) } default { @() } }
        if ($notebook -and $integrada) { $links = @($siteFab) + $links }
        $titulo = if ($integrada) { "Vídeo integrado: $nome" } else { "Placa de vídeo: $nome" }
        $esp.Add("$(if ($integrada) { 'Vídeo integrado' } else { 'Placa de vídeo' }): $nome - driver $ver")
        if ($generico) {
            $itens += New-Item3 'Placa de vídeo' $titulo "Driver GENÉRICO da Microsoft" 'ruim' 'Sem o driver oficial o CS2 perde muito desempenho (e o Reflex não funciona). Instale o driver do fabricante.' $links
        } elseif ($integrada -and $temDedicada) {
            $itens += New-Item3 'Placa de vídeo' $titulo "Driver $prov $ver$txtData" 'info' 'O CS2 usa a placa dedicada. Não precisa mexer neste driver.' @()
        } elseif ($null -ne $dias -and $dias -gt 180) {
            $itens += New-Item3 'Placa de vídeo' $titulo "Driver $ver$txtData ($([math]::Floor($dias / 30)) meses)" 'aviso' 'Driver com mais de 6 meses. Os drivers novos costumam trazer correções e ganhos para o CS2. Atualize pelo app oficial.' $links
        } elseif ($null -ne $dias -and $dias -gt 60) {
            $itens += New-Item3 'Placa de vídeo' $titulo "Driver $ver$txtData" 'info' 'Driver razoavelmente recente. Vale conferir no app oficial se saiu versão nova.' $links
        } else {
            $itens += New-Item3 'Placa de vídeo' $titulo "Driver $ver$txtData" 'ok' 'Driver oficial e recente.' $links
        }
    }
    $itens += New-Item3 'Placa de vídeo' 'Se o CS2 começou a travar depois de atualizar o driver' '' 'info' 'Faça uma instalação limpa: na NVIDIA App ou no instalador da AMD, escolha "Instalação limpa". O DDU (que apaga tudo do driver antigo) só em último caso, e nunca como rotina.' @()

    # ---------- placa de rede ----------
    $ads = @(Get-AdaptadoresAtivos)
    if (-not $ads.Count) { $itens += New-Item3 'Placa de rede' 'Nenhuma placa de rede conectada' '' 'aviso' 'Conecte o cabo de rede (ou o Wi-Fi) e clique em Verificar de novo.' @() }
    foreach ($a in $ads) {
        $tipo = if ($a.WiFi) { 'Wi-Fi' } else { 'Cabo' }
        $esp.Add("Placa de rede ($tipo): $($a.Descricao) - driver $($a.VersaoDriver)")
        $txtData = if ($a.DataDriver) { " de $($a.DataDriver.ToString('dd/MM/yyyy'))" } else { '' }
        $valor = "Driver $($a.Provedor) $($a.VersaoDriver)$txtData"
        $links = @()
        if ($a.Descricao -match 'Intel|Killer') { $links += $LinksOficiais.Intel }
        if ($a.Descricao -match 'Realtek') { $links += @{ T = 'Realtek: driver de rede (site oficial)'; U = (Get-UrlBusca "$($a.Descricao) driver Windows site:realtek.com") } }
        $links += $siteFab
        $gen = $a.Provedor -match '^Microsoft'
        $anos = if ($a.DataDriver) { ((Get-Date) - $a.DataDriver).TotalDays / 365 } else { 0 }
        if ($gen) { $itens += New-Item3 'Placa de rede' "$tipo ($($a.Descricao))" $valor 'ruim' 'Driver genérico da Microsoft. O oficial costuma ser mais estável e libera mais opções (como os buffers que a Etapa 4 ajusta).' $links }
        elseif ($anos -gt 3) { $itens += New-Item3 'Placa de rede' "$tipo ($($a.Descricao))" $valor 'aviso' "Driver de $([math]::Floor($anos)) anos atrás. Driver de rede quase nunca é atualizado e às vezes resolve perda de pacotes." $links }
        else { $itens += New-Item3 'Placa de rede' "$tipo ($($a.Descricao))" $valor 'ok' 'Driver oficial e não muito antigo.' $links }
    }

    # ---------- chipset ----------
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    if ("$($cpu.Manufacturer)" -match 'AMD') {
        $pg = Get-ProgramaInstalado 'AMD Chipset Software*'
        $links = if ($notebook) { @($siteFab, $LinksOficiais.Amd) } else { @($LinksOficiais.Amd) }
        if ($pg) { $itens += New-Item3 'Chipset' 'Driver de chipset AMD (Ryzen)' "Instalado: versão $($pg.Versao)" 'ok' $("É ele que traz o gerenciamento de energia certo para os Ryzen. Vale atualizar de vez em quando: no site da AMD, escolha Chipsets e depois " + $(if ($chipsetPlaca) { "o $chipsetPlaca (o chipset da sua placa)." } else { 'o chipset da sua placa-mãe (ex.: B550).' })) $links }
        else { $itens += New-Item3 'Chipset' 'Driver de chipset AMD (Ryzen)' 'Não encontrei o AMD Chipset Software' 'aviso' $("Em processador Ryzen ele é importante: ajusta o gerenciamento de energia dos núcleos. No site da AMD, escolha Chipsets e depois " + $(if ($chipsetPlaca) { "o $chipsetPlaca (o chipset da sua placa)." } else { 'o chipset da sua placa-mãe (ex.: B550, X570, B650).' })) $links }
    } elseif ("$($cpu.Manufacturer)" -match 'Intel') {
        $pg = Get-ProgramaInstalado 'Intel*Chipset Device Software*'
        $valor = if ($pg) { "Instalado: versão $($pg.Versao)" } else { 'Instalado pelo Windows Update' }
        $itens += New-Item3 'Chipset' 'Driver de chipset Intel' $valor 'ok' 'Em Intel, o chipset quase não muda o desempenho e o Windows já instala o necessário. Só baixe se aparecer aparelho sem driver logo abaixo.' @($LinksOficiais.Intel)
    }

    # ---------- aparelhos sem driver ----------
    $sem = @()
    try { $sem = @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode = 28 OR ConfigManagerErrorCode = 1 OR ConfigManagerErrorCode = 10' -ErrorAction Stop) } catch {}
    if ($sem.Count) {
        $nomes = (@($sem | ForEach-Object { $(if ($_.Name) { "$($_.Name)" } else { "$($_.DeviceID)" }) } | Select-Object -Unique -First 6)) -join '; '
        $itens += New-Item3 'Chipset' "Aparelhos sem driver ou com erro: $($sem.Count)" $nomes 'aviso' 'Normalmente se resolve com o pacote de chipset ou os drivers do site da placa-mãe. Confira no Gerenciador de Dispositivos (os itens com ponto de exclamação amarelo).' @($siteFab)
    } else {
        $itens += New-Item3 'Chipset' 'Aparelhos sem driver' 'Nenhum' 'ok' 'Todos os aparelhos do PC têm driver.' @()
    }

    # ---------- placa-mae e BIOS ----------
    $dataBios = $null; try { if ($bios.ReleaseDate) { $dataBios = [datetime]$bios.ReleaseDate } } catch {}
    $tituloPM = if ($notebook) { "Notebook: $fabPlaca $modPlaca" } else { "Placa-mãe: $fabPlaca $modPlaca" }
    $valBios = "BIOS $("$($bios.SMBIOSBIOSVersion)".Trim())" + $(if ($dataBios) { " de $($dataBios.ToString('dd/MM/yyyy'))" } else { '' })
    $velha = $dataBios -and ((Get-Date) - $dataBios).TotalDays -gt 730
    $txtBios = 'Atualizar a BIOS só vale se a página do fabricante listar uma correção que te afete (estabilidade, compatibilidade com o processador, desempenho). Não é rotina: se a energia cair no meio da atualização, a placa pode parar de ligar.'
    if ($velha) { $txtBios = "BIOS com mais de 2 anos. Vale olhar na página do fabricante se há versão nova com melhorias de estabilidade ou desempenho. $txtBios" }
    $itens += New-Item3 'Placa-mãe e BIOS' $tituloPM $valBios $(if ($velha) { 'aviso' } else { 'info' }) $txtBios @($siteFab)
    if (-not $notebook) {
        $txtRev = if ($revPlaca) { "O Windows informa revisão $revPlaca, mas confira na própria placa." } else { 'O Windows não informa a revisão desta placa: confira na própria placa.' }
        $itens += New-Item3 'Placa-mãe e BIOS' 'Baixe só drivers e BIOS da SUA revisão de placa' "$modPlaca$(if ($revPlaca) { " · rev $revPlaca" })" 'aviso' "O mesmo modelo pode ter revisões diferentes (ex.: B550M AORUS ELITE rev 1.3 e rev 1.5), cada uma com a sua página de downloads. BIOS de outra revisão pode deixar a placa sem ligar, e driver de outra revisão pode não funcionar. $txtRev A revisão vem impressa na placa (geralmente perto dos slots de memória ou no canto inferior, como ""REV 1.3"") e na caixa. Na página do fabricante, escolha a revisão antes de baixar." @($siteFab)
    }
    $script:Especificacao3 = ($esp -join "`r`n")
    return $itens
}

function Show-Drivers3($itens) {
    $p = $ui.PainelItens3; $p.Children.Clear()
    foreach ($g in 'Placa de vídeo', 'Placa de rede', 'Chipset', 'Placa-mãe e BIOS') {
        $doGrupo = @($itens | Where-Object { $_.Grupo -eq $g })
        if (-not $doGrupo.Count) { continue }
        $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card')
        $sp = New-Object System.Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Text $g '#E6E8EE' 16 'SemiBold'))
        foreach ($it in $doGrupo) {
            $row = New-Object System.Windows.Controls.Grid; $row.Margin = '0,10,0,0'
            $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = 28; [void]$row.ColumnDefinitions.Add($c0)
            $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'; [void]$row.ColumnDefinitions.Add($c1)
            $simb = switch ($it.Cor) { 'ok' { '✓' } 'ruim' { '✗' } 'aviso' { '!' } default { 'i' } }
            [void]$row.Children.Add((New-Text $simb $Cores[$it.Cor] 16 'Bold'))
            $col = New-Object System.Windows.Controls.StackPanel; [System.Windows.Controls.Grid]::SetColumn($col, 1)
            [void]$col.Children.Add((New-Text $it.Titulo '#E6E8EE' 14 'SemiBold'))
            if ($it.Valor) { $v = New-Text $it.Valor $(if ($it.Cor -in 'ruim', 'aviso') { $Cores[$it.Cor] } else { '#9AA3B2' }) 13; $v.Margin = '0,2,0,0'; [void]$col.Children.Add($v) }
            $t = New-Text $it.Texto '#7D8594' 12; $t.Margin = '0,2,0,0'; [void]$col.Children.Add($t)
            [void]$row.Children.Add($col); [void]$sp.Children.Add($row)
        }
        $card.Child = $sp; [void]$p.Children.Add($card)
    }
    # links no final (so dos itens que pedem acao primeiro)
    $vistos = @{}; $lks = @()
    foreach ($ordem in @('ruim', 'aviso', 'info', 'ok')) {
        foreach ($it in @($itens | Where-Object { $_.Cor -eq $ordem })) { foreach ($l in $it.Links) { if (-not $vistos.ContainsKey($l.U)) { $vistos[$l.U] = 1; $lks += , @($l, $ordem) } } }
    }
    if ($lks.Count) {
        $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.BorderBrush = Brush '#F5A524'; $card.BorderThickness = '1'
        $sp = New-Object System.Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Text 'Links oficiais para baixar' '#F5A524' 16 'SemiBold'))
        [void]$sp.Children.Add((New-Text 'Os marcados com ! são os que valem a pena agora. Abrem no navegador (a pesquisa já vem pronta para o seu modelo).' '#7D8594' 12))
        foreach ($par in $lks) {
            $l = $par[0]
            $bt = New-Object System.Windows.Controls.Button
            $bt.Content = $(if ($par[1] -in 'ruim', 'aviso') { "!  $($l.T)" } else { $l.T })
            $bt.HorizontalAlignment = 'Left'; $bt.Margin = '0,8,0,0'; $bt.Tag = $l.U
            if ($par[1] -in 'ruim', 'aviso') { $bt.Style = $win.FindResource('Primario') }
            $bt.Add_Click({ param($s, $e) Open-AsUser $s.Tag; Log "Etapa 3: abriu $($s.Tag)" })
            [void]$sp.Children.Add($bt)
        }
        $card.Child = $sp; [void]$p.Children.Add($card)
    }
}

function Invoke-Verificar3 {
    $ui.BtnVerificar3.IsEnabled = $false
    $ui.TxtStatus3.Text = 'Conferindo os drivers... (leva alguns segundos)'; Pump
    try {
        $itens = @(Get-Drivers3)
        Show-Drivers3 $itens
        $nRuim = @($itens | Where-Object { $_.Cor -eq 'ruim' }).Count; $nAviso = @($itens | Where-Object { $_.Cor -eq 'aviso' }).Count
        $ui.TxtStatus3.Text = if ($nRuim + $nAviso -eq 0) { 'Tudo certo com os drivers. Pode avançar.' } else { "Encontrei $($nRuim + $nAviso) coisa(s) para olhar. Os links estão no final da lista." }
        Save-Json ([ordered]@{ Quando = (Get-Date).ToString('s'); Itens = @($itens | ForEach-Object { [ordered]@{ Grupo = $_.Grupo; Titulo = $_.Titulo; Valor = $_.Valor; Estado = $_.Cor } }) }) 'drivers.json'
        $script:Verificado3 = $true
        $script:Pontos[3].Fill = Brush $(if ($nRuim) { $Cores.ruim } elseif ($nAviso) { $Cores.aviso } else { $Cores.ok })
        Log "Etapa 3: $($itens.Count) itens, $nRuim ruins, $nAviso avisos"
    } catch {
        $ui.TxtStatus3.Text = "Não deu para conferir: $($_.Exception.Message)"
        Log "Etapa 3: $($_.Exception.Message)"
    } finally { $ui.BtnVerificar3.IsEnabled = $true }
}

function Show-ItensLista($p, $lista, $grupos) {
    $p.Children.Clear()
    foreach ($g in $grupos) {
        $doGrupo = @($lista | Where-Object { $_.Grupo -eq $g })
        if (-not $doGrupo.Count) { continue }
        $card = New-Object System.Windows.Controls.Border; $card.Style = $win.FindResource('Card')
        $sp = New-Object System.Windows.Controls.StackPanel
        $tt = New-Text $g '#E6E8EE' 16 'SemiBold'; $tt.Margin = '0,0,0,2'; [void]$sp.Children.Add($tt)
        if ($g -eq 'Rede') { [void]$sp.Children.Add((New-Text 'Ajustes da placa de rede para ping e perda de pacotes. Só aparecem os que a sua placa tem.' '#7D8594' 12)) }
        if ($g -eq 'Programas que abrem com o Windows') { [void]$sp.Children.Add((New-Text 'Nenhum vem marcado: marque só o que você não precisa que abra sozinho.' '#7D8594' 12)) }
        if ($g -eq 'Gráficos') { [void]$sp.Children.Add((New-Text 'Mudo direto no arquivo de vídeo do CS2, com cópia de segurança. Só aparecem as opções que existem no seu arquivo. O CS2 precisa estar fechado.' '#7D8594' 12)) }
        if ($g -like 'Confira no jogo*') { [void]$sp.Children.Add((New-Text 'Essas eu não mudo pelo arquivo (o valor salvo não é confiável de ler). Confira no menu do jogo.' '#7D8594' 12)) }

        foreach ($it in $doGrupo) {
            $row = New-Object System.Windows.Controls.Grid; $row.Margin = '0,12,0,0'
            $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = 34; [void]$row.ColumnDefinitions.Add($c0)
            $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'; [void]$row.ColumnDefinitions.Add($c1)
            $col = New-Object System.Windows.Controls.StackPanel
            [System.Windows.Controls.Grid]::SetColumn($col, 1)
            $linha1 = New-Object System.Windows.Controls.WrapPanel
            [void]$linha1.Children.Add((New-Text $it.Titulo '#E6E8EE' 14 'SemiBold'))

            if ($it.Info) {
                [void]$row.Children.Add((New-Text '!' $Cores[$it.Cor] 18 'Bold'))
                [void]$col.Children.Add($linha1)
                $m = New-Text $it.Motivo '#AEB5C1' 13; $m.Margin = '0,2,0,0'; [void]$col.Children.Add($m)
                [void]$row.Children.Add($col); [void]$sp.Children.Add($row)
                continue
            }

            if ($it.Tags) { foreach ($t in ($it.Tags -split ',')) { [void]$linha1.Children.Add((New-Tag $t.Trim())) } }
            [void]$col.Children.Add($linha1)
            $estado = New-Text "Agora: $($it.Antes)    →    Vai ficar: $($it.Novo)" '#9AA3B2' 13; $estado.Margin = '0,2,0,0'
            [void]$col.Children.Add($estado)
            $m = New-Text $it.Motivo '#7D8594' 12; $m.Margin = '0,2,0,0'; [void]$col.Children.Add($m)
            $st = New-Text '' '#9AA3B2' 13 'SemiBold'; $st.Margin = '0,3,0,0'; [void]$col.Children.Add($st)

            $chk = New-Object System.Windows.Controls.CheckBox
            $chk.VerticalAlignment = 'Top'; $chk.Margin = '0,3,0,0'
            if ($it.ErroLeitura) {
                $chk.IsChecked = $false; $chk.IsEnabled = $false
                $st.Text = 'Não deu para ler este item (detalhes no log.txt).'; $st.Foreground = Brush $Cores.aviso
            } elseif ($it.Ok) {
                $chk.IsChecked = $false; $chk.IsEnabled = $false
                $st.Text = '✓ Já está certo'; $st.Foreground = Brush $Cores.ok
            } elseif ($it.Hkcu -and $script:OutroUsuario) {
                $chk.IsChecked = $false; $chk.IsEnabled = $false
                $st.Text = 'Indisponível: o app foi aberto com outra conta de administrador. Entre no Windows com a conta de quem joga e abra de novo.'
                $st.Foreground = Brush $Cores.aviso
            } else {
                $chk.IsChecked = [bool]$it.Padrao
            }
            $it.Chk = $chk; $it.TxtStatus = $st; $it.TxtEstado = $estado
            [void]$row.Children.Add($chk); [void]$row.Children.Add($col)
            [void]$sp.Children.Add($row)
        }
        $card.Child = $sp; [void]$p.Children.Add($card)
    }
}

function Invoke-Verificar4($mensagemFinal = $null) {
    $ui.BtnVerificar4.IsEnabled = $false; $ui.BtnAplicar4.IsEnabled = $false
    $ui.TxtStatus4.Text = 'Verificando o PC (só leitura, nada muda)...'; Pump
    try {
        Load-Estado
        $script:OutroUsuario = Test-OutroUsuario
        $script:Itens4 = @(Build-Itens4)
        foreach ($it in $script:Itens4) {
            if ($it.Info) { continue }
            try { $r = & $it.Ler $it; $it.Antes = $r.Atual; $it.Novo = $r.Novo; $it.Ok = [bool]$r.Ok }
            catch { $it.ErroLeitura = $true; $it.Antes = '?'; $it.Novo = '?'; Log "Etapa4 ler $($it.Id): $($_.Exception.Message)" }
        }
        Show-Itens4
        $pend = @($script:Itens4 | Where-Object { -not $_.Info -and -not $_.Ok -and -not $_.ErroLeitura }).Count
        $ui.TxtStatus4.Text = if ($mensagemFinal) { $mensagemFinal } else { "Verificação concluída: $pend item(ns) podem melhorar. Confira, marque o que quiser e clique em ""Aplicar selecionados""." }
        $script:Verificado4 = $true
        $ui.BtnAplicar4.IsEnabled = $true
    } catch {
        Log "Etapa4 verificar: $($_.Exception.Message)"
        $ui.TxtStatus4.Text = "Erro ao verificar: $($_.Exception.Message)"
    }
    $ui.BtnVerificar4.IsEnabled = $true
    $ui.BtnVerificar4.Content = 'Verificar de novo'
}

function Show-AntesDepois($sel, $painel, $scroll) {
    $card = New-Object System.Windows.Controls.Border
    $card.Style = $win.FindResource('Card'); $card.BorderBrush = Brush '#3FB950'; $card.BorderThickness = '1'
    $sp = New-Object System.Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text 'Antes e depois' '#3FB950' 16 'SemiBold'))
    $g = New-Object System.Windows.Controls.Grid; $g.Margin = '0,8,0,0'
    foreach ($w in @('2*', '1.3*', '1.3*')) { $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = $w; [void]$g.ColumnDefinitions.Add($cd) }
    $linhas = @(, @('Item', 'Antes', 'Depois')) + @($sel | ForEach-Object { , @($_.Titulo, $_.Antes, $(if ($_.Aplicado) { $_.Depois } else { 'não aplicado (erro)' })) })
    $r = 0
    foreach ($l in $linhas) {
        $rd = New-Object System.Windows.Controls.RowDefinition; $rd.Height = 'Auto'; [void]$g.RowDefinitions.Add($rd)
        for ($c = 0; $c -lt 3; $c++) {
            $cor = if ($r -eq 0) { '#7D8594' } elseif ($c -eq 2) { '#E6E8EE' } else { '#AEB5C1' }
            $tb = New-Text "$($l[$c])" $cor 13 $(if ($r -eq 0) { 'SemiBold' } else { 'Normal' }); $tb.Margin = '0,3,12,3'
            [System.Windows.Controls.Grid]::SetRow($tb, $r); [System.Windows.Controls.Grid]::SetColumn($tb, $c)
            [void]$g.Children.Add($tb)
        }
        $r++
    }
    [void]$sp.Children.Add($g); $card.Child = $sp
    $painel.Children.Insert(0, $card)
    $scroll.ScrollToTop()
}

function Set-Botoes4($ligado) {
    $ui.BtnAplicar4.IsEnabled = $ligado; $ui.BtnVerificar4.IsEnabled = $ligado; $ui.BtnDesfazer4.IsEnabled = $ligado
}

function Invoke-Aplicar4 {
    $sel = @($script:Itens4 | Where-Object { -not $_.Info -and $_.Chk -and $_.Chk.IsEnabled -and $_.Chk.IsChecked })
    if (-not $sel.Count) { Say 'Nenhum item marcado.'; return }

    $avisos = @()
    if ($sel | Where-Object { $_.Tags -match 'Internet' }) { $avisos += '• A internet vai cair por alguns segundos (a placa de rede reinicia).' }
    if ($sel | Where-Object { $_.Tags -match 'Tela' })     { $avisos += '• A tela vai piscar ao mudar o Hz do monitor.' }
    if ($sel | Where-Object { $_.Tags -match 'Reiniciar' }) { $avisos += '• Alguns itens só valem depois de reiniciar o PC.' }
    $temRede = [bool]($sel | Where-Object { $_.Id -like 'rede-*' })
    $medir = $temRede -and [bool]$ui.ChkTesteRede4.IsChecked
    $carga = [bool]$ui.ChkCarga4.IsChecked
    if ($medir) { $avisos += '• Vou medir a rede antes e depois dos ajustes (cerca de 1 minuto cada). Evite downloads e vídeos nesse tempo.' }
    $txt = "Vou aplicar $($sel.Count) item(ns), um por vez:`n`n" + (($sel | ForEach-Object { "• $($_.Titulo)" }) -join "`n")
    if ($avisos.Count) { $txt += "`n`nAtenção:`n" + ($avisos -join "`n") }
    $txt += "`n`nAntes, crio um ponto de restauração do Windows. Tudo pode ser desfeito pelo botão ""Desfazer etapa 4"".`n`nPosso começar?"
    if (-not (Ask $txt 'Aplicar etapa 4')) { return }

    Set-Botoes4 $false
    $ui.Progresso4.Maximum = $sel.Count + 1; $ui.Progresso4.Value = 0; $ui.Progresso4.Visibility = 'Visible'

    if (-not $script:PontoCriado) {
        $ui.TxtStatus4.Text = 'Criando ponto de restauração do Windows (pode levar até 1 minuto)...'; Pump
        try { New-PontoRestauracao; $script:PontoCriado = $true; Log 'Ponto de restauracao criado' }
        catch {
            Log "Ponto de restauracao: $($_.Exception.Message)"
            $seguir = Ask ("Não consegui criar o ponto de restauração do Windows.`n($($_.Exception.Message))`n`n" +
                           "Normalmente é porque a ""Proteção do sistema"" está desligada. O botão ""Desfazer etapa 4"" do app continua funcionando.`n`nContinuar mesmo assim?") 'Ponto de restauração'
            if (-not $seguir) {
                $ui.TxtStatus4.Text = 'Cancelado. Nada foi alterado.'
                $ui.Progresso4.Visibility = 'Collapsed'; Set-Botoes4 $true
                return
            }
        }
    }
    $ui.Progresso4.Value = 1
    $redeAntes = $null; $redeDepois = $null
    if ($medir) {
        try { $redeAntes = Test-Rede 'Teste ANTES' $carga; Save-Json $redeAntes 'rede-antes.json' }
        catch { Log "Teste antes: $($_.Exception.Message)" }
    }
    $script:ReiniciarRede = @{}
    $i = 0; $feitos = 0; $erros = 0; $reiniciar = $false
    foreach ($it in $sel) {
        $i++
        $ui.TxtStatus4.Text = "Aplicando $i de $($sel.Count): $($it.Titulo)"
        $it.TxtStatus.Text = 'Aplicando...'; $it.TxtStatus.Foreground = Brush '#F5A524'; Pump
        Start-Sleep -Milliseconds 350
        try {
            & $it.Aplicar $it
            $it.Aplicado = $true; $feitos++
            if ($it.Tags -match 'Reiniciar') { $reiniciar = $true }
            $it.TxtStatus.Text = '✓ Feito'; $it.TxtStatus.Foreground = Brush $Cores.ok
            $it.Chk.IsEnabled = $false
            Log "Etapa4 aplicado: $($it.Id)"
        } catch {
            $erros++
            $it.TxtStatus.Text = "Não deu: $($_.Exception.Message)"; $it.TxtStatus.Foreground = Brush $Cores.ruim
            Log "Etapa4 ERRO $($it.Id): $($_.Exception.Message)"
        }
        $ui.Progresso4.Value += 1; Pump
    }

    if ($script:ReiniciarRede.Count) {
        $ui.TxtStatus4.Text = 'Reiniciando a placa de rede (a internet volta em alguns segundos)...'; Pump
        foreach ($n in @($script:ReiniciarRede.Keys)) { try { Restart-NetAdapter -Name $n -Confirm:$false } catch { Log "Restart-NetAdapter ${n}: $($_.Exception.Message)" } }
    }

    foreach ($it in $sel) {
        try {
            $r = & $it.Ler $it; $it.Depois = $r.Atual
            if ($it.Aplicado) { $it.TxtEstado.Text = "Antes: $($it.Antes)    →    Agora: $($r.Atual)"; Add-Alteracao 4 $it.Titulo $it.Antes $r.Atual }
        } catch { $it.Depois = '?' }
    }
    Show-AntesDepois $sel $ui.PainelItens4 $ui.ScrollItens4

    if ($medir -and $redeAntes) {
        $ui.TxtStatus4.Text = 'Esperando a internet voltar para o teste DEPOIS...'; Pump
        if (Wait-Rede) {
            try { $redeDepois = Test-Rede 'Teste DEPOIS' $carga; Save-Json $redeDepois 'rede-depois.json' } catch { Log "Teste depois: $($_.Exception.Message)" }
        } else { Log 'Teste depois: internet nao voltou em 30 s' }
        if ($redeDepois) { Show-TesteRede $redeAntes $redeDepois 'Antes' 'Depois' }
        else { Say 'A internet demorou para voltar e não deu para fazer o teste DEPOIS agora. Espere um pouco e clique em "Testar rede agora": ele compara com o teste ANTES que ficou salvo.' }
    }

    $ui.Progresso4.Visibility = 'Collapsed'
    $ui.TxtStatus4.Text = "Pronto: $feitos aplicado(s)" + $(if ($erros) { ", $erros com erro (o motivo aparece no item)" } else { '' }) + '.' + $(if ($reiniciar) { ' Reinicie o PC para todos os itens valerem.' } else { '' })
    Set-Botoes4 $true
    if ($feitos) { $script:Pontos[4].Fill = Brush $Cores.ok }
    if ($reiniciar) { Say "Alguns itens só passam a valer depois de reiniciar o PC.`n`nReinicie quando terminar de usar o app." }
}

function Invoke-Desfazer4 {
    Load-Estado
    $bs = @($script:Backups | Where-Object { $_.Etapa -eq 4 })
    if (-not $bs.Count) { Say 'Não há nada da etapa 4 para desfazer.'; return }
    if (-not (Ask "Desfazer TODAS as alterações da etapa 4 ($($bs.Count) ajuste(s))?`n`nTudo volta exatamente como estava antes do app. Se mexeu na placa de rede, a internet cai por alguns segundos." 'Desfazer etapa 4')) { return }

    Set-Botoes4 $false
    $ui.TxtStatus4.Text = 'Desfazendo...'; Pump
    $redes = @{}; $erros = 0
    for ($i = $bs.Count - 1; $i -ge 0; $i--) {
        $b = $bs[$i]
        try {
            switch ($b.Tipo) {
                'reg' { Restore-Reg $b }
                'power' {
                    if ($b.Antigo) { powercfg /setactive $b.Antigo | Out-Null }
                    if ($b.Criado) { powercfg -delete $b.Criado | Out-Null }
                }
                'net' {
                    $a = Get-NetAdapter | Where-Object { "$($_.InterfaceGuid)" -eq $b.Guid } | Select-Object -First 1
                    $pp = if ($a) { Get-PropRede $a.Name $b.Keyword } else { $null }
                    if ($pp) { $pp | Set-NetAdapterAdvancedProperty -RegistryValue @("$($b.Valor)" -split ',') -NoRestart; $redes[$a.Name] = $true }
                }
                'netpm' {
                    $a = Get-NetAdapter | Where-Object { "$($_.InterfaceGuid)" -eq $b.Guid } | Select-Object -First 1
                    if ($a) { try { Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice $b.Valor -NoRestart; $redes[$a.Name] = $true } catch { Log "netpm ignorado: $($_.Exception.Message)" } }
                }
                'display' { [void][Cs2BoostTela]::MudarHz($b.Saida, [int]$b.HzAntigo) }
            }
            [void]$script:Backups.Remove($b)
        } catch { $erros++; Log "Desfazer $($b.Tipo) $($b.Chave): $($_.Exception.Message)" }
    }
    foreach ($n in @($redes.Keys)) { try { Restart-NetAdapter -Name $n -Confirm:$false } catch { Log "Restart-NetAdapter ${n}: $($_.Exception.Message)" } }
    Save-Estado
    $script:Pontos[4].Fill = Brush '#3A404C'
    $msg = if ($erros) { "Desfeito, mas $erros ajuste(s) não voltaram (veja o log.txt)." } else { 'Tudo da etapa 4 voltou como estava. Reinicie o PC para garantir.' }
    Log "Etapa4 desfeita. Erros: $erros"
    Invoke-Verificar4 $msg
    Set-Botoes4 $true
}

$ui.BtnVerificar4.Add_Click({ Invoke-Verificar4 })
$ui.BtnAplicar4.Add_Click({ Invoke-Aplicar4 })
$ui.BtnDesfazer4.Add_Click({ Invoke-Desfazer4 })
$ui.BtnTesteRede4.Add_Click({ Invoke-TesteRede4 })
$ui.BtnAvancar4.Add_Click({ $ui.ListaEtapas.SelectedIndex = 4 })
$ui.BtnVerificar3.Add_Click({ Invoke-Verificar3 })
$ui.BtnVerificar6.Add_Click({ Invoke-Verificar6 })
$ui.BtnAbrirNv6.Add_Click({ Open-PainelNvidia })
$ui.BtnAvancar6.Add_Click({ $ui.ListaEtapas.SelectedIndex = 6 })
$ui.BtnVerificar5.Add_Click({ Invoke-Verificar5 })
$ui.CmbConta5.Add_SelectionChanged({
    if ($script:MontandoConta5 -or $ui.CmbConta5.SelectedIndex -lt 0) { return }
    $ct = @($script:ContasSteam)[$ui.CmbConta5.SelectedIndex]
    try { [IO.File]::WriteAllText($ContaPrefArq, "$($ct.Id64)") } catch {}
    Log "Etapa5: conta escolhida $($ct.Nome)"
    Invoke-Verificar5 "Conta $($ct.Apelido) escolhida: é ela que entra sozinha quando o app abrir a Steam."
})
$ui.BtnAplicar5.Add_Click({ Invoke-Aplicar5 })
$ui.BtnDesfazer5.Add_Click({ Invoke-Desfazer5 })
$ui.ChkCondebug5.Add_Click({ if ($script:Cfg5) { $script:Analise5 = Get-AnaliseOpcoes $script:Cfg5.Opcoes ([bool]$ui.ChkCondebug5.IsChecked); Show-Etapa5; $ui.BtnAplicar5.IsEnabled = ($script:Analise5.Nova -ne $script:Cfg5.Opcoes) } })
$ui.RbManual5.Add_Checked({ $ui.BtnAplicar5.Content = 'Copiar a linha e abrir a Steam' })
$ui.RbAuto5.Add_Checked({ $ui.BtnAplicar5.Content = 'Aplicar a linha nova' })
$ui.BtnAvancar5.Add_Click({ $ui.ListaEtapas.SelectedIndex = 5 })
$ui.BtnCopiar3.Add_Click({
    if (-not $script:Especificacao3) { Invoke-Verificar3 }
    try { [System.Windows.Clipboard]::SetText($script:Especificacao3); $ui.TxtStatus3.Text = "Copiado! Cole (Ctrl+V) no site do fabricante ou numa conversa:`n$($script:Especificacao3)" } catch { $ui.TxtStatus3.Text = "Não deu para copiar: $($_.Exception.Message)" }
})
$ui.BtnAvancar3.Add_Click({ $ui.ListaEtapas.SelectedIndex = 3 })

# =====================================================================
#  ETAPA 7 - interface
# =====================================================================
$script:Verificado7 = $false

function Set-Botoes7($ligado) {
    $ui.BtnAplicar7.IsEnabled = $ligado; $ui.BtnVerificar7.IsEnabled = $ligado; $ui.BtnDesfazer7.IsEnabled = $ligado
}

function Invoke-Verificar7($mensagemFinal = $null) {
    $ui.BtnVerificar7.IsEnabled = $false; $ui.BtnAplicar7.IsEnabled = $false
    $ui.TxtStatus7.Text = 'Lendo as configurações do CS2 (só leitura, nada muda)...'; Pump
    try {
        Load-Estado
        $script:Escolha43 = [bool]$ui.Rb43.IsChecked
        $script:Itens7 = @(Build-Itens7)
        foreach ($it in $script:Itens7) {
            if ($it.Info) { continue }
            try { $r = & $it.Ler $it; $it.Antes = $r.Atual; $it.Novo = $r.Novo; $it.Ok = [bool]$r.Ok }
            catch { $it.ErroLeitura = $true; $it.Antes = '?'; $it.Novo = '?'; Log "Etapa7 ler $($it.Id): $($_.Exception.Message)" }
        }
        Show-ItensLista $ui.PainelItens7 $script:Itens7 @('Gráficos', 'Autoexec', 'Confira no jogo (Configurações > Vídeo)')
        $ui.BtnJogar43.Visibility = $(if ($script:Escolha43) { 'Visible' } else { 'Collapsed' })
        $pend = @($script:Itens7 | Where-Object { -not $_.Info -and -not $_.Ok -and -not $_.ErroLeitura }).Count
        $arq = if ($script:VideoArq) { " Arquivo: $script:VideoArq" } else { '' }
        $ui.TxtStatus7.Text = if ($mensagemFinal) { $mensagemFinal } else { "Verificação concluída: $pend item(ns) podem melhorar.$arq" }
        $script:Verificado7 = $true
        $ui.BtnAplicar7.IsEnabled = $true
    } catch {
        Log "Etapa7 verificar: $($_.Exception.Message)"
        $ui.TxtStatus7.Text = "Erro ao verificar: $($_.Exception.Message)"
    }
    $ui.BtnVerificar7.IsEnabled = $true
    $ui.BtnVerificar7.Content = 'Verificar de novo'
}

function Wait-Cs2Fechado {
    while (Get-Process cs2 -ErrorAction SilentlyContinue) {
        if (-not (Ask "O CS2 está aberto.`n`nFeche o jogo antes: ao sair, o CS2 regrava as próprias configurações e desfaria as mudanças.`n`nJá fechou? (Sim = conferir de novo, Não = cancelar)" 'Feche o CS2')) { return $false }
    }
    return $true
}

function Invoke-Aplicar7 {
    $sel = @($script:Itens7 | Where-Object { -not $_.Info -and $_.Chk -and $_.Chk.IsEnabled -and $_.Chk.IsChecked })
    if (-not $sel.Count) { Say 'Nenhum item marcado.'; return }
    if (-not (Wait-Cs2Fechado)) { return }
    $txt = "Vou aplicar $($sel.Count) item(ns):`n`n" + (($sel | ForEach-Object { "• $($_.Titulo)" }) -join "`n") +
           "`n`nAntes, guardo uma cópia dos arquivos do CS2. Tudo volta pelo botão ""Desfazer etapa 7"".`n`nPosso começar?"
    if (-not (Ask $txt 'Aplicar etapa 7')) { return }

    Set-Botoes7 $false
    $video = @($sel | Where-Object { $_.Id -like 'video-*' })
    $outros = @($sel | Where-Object { $_.Id -notlike 'video-*' })
    $feitos = 0; $erros = 0

    if ($video.Count) {
        try {
            $ui.TxtStatus7.Text = 'Guardando cópia do arquivo de vídeo do CS2...'; Pump
            Backup-Arquivo 7 'video' $script:VideoArq
            $script:Texto7 = [IO.File]::ReadAllText($script:VideoArq)
            $i = 0
            foreach ($it in $video) {
                $i++
                $ui.TxtStatus7.Text = "Ajustando $i de $($video.Count): $($it.Titulo)"; $it.TxtStatus.Text = 'Ajustando...'; $it.TxtStatus.Foreground = Brush '#F5A524'; Pump
                Start-Sleep -Milliseconds 250
                & $it.Aplicar $it
            }
            [IO.File]::WriteAllText($script:VideoArq, $script:Texto7, $Utf8SemBom)
            foreach ($it in $video) { $it.Aplicado = $true; $feitos++; $it.TxtStatus.Text = '✓ Feito'; $it.TxtStatus.Foreground = Brush $Cores.ok; $it.Chk.IsEnabled = $false }
            Log "Etapa7: cs2_video.txt gravado ($($video.Count) itens)"
        } catch {
            $erros += $video.Count
            foreach ($it in $video) { $it.TxtStatus.Text = "Não deu: $($_.Exception.Message)"; $it.TxtStatus.Foreground = Brush $Cores.ruim }
            Log "Etapa7 ERRO video: $($_.Exception.Message)"
        }
    }
    foreach ($it in $outros) {
        $ui.TxtStatus7.Text = "Aplicando: $($it.Titulo)"; $it.TxtStatus.Text = 'Aplicando...'; $it.TxtStatus.Foreground = Brush '#F5A524'; Pump
        try { & $it.Aplicar $it; $it.Aplicado = $true; $feitos++; $it.TxtStatus.Text = '✓ Feito'; $it.TxtStatus.Foreground = Brush $Cores.ok; $it.Chk.IsEnabled = $false; Log "Etapa7 aplicado: $($it.Id)" }
        catch { $erros++; $it.TxtStatus.Text = "Não deu: $($_.Exception.Message)"; $it.TxtStatus.Foreground = Brush $Cores.ruim; Log "Etapa7 ERRO $($it.Id): $($_.Exception.Message)" }
    }

    foreach ($it in $sel) {
        try { $r = & $it.Ler $it; $it.Depois = $r.Atual; if ($it.Aplicado) { $it.TxtEstado.Text = "Antes: $($it.Antes)    →    Agora: $($r.Atual)"; Add-Alteracao 7 $it.Titulo $it.Antes $r.Atual } } catch { $it.Depois = '?' }
    }
    Show-AntesDepois $sel $ui.PainelItens7 $ui.ScrollItens7
    $ui.TxtStatus7.Text = "Pronto: $feitos aplicado(s)" + $(if ($erros) { ", $erros com erro (o motivo aparece no item)" } else { '' }) + '. Agora confira os itens do grupo "Confira no jogo".'
    Set-Botoes7 $true
    if ($feitos) { $script:Pontos[7].Fill = Brush $Cores.ok }
}

function Invoke-Desfazer7 {
    Load-Estado
    $bs = @($script:Backups | Where-Object { $_.Etapa -eq 7 })
    if (-not $bs.Count) { Say 'Não há nada da etapa 7 para desfazer.'; return }
    if (-not (Wait-Cs2Fechado)) { return }
    if (-not (Ask "Voltar os arquivos do CS2 (vídeo e autoexec) como estavam antes do app?" 'Desfazer etapa 7')) { return }
    $erros = 0
    for ($i = $bs.Count - 1; $i -ge 0; $i--) {
        $b = $bs[$i]
        try { if ($b.Tipo -eq 'file') { Restore-Arquivo $b }; [void]$script:Backups.Remove($b) }
        catch { $erros++; Log "Desfazer7 $($b.Chave): $($_.Exception.Message)" }
    }
    Save-Estado
    $script:Pontos[7].Fill = Brush '#3A404C'
    Log "Etapa7 desfeita. Erros: $erros"
    Invoke-Verificar7 $(if ($erros) { "Desfeito, mas $erros arquivo(s) não voltaram (veja o log.txt)." } else { 'Os arquivos do CS2 voltaram como estavam.' })
}

$ui.BtnVerificar7.Add_Click({ Invoke-Verificar7 })
$ui.BtnAplicar7.Add_Click({ Invoke-Aplicar7 })
$ui.BtnDesfazer7.Add_Click({ Invoke-Desfazer7 })
$ui.BtnJogar43.Add_Click({ Invoke-Jogar43 })
$ui.BtnRestaurarRes.Add_Click({
    foreach ($l in [Cs2BoostTela]::Monitores()) { [void][Cs2BoostTela]::Restaurar(($l -split '\|')[0]) }
    $ui.TxtStatus7.Text = 'Resolução normal restaurada em todos os monitores.'
})
$ui.Rb43.Add_Checked({ if ($script:Verificado7) { Invoke-Verificar7 } })
$ui.RbNativa.Add_Checked({ if ($script:Verificado7) { Invoke-Verificar7 } })
$ui.BtnAvancar7.Add_Click({ $ui.ListaEtapas.SelectedIndex = 7 })

# =====================================================================
#  ETAPA 9 - interface
# =====================================================================
$ui.BtnGerar9.Add_Click({ Invoke-Gerar9 })
$ui.BtnAbrir9.Add_Click({ $f = Join-Path $ResultDir 'relatorio.html'; if (Test-Path $f) { Open-AsUser $f } else { Say 'Ainda não há relatório. Clique em "Gerar relatório".' } })
$ui.BtnClaude9.Add_Click({
    try { $r = if ($script:UltimoRelatorio) { $script:UltimoRelatorio } else { New-RelatorioHtml } }
    catch { Log "Claude9: $($_.Exception.Message)"; Say "Não deu para montar o resumo: $($_.Exception.Message)" 'Warning'; return }
    Send-ToClaude ("Estou usando o Boost Performance CS2, um app que otimiza o PC para o Counter-Strike 2. Abaixo está o relatório do meu PC depois das otimizações.`n`n" +
        "Me explique de forma simples: o que mais ajudou, o que ainda limita meu desempenho e o que vale fazer em seguida (inclusive na BIOS ou comprando algo), em ordem de prioridade.`n`n" + (Get-RelatorioTexto $r))
})
$ui.BtnPasta9.Add_Click({ Open-AsUser $ResultDir })
if (Test-Path (Join-Path $ResultDir 'relatorio.html')) { $ui.BtnAbrir9.IsEnabled = $true }

# preferencia de resolucao (4:3) lembrada entre uma abertura e outra
$Pref43 = Join-Path $AppDir 'resolucao-43.txt'
if (Test-Path $Pref43) { $ui.Rb43.IsChecked = $true } else { $ui.RbNativa.IsChecked = $true }
$ui.Rb43.Add_Checked({ try { Set-Content $Pref43 '1' } catch {} })
$ui.RbNativa.Add_Checked({ Remove-Item $Pref43 -ErrorAction SilentlyContinue })


# =====================================================================
#  ETAPAS 2 e 8 - interface
# =====================================================================
$script:BenchEtapa = 2
$ui.BtnRodarB.Add_Click({ Invoke-Benchmark })
$ui.BtnTerminouB.Add_Click({ $script:BenchTerminou = $true })
$ui.BtnCancelarB.Add_Click({ $script:BenchCancelar = $true })
$ui.RbDepois.Add_Checked({ if ($script:BenchEtapa -eq 8) { $script:BenchModo = 'depois' } })
$ui.RbIntermediario.Add_Checked({ if ($script:BenchEtapa -eq 8) { $script:BenchModo = 'intermediario' } })
$ui.BtnAvancarB.Add_Click({ $ui.ListaEtapas.SelectedIndex = $(if ($script:BenchEtapa -eq 2) { 2 } else { 8 }) })
$ui.BtnClaudeB.Add_Click({
    try {
        $r = New-RelatorioHtml
        Send-ToClaude ("Estou usando o Boost Performance CS2, um app que otimiza o PC para o Counter-Strike 2. Rodei o benchmark (mapa CS2 FPS BENCHMARK da Oficina) antes e depois das otimizações.`n`n" +
            "Me explique de forma simples: quanto melhorou e se a diferença é real ou variação normal, se o gargalo mudou (processador x placa de vídeo) e o que ainda vale fazer, em ordem de prioridade.`n`n" +
            (Get-RelatorioTexto $r))
    } catch { Log "ClaudeB: $($_.Exception.Message)"; Say "Não deu para montar o resumo: $($_.Exception.Message)" 'Warning' }
})

$win.Dispatcher.Add_UnhandledException({
    param($origem, $ev)
    Log "ERRO (app continua aberto): $($ev.Exception.Message)"
    Say "Algo deu errado nessa ação, mas o app continua aberto:`n$($ev.Exception.Message)`n`nDetalhes em: $LogFile" 'Warning'
    $ev.Handled = $true
})

try {
    [void]$win.ShowDialog()
} catch {
    Log "ERRO FATAL: $($_.Exception.Message)"
    Say "O Boost Performance CS2 encontrou um erro e precisa fechar:`n$($_.Exception.Message)`n`nDetalhes em: $LogFile" 'Error'
}
