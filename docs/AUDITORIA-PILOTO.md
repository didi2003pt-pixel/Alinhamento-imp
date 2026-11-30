# Auditoria do piloto MULTIPNEUS

## Base e proveniência

| Revisão | Evidência |
| --- | --- |
| Alpha 14, `ed4fdca` em `etapa-03i-qualidade-eixos` | O registo de telefone de 27/11 descreve sete nominais dianteiros coincidentes numericamente, cinco campos prioritários sem avisos, nove duvidosos e um sem leitura. Faltam caixas OCR por passagem. [APK Android](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46073131777) · [Registo de telefone](ETAPA-03K-CONTRASTE.md) |
| Alpha 15, `2b5332b953b17c5d6c5d0c7974d1c175708f6cf8` em `etapa-07a-release` | Reúne o contraste alternativo e o restauro experimental introduzido em `etapa-06b-restauro`. [Compilação Android](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46509163906) |
| `14f356a` em `etapa-06c-regressao-restauro` | [CI de recuperação integrada](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46509598767). |
| `9d816fd9714e5e5c56d11b0b314e8b9cc495a7d1` em `etapa-08a-relatorio-piloto` | Integra o domínio e gerador experimental de `etapa-04-pdf` e conserva o fluxo de referências e o restauro da Alpha 15. Análise estática e 67 testes passaram na base local. [APK Android](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46523513431) |

