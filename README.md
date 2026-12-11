# Boost Performance CS2

Assistente em etapas que deixa o PC pronto para o **Counter-Strike 2**: mede o FPS antes, ajusta o que realmente faz diferença e mede de novo depois. Feito para quem não entende de configuração: cada ajuste vem com o motivo, nada é aplicado sem você clicar e tudo pode ser desfeito.

**[⬇ Baixar a última versão (Releases)](https://github.com/danpaulino/boost-performance-cs2/releases/latest)**

---

## O que ele faz

| Etapa | O que acontece |
|---|---|
| **1. Diagnóstico** | Lê o PC inteiro (processador, vídeo, memória e XMP/dual channel, placa-mãe, discos, monitor, rede, programas, requisitos da FACEIT) e aponta os gargalos. Só leitura. |
| **2. Benchmark "antes"** | Abre o CS2 direto no mapa *CS2 FPS BENCHMARK* da Oficina e mede FPS médio, 1% low, 0,1% low, tempo por quadro e o gargalo (processador ou placa de vídeo), com o PresentMon da Intel. |
| **3. Drivers** | Confere vídeo, rede, chipset, aparelhos sem driver, placa-mãe e BIOS, e entrega os links oficiais. Não instala nada. |
| **4. Windows e rede** | Plano de energia, Modo de Jogo, gravação da Game Bar, agendamento de GPU, programas na inicialização, Hz do monitor e ajustes da placa de rede. Cria ponto de restauração e mede a rede antes e depois. |
| **5. Steam** | Limpa as opções de inicialização do CS2 (tira parâmetros antigos do CS:GO e os que atrapalham, como `-threads` e `-high`). |
| **6. Painel NVIDIA** | Lê o perfil do CS2 no driver e mostra o que mudar no Painel de Controle NVIDIA. Só leitura. |
| **7. Gráficos do CS2** | Ajusta os gráficos para FPS sem perder visibilidade e instala o autoexec com o limite de FPS certo para o seu monitor. |
| **8. Benchmark "depois"** | O mesmo teste da etapa 2, com o ganho em números e porcentagem. |
| **9. Relatório** | Página com antes e depois, tudo o que mudou e o que ainda vale fazer na BIOS. |

Nas etapas 1, 8 e 9, o botão **Analisar com o Claude** abre uma conversa com todos os dados para uma análise personalizada.

## Seguro para VAC e FACEIT

- Não injeta nada no CS2 e não mexe nos arquivos do jogo com ele aberto.
- **Não desliga** antivírus, Windows Update, integridade de memória, Secure Boot, TPM nem mitigações do processador (proteções que a FACEIT exige).
- Não usa "tweaks milagrosos" sem comprovação (HPET, timer resolution, prioridade forçada, limpeza de memória etc.).
- Tudo o que muda fica guardado: cada etapa tem o botão **Desfazer**.

## Como usar

1. Baixe o `Boost Performance CS2_v.NN.exe` em [Releases](https://github.com/danpaulino/boost-performance-cs2/releases/latest).
2. Dê dois cliques e aceite o pedido de administrador.
3. Siga as etapas na ordem.

> **"O Windows protegeu o computador"?** O app ainda não tem assinatura digital. Clique em **Mais informações** → **Executar assim mesmo**. O código está todo aqui no repositório para quem quiser conferir.

Requisitos: Windows 10 ou 11, Steam e CS2 instalados.

## Estrutura do repositório

```
src/        app (PowerShell + WPF), LEIA-ME e atalho .cmd
launcher/   lançador .exe (C#) e ícone
build/      scripts que geram o .exe (Windows: build.ps1 · Linux/macOS: build.sh)
```

### Gerar o .exe

No Windows (usa o compilador que já vem com o .NET Framework 4):

```powershell
powershell -ExecutionPolicy Bypass -File build\build.ps1
```

O resultado fica em `dist\`. O `.exe` leva o app dentro de si, extrai para `%LOCALAPPDATA%\BoostPerformanceCS2\app\` e abre com o PowerShell do Windows.

## Créditos

Criado por **DNL** · [Perfil da Steam](https://steamcommunity.com/id/danninu/)

Gostou? Envie seu feedback no meu [Perfil da Steam](https://steamcommunity.com/id/danninu/) ou apoie o desenvolvimento com uma [Skin de CS](https://steamcommunity.com/tradeoffer/new/?partner=41819036&token=cgl2ahhk).

Usa o [PresentMon](https://github.com/GameTechDev/PresentMon) (Intel, licença MIT), baixado só com a sua confirmação, e o mapa [CS2 FPS BENCHMARK](https://steamcommunity.com/sharedfiles/filedetails/?id=3240880604) da Oficina da Steam.
