# Skate 3 para R36S (v0.3)

Uma adaptação não oficial para R36S do projeto [skate-3-vita](https://github.com/irolup/skate-3-vita), que por sua vez é baseado na engine Rust de Skate 3.

Este projeto cria uma versão nativa para R36S utilizando dados do jogo convertidos a partir da sua própria cópia de Skate 3 para Xbox 360. **Você precisa fornecer sua própria ISO do jogo.** Nenhuma ISO ou arquivo protegido por direitos autorais está incluído.

## Novidades da versão v0.3

- **Tela em formato 4:3:** A interface e os elementos visuais foram ajustados para a tela do R36S, incluindo planos de fundo, telas de carregamento, minimapa e indicadores de manobras.
- **Skate School:** Desbloqueada e disponível no Challenge Map.
- **Controles personalizados:** Mapeamento de controles aprimorado para funcionar melhor em diferentes dispositivos e sistemas operacionais.
- **Novas opções gráficas:** Resolução de renderização ajustável, limite de FPS, suavização de movimento, filtragem de textura, precisão de shaders e opções de memória de textura.
- **Configurações unificadas:** Os controles e as opções gráficas agora ficam juntos em `settings.txt`.
- **Melhorias de desempenho e compatibilidade:** Otimizações adicionais, correções de bugs e melhorias de compatibilidade.
- **Instalador aprimorado:** Configuração automática do WSL, dependências Linux e Rust, interface mais simples e melhor tratamento de erros durante a compilação.

## Estado atual do jogo

O modo Free Skate está jogável, com os parques do jogo base e os distritos da campanha disponíveis em uma compilação Full bem-sucedida.

Atualmente disponível:
- Free Skate
- Personalização de personagem
- Função de replay
- Áudio do jogo (compilação Full)
- Skate School
- Conversão opcional de mapas DLC

**Ainda não implementado:**
- Missões da carreira/história
- Cenas cinematográficas da história
- Progressão completa da carreira e sistema de desbloqueios
- Modo online

Este é um projeto em desenvolvimento. Recursos e compatibilidade podem mudar entre versões.

## Requisitos

- Windows 10 (versão 2004 ou mais recente) ou Windows 11
- Sua própria ISO de Skate 3 para Xbox 360
- Conexão com a internet
- Pelo menos 25 GB de espaço livre
- Um R36S e seu cartão SD

Testado no dArkOSRE.

O instalador configura automaticamente o WSL, Ubuntu, os pacotes Linux necessários e o Rust quando necessário. Não é preciso instalar o Rust manualmente nem configurar o ambiente Linux.

## Compilando o jogo

1. Baixe o arquivo ZIP desta versão.
2. Extraia todo o conteúdo do ZIP em uma nova pasta.
3. Dê dois cliques em `Skate3-MakePort.bat`.
4. Se o WSL/Ubuntu precisar ser instalado, aguarde a conclusão. Reinicie o Windows se solicitado, conclua a configuração inicial do usuário e senha do Ubuntu e execute o arquivo `.bat` novamente.
5. Selecione sua ISO de Skate 3 quando solicitado.
6. Escolha Quick ou Full, se deseja remover arquivos temporários, se deseja incluir DLC e onde salvar a versão final.
7. Mantenha a janela do instalador aberta até que ele informe que a compilação foi concluída.

O instalador realiza automaticamente a conversão, compilação e montagem dos arquivos. Se a compilação for interrompida inesperadamente, execute o instalador novamente; etapas concluídas podem ser reutilizadas.

### Quick vs. Full

**Compilação Quick**
- Ideal para testar o jogo rapidamente pela primeira vez.
- Compila o conteúdo básico do jogo e dos parques.
- Ignora os distritos maiores da campanha e alguns pacotes adicionais de conteúdo.
- Possui um problema conhecido de áudio que pode causar ruídos desagradáveis. Isso é esperado nessa compilação reduzida.

**Compilação Full**
- Recomendada para jogar normalmente.
- Inclui os distritos maiores da campanha e arquivos adicionais do jogo, incluindo conteúdo de personalização e áudio.
- Demora mais e exige mais espaço de armazenamento.

## Instalando no R36S

Quando o instalador terminar, ele abrirá a pasta de saída.

1. Abra a pasta `ports` do seu cartão SD. Normalmente ela fica dentro de `roms/` ou `roms2/`.
2. Copie `Skate 3.sh` e a pasta `skate3` inteira da pasta de saída para essa pasta `ports`.
3. Ejete o cartão SD com segurança e coloque-o novamente no R36S.
4. Reinicie o EmulationStation.
5. Abra **Skate 3** no menu Ports.

Não renomeie nem separe os arquivos dentro da pasta `skate3`.

## Mapas DLC opcionais

Você pode incluir seus próprios pacotes DLC originais de Skate 3 para Xbox 360.

- O Title ID do Xbox 360 é `454108E6`.
- Coloque seus pacotes DLC em uma pasta cujo nome comece com `Skate_3_DLC`, ao lado da ISO, ou selecione a pasta quando o instalador solicitar.
- São necessários os pacotes de conteúdo originais do Xbox 360. Conteúdos já extraídos pelo Xenia não funcionarão.
- Você pode adicionar DLC posteriormente executando o instalador novamente e selecionando a pasta DLC.

A conversão de DLC é opcional. Você pode compilar e jogar sem ela.

## Controles e configurações gráficas

Todas as configurações de controles e gráficos estão em:

`ports/skate3/settings.txt`

Abra esse arquivo com um editor de texto, como o Bloco de Notas. As instruções estão incluídas no próprio arquivo.

As configurações são lidas quando o jogo inicia. Feche completamente e reinicie Skate 3 após alterar qualquer opção.

### Opções gráficas

| Configuração | Valores disponíveis | Padrão incluído |
|---|---|---|
| `resolution_scale` | 0.25–1.0 | 0.85 |
| `fps_cap` | 0–240 | 0 (sem limite) |
| `smooth_time` | 0 ou 1 | 1 |
| `texture_filter` | `fast` ou `full` | `fast` |
| `shader_precision` | `low` ou `full` | `low` |
| `texture_skip_mips` | 0–2 | 1 |

**Escala de renderização:** Valores menores renderizam a cena 3D em uma resolução inferior e depois ampliam a imagem para preencher a tela. Isso pode melhorar o desempenho, mas reduz a nitidez da imagem.

**Limite de FPS:** `0` deixa a renderização sem limite. Um valor positivo define uma meta de FPS. Definir um limite não garante que o hardware consiga mantê-lo.

**Smooth time:** Ajuda a manter o movimento mais estável quando o tempo entre quadros varia.

**Filtragem de textura:** `fast` utiliza um método de filtragem mais leve; `full` prioriza a qualidade da imagem.

**Precisão dos shaders:** `low` utiliza cálculos de cor de meia precisão nos shaders do cenário; `full` utiliza a opção de maior precisão.

**Ignorar níveis mip de textura:** Valores maiores ignoram mais níveis das texturas, reduzindo o uso de memória ao custo de texturas menos nítidas quando vistas de perto.

As configurações incluídas são apenas um ponto de partida. Experimente alterá-las individualmente para encontrar o melhor equilíbrio entre desempenho e qualidade visual no seu dispositivo.

Se personalizar seus controles ou configurações, mantenha uma cópia de segurança do arquivo `settings.txt` antes de instalar uma nova versão.

## Atualizando

Antes de atualizar, faça uma cópia de segurança de:

- `ports/skate3/skatevita/` — saves e dados do jogo
- `ports/skate3/settings.txt` — seus controles e configurações gráficas personalizados

Compile a nova versão e copie `Skate 3.sh` e a pasta `skate3` para o cartão SD, permitindo que os arquivos existentes sejam substituídos.

Se tiver problemas após a atualização, uma compilação limpa pode ajudar. A pasta de trabalho do instalador é separada da versão final do jogo e da sua ISO original.

## Solução de problemas e feedback

Se o jogo não iniciar, envie:

`ports/skate3/log.txt`

Se a compilação falhar, envie as últimas linhas da janela do instalador ou o arquivo `Skate3-MakePort-error.log`, localizado na área de trabalho do Windows.

Verifique os logs antes de publicá-los para remover seu nome de usuário do Windows, nome do computador ou outras informações pessoais.

Feedback especialmente útil:
- Travamentos ou congelamentos
- Arquivos do jogo ausentes ou com problemas
- Problemas de desempenho em mapas específicos
- Problemas de mapeamento dos controles
- Problemas de áudio
- Configurações gráficas que melhoram ou pioram o desempenho

## Colaboradores

Um enorme obrigado a todos que ajudaram a melhorar este projeto!

- **DankMiimer** — [Fix start-up crash: serialize SDL subsystem initialisation](https://github.com/chips1chips1chips1/skate-3-r36s/pull/1), melhorando a compatibilidade durante a inicialização e permitindo que mais dispositivos consigam iniciar o jogo.
- **Zealousideal-Show631** — Ajuda com a tradução para português.

## Aviso legal

Este é um projeto de fãs não oficial e não possui afiliação, aprovação ou patrocínio da Electronic Arts.

Skate e Skate 3 são marcas registradas e propriedade da Electronic Arts. Você deve fornecer seus próprios arquivos do jogo, obtidos legalmente. Não distribua ISOs, arquivos extraídos do jogo ou versões compiladas que contenham conteúdo protegido por direitos autorais.

Consulte `LICENSE` e `PROVENANCE.md` para informações sobre licenciamento e créditos do projeto.