A integração parte de `9d816fd` e mantém as revisões e os artefactos anteriores. `main` conserva a linha inicial do projeto, anterior à base piloto. O workflow de revisão executa análise e testes. O workflow Android usa Flutter 3.32.8 e Java 17, executa os mesmos controlos, gera APK debug e publica APK, versões, lockfile e hashes. [Comparação com main](https://github.com/didi2003pt-pixel/Alinhamento-imp/compare/9d816fd...main)

## O que a evidência demonstra

O ecrã fotografado é o «Resumo dos dados do banco». Contém 28 células numéricas dianteiras e 14 traseiras, além de 10 posições aplicáveis vazias. O PDF analisado, com zero edições, mostra 23 marcações estruturais `N/A` (75 posições da grelha menos 52 aplicáveis), 7 conflitos, 14 células sem leitura, 1 formato inválido e 30 candidatos legíveis. Dos sete nominais dianteiros prioritários, quatro coincidem numericamente com a foto. Semi-convergência direita, cambagem esquerda e avanço esquerdo surgem em conflito. Os 14 campos sem leitura compreendem as 10 posições vazias da foto e as quatro células preenchidas da linha King Pin. O PDF não regista APK, hash da captura, caixas ou candidatos. A causa da diferença perante o registo da Alpha 14 permanece indeterminada.

O diff `ed4fdca..2b5332b` mostra que o passe em contraste original, introduzido em `1704f23`, acrescenta até oito leituras explícitas às células prioritárias ainda duvidosas. Uma divergência real fica em conflito pelo desenho de fusão. `fbc37aa` acrescenta apenas um diagnóstico da relação entre convergência total e individual. A integração `9d816fd` não mudou OCR nem o PDF de referências utilizado pelo operador. A recorrência de King Pin em falta também foi registada antes da Alpha 15.

A leitura usa cor original e isolamento de azul em coordenadas comuns, caixas e rótulos do OCR para localizar a tabela, e recortes ampliados nas células dianteiras prioritárias. Geometria em perspetiva, reflexo, moiré e perda de rótulos continuam fontes de erro. A filtragem por posição e o tratamento de fragmentos de pontuação têm regressões que se conseguem testar com caixas simuladas. Este conjunto não mede reconhecimento do ML Kit. A fotografia e o PDF da oficina ficam fora do Git.

## Comparação controlada

| Entrada sintética idêntica | Base `9d816fd` | Integração |
| --- | --- | --- |
| Semi-convergências assimétricas e caixa demasiado larga que cobre ambas as rodas | Conflito à esquerda | Valores distintos nas duas posições |
| Caixa equidistante de duas tolerâncias próximas | Mesmo candidato nas duas células | Ambas ficam sem candidato |
| Sinal e grau separados, observados na mesma linha | Valor recomposto com aviso de sinal redundante | Valor recomposto sem esse aviso |
| PDF de referências com 15 linhas, avisos e identidade com comprimento máximo | 23 células `N/A` e menção adicional na legenda. Duas páginas no ensaio. | Zero `N/A`. Uma página A4 no mesmo ensaio. |

O teste das 42 células transcritas passou com caixas simuladas. Os ensaios controlados cobrem o parser e o documento gerado. Os números no telefone continuam por medir segundo o protocolo de aceitação.

## Interpretação automóvel

- Convergência total e por roda descrevem a orientação em planta. A relação numérica entre as três é um diagnóstico dependente da unidade e da precisão. O ângulo de impulso descreve a direção de rolamento do eixo traseiro. O setback representa a diferença longitudinal entre as rodas do eixo. [Manual CORGHI, pp. 51–52](https://stenhoj.dk/pub/filarkiv/Teknisk%20Dokumentation/Hjuludmaaler/Engelsk/Corghi_Linear_Plus/EXACT_LINEAR_PLUS_Usermanual_EN.pdf)
- Cambagem mede a inclinação da roda vista de frente. Caster mede a inclinação longitudinal do eixo de direção. KPI/SAI mede a inclinação transversal desse eixo. O ângulo incluso relaciona KPI e cambagem. A diferença de esterçamento é verificada numa manobra com a roda interna a 20°. Os máximos interno e externo são parâmetros distintos. A possibilidade de regulação depende do veículo e da documentação do fabricante. [Manual CORGHI, pp. 51–52, 65–69](https://stenhoj.dk/pub/filarkiv/Teknisk%20Dokumentation/Hjuludmaaler/Engelsk/Corghi_Linear_Plus/EXACT_LINEAR_PLUS_Usermanual_EN.pdf)
- O banco fornece referências. Os ecrãs de trabalho e de resumo pós-manobra mostram medições, com momentos inicial e final conforme disponíveis. A classificação por limites depende de referências do veículo. O equipamento permite unidades angulares centesimais e sexagesimais e unidades lineares nos parâmetros aplicáveis. Conservar, por exemplo, a notação visual `+06.20°` enquanto a configuração da captura não estiver estabelecida. [Manual CORGHI, pp. 59–61 e 67–70](https://stenhoj.dk/pub/filarkiv/Teknisk%20Dokumentation/Hjuludmaaler/Engelsk/Corghi_Linear_Plus/EXACT_LINEAR_PLUS_Usermanual_EN.pdf)

O modelo de medições distingue eixo, posição, fase, origem e formato angular. A pré-visualização profissional permanece experimental e isolada do OCR. O futuro parser de medições terá de distinguir referência nominal, desvios de tolerância, limites absolutos, medições e ausências. Um zero explícito conta como valor. A classificação exige evidência. Ainda faltam exemplos de ecrãs reais, suporte a unidades lineares e cobertura dos restantes parâmetros no modelo.

## Armazenamento e distribuição

O arquivo atual guarda PDF e identidade opcional no armazenamento privado. SQLite tem um esquema inicial e contadores. Ainda falta uma ligação persistente entre relatório, captura, veículo e dados de medição, com numeração e migrações. O teste integrado cobre recuperação de PDF, fotografia sintética e rascunho, bytes, identidade, data, pesquisa e reexportação. A confirmação física recebida da oficina cobre a cópia, sem evidência do restauro em telefone.

O ZIP v2 experimental é iniciado pelo operador. Usa lista de caminhos permitidos, SHA-256 e limite declarado de 64 MiB. Exclui SQLite, não é encriptado nem autenticado e pode duplicar documentos. Uma interrupção abrupta pode deixar importação parcial. A biblioteca ZIP pode consolidar nomes duplicados e descomprimir conteúdo antes de o leitor da aplicação verificar o tamanho real. Usar apenas ZIP de teste próprio. Para dados reais são necessários pré-validação da estrutura, limites de descompressão efetivos, restauro transacional, proteção autenticada e testes de migração. Rever cópias automáticas do sistema operativo, permissões efetivas do manifesto release e gestão de espaço.

A aplicação piloto Android usa `pt.multipneus.alignment_center`. O projeto gerado para iOS usa `pt.multipneus.alignmentCenter`, com iOS mínimo 15.5. O Android piloto é debug. A distribuição definitiva requer identidade visual oficial, chave estável, teste de atualização sem perda de dados e aprovação. No iOS falta compilar/assinar em macOS com Xcode, configurar equipa Apple e testar instalação e OCR em modo avião via TestFlight. As credenciais e chaves são geridas fora do repositório.
