# Skate 3 for R36S (v0.2)

An unofficial Windows/WSL builder for Skate 3 on the R36S, based on [skate-3-vita](https://github.com/irolup/skate-3-vita). You supply your own Skate 3 Xbox 360 ISO. No game files or game data are included.

## What's new in v0.2

* Optional DLC maps, listed in the Challenge Map and under Parks
* The character creator has everything unlocked
* Some UI Fixes
* Custom Controls!

## What you need

* Windows 10 (version 2004 or newer) or Windows 11
* Your own Skate 3 Xbox 360 ISO
* An internet connection and 25gb+ of free space
* An R36S and its SD card (tested on dArkOSRE)

## Build

1. Download the ZIP for this version and extract all of it into a new folder.
2. Double-click `Skate3-MakePort.bat`.
3. If it installs WSL/Ubuntu, restart if asked, create your Ubuntu username and password, then run the `.bat` again.
4. Pick your ISO, Quick or Full, whether to delete temporary files, your DLC folder (optional) and where to save.
5. Keep the window open until it says Done. If it stops, run it again to continue.

Quick builds the Start Park for a first try. Full adds more of the game, including more areas, characters and audio.

Note for Quick builds: the sound is broken and makes a bad noise. This is expected, not a bug. Do a Full build to get proper audio.

## Install

Copy `Skate 3.sh` and the `skate3` folder from `Skate 3 Port` into `roms/ports/` (or `roms2/ports/`) on your SD card. Restart EmulationStation and launch Skate 3 from Ports.

## DLC maps (optional)

Use your own original Xbox 360 DLC packages (title ID `454108E6`). Put them in a folder whose name starts with `Skate\_3\_DLC` next to your ISO, or pick the folder when asked. Content already unpacked by Xenia will not work. To add DLC later, run the builder again.

## Controls

Edit `ports/skate3/controls.txt` in Notepad. Instructions are included at the top of the file. If you customize it, save a copy before updating so you can keep your layout.

## Updating or going back a version

1. Back up `ports/skate3/skatevita` (saves and settings) from the SD card.
2. Clear the builder's work folder so files from another version can't get mixed in. In PowerShell:

```powershell
   wsl -d Ubuntu -e bash -lc "rm -rf \\\~/skate"
   ```

3. Download the version you want from the Releases page and build it.

## Help

If the game won't start, send `ports/skate3/log.txt`. If the builder stops, send the last lines in its window or `Skate3-MakePort-error.log` from your Desktop. Check logs for your PC name and username before posting them publicly.

## Legal

This project is not affiliated with or endorsed by Electronic Arts. Do not share ISOs or game data, including your finished build. See `LICENSE` and the source folder's `PROVENANCE.md` for licensing and credits.




Skate 3 para R36S (v0.2)
Um compilador não oficial no Windows/WSL para rodar o Skate 3 no R36S, baseado no skate-3-vita. Você precisa fornecer o seu próprio arquivo ISO do Skate 3 para Xbox 360. Nenhum arquivo ou dado do jogo vem incluído.

Novidades da v0.2
Mapas de DLC opcionais, exibidos no Mapa de Desafios e na aba Parques

Criador de personagem com tudo desbloqueado

Algumas correções de interface

Controles personalizados!

O que você vai precisar
Windows 10 (versão 2004 ou superior) ou Windows 11

Seu próprio ISO do Skate 3 para Xbox 360

Conexão com a internet e pelo menos 25 GB de espaço livre

Um R36S e o cartão SD dele (testado no dArkOSRE)

Como compilar
Baixe o arquivo ZIP desta versão e extraia todo o conteúdo para uma pasta nova.

Dê um clique duplo em Skate3-MakePort.bat.

Caso ele instale o WSL/Ubuntu, reinicie o computador se for solicitado, crie seu nome de usuário e senha do Ubuntu e execute o arquivo .bat novamente.

Escolha o seu ISO, o modo Quick (Rápido) ou Full (Completo), se deseja apagar os arquivos temporários, a pasta de DLC (opcional) e onde salvar o resultado.

Deixe a janela aberta até aparecer Done. Se o processo parar no meio do caminho, execute novamente para continuar de onde parou.

O modo Quick compila apenas o Start Park para um primeiro teste. Já o modo Full inclui mais conteúdo do jogo, como novas áreas, personagens e áudio.

Aviso sobre builds Quick: o som fica com falhas e faz ruídos estranhos. Isso é esperado, não é um bug. Faça uma build Full para ter áudio funcionando corretamente.

Instalação
Copie Skate 3.sh e a pasta skate3 de dentro de Skate 3 Port para roms/ports/ (ou roms2/ports/) no seu cartão SD. Reinicie o EmulationStation e abra o Skate 3 pelo menu Ports.

Mapas de DLC (opcional)
Use seus próprios pacotes originais de DLC do Xbox 360 (Title ID 454108E6). Coloque-os em uma pasta cujo nome comece com Skate_3_DLC ao lado do seu ISO, ou selecione a pasta quando o compilador pedir. Arquivos já extraídos/descompactados pelo Xenia não funcionam. Para adicionar DLCs depois, basta rodar o compilador novamente.

Controles
Edite ports/skate3/controls.txt no Bloco de Notas. Há instruções no topo do arquivo. Se você personalizar o layout, salve uma cópia antes de atualizar para não perder suas alterações.

Como atualizar ou voltar para uma versão anterior
Faça backup da pasta ports/skate3/skatevita (seus saves e configurações) a partir do cartão SD.

Limpe a pasta de trabalho do compilador para evitar que arquivos de versões diferentes se misturem. No PowerShell, execute:

PowerShell
wsl -d Ubuntu -e bash -lc "rm -rf ~/skate"
Baixe a versão que você quer na página de Releases e faça a compilação.

Ajuda
Se o jogo não abrir, envie o arquivo ports/skate3/log.txt. Se o compilador travar ou parar, envie as últimas linhas exibidas na janela ou o arquivo Skate3-MakePort-error.log que fica na Área de Trabalho. Antes de publicar qualquer log, confira se ele não expõe o nome do seu PC ou seu nome de usuário.

Aviso legal
Este projeto não tem afiliação nem é endossado pela Electronic Arts. Não compartilhe ISOs ou dados do jogo, incluindo a compilação pronta. Consulte o arquivo LICENSE e o PROVENANCE.md da pasta de origem para ver detalhes de licenciamento e créditos.

