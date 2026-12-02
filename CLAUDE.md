# CLAUDE.md — MULTIPNEUS Alignment Center

Regras permanentes para qualquer sessão (Claude Code ou outra ferramenta). Idioma do produto e da documentação: português de Portugal.

## Produto

Aplicação móvel Flutter (Android e iOS, nunca PWA ou web) para a oficina MULTIPNEUS. O operador fotografa o ecrã do alinhador **CORGHI EXACT LINEAR PLUS** ou importa uma fotografia, obtém uma leitura automática local e gera, arquiva, partilha e imprime um PDF. A edição manual é sempre opcional.

## Restrições inegociáveis

1. Nenhuma comunicação com a máquina CORGHI. Não a ligar à Internet, não instalar nada nela e não alterar configurações, calibrações ou ficheiros.
2. Funções essenciais offline. Sem dependência obrigatória de servidores nem de APIs de IA pagas.
3. Nunca inventar medições, números, sinais ou unidades. Nunca substituir um valor desconhecido por zero. **Zero é um valor válido** (`+00.00°`) e não significa ausência nem alinhamento correto.
4. A correção manual nunca é obrigatória no fluxo normal.
5. Não publicar fotografias reais, matrículas, documentos privados, chaves ou credenciais. **O repositório é público.** As fotografias de teste ficam fora do Git, salvo autorização explícita.
6. Não eliminar dados existentes sem autorização. Atualizações preservam documentos.
7. Não emitir conclusões técnicas falsas. O ecrã «Resumo dos dados do banco» contém **referências**, não medições de um veículo. A emissão de relatórios de cliente fica bloqueada até existirem ecrãs reais de medições validados.
8. Não fazer merge para `main` nem apagar ou reescrever branches sem autorização. `main` **não** é a linha mais desenvolvida.
9. Não afirmar que algo foi validado fisicamente quando só passou testes automatizados. Não inventar resultados de comandos.

## Estrutura

```
app/                 Fonte da aplicação (lib/, test/, pubspec.yaml, analysis_options.yaml)
scripts/bootstrap.sh Gera o projeto Flutter completo em .build/alignment_center
.github/workflows/   android.yml: análise, testes, APK release de teste assinado, SHA-256 (push em claude/**)
docs/                Registo por etapa, auditoria, roteiro, protocolo de aceitação
```

`.build/` é gerado e ignorado pelo Git. **Nunca editar só em `.build`.** As alterações permanentes fazem-se em `app/` e copiam-se para `.build`.

## Comandos

```bash
bash scripts/bootstrap.sh                 # uma vez (falha se .build existir)
cd .build/alignment_center && flutter pub get
# depois de editar app/:
rm -rf .build/alignment_center/lib .build/alignment_center/test
cp -R app/lib app/test app/pubspec.yaml .build/alignment_center/
cd .build/alignment_center && flutter analyze && flutter test
```

Referência de ferramentas: Flutter 3.32.8 stable, Dart 3.8.1, Java 17. A compilação do APK é feita no GitHub Actions (artefacto `MULTIPNEUS-v<versão>-android`, com APK, `BUILD-INFO.txt`, `pubspec.lock` e `SHA256SUMS.txt`). A versão é definida em `app/pubspec.yaml` e em `app/lib/app_info.dart`. Um teste verifica que as duas coincidem.

## Arquitetura da leitura

```
capture.dart ─► OnDeviceOcr.read (ocr.dart)
  prepareOcrImages (ocr_preprocess.dart): orientação EXIF, redução a ≤2400 px, imagem azul de ganho fixo,
    píxeis nativos em RGB bruto para a fase de células (sem segunda descodificação JPEG)
  ML Kit: passagem original + passagem azul ─► OcrPage (ocr_trace.dart, independente do motor)
  interpretReferencePages (ocr_trace.dart)  ← função pura, igual no telemóvel e em replay
    parseCorghiReference (corghi_reference.dart): rótulos + cabeçalhos ─► 15 linhas × 5 colunas
    applyScreenUnit: unidade do ecrã, antes da seleção e de novo no fim
    CellEvidence.measure: tinta e reflexo por célula, a partir dos píxeis nativos
    selectRereadTargets: dianteiro prioritário → restante dianteiro → traseiro; ignora vazias comprovadas
    releitura 1: recorte nativo com contraste adaptativo (OcrPass.blueCrop)
    releitura 2: recorte nativo a cores para células ainda duvidosas (OcrPass.originalCrop)
  ─► List<ReferenceRow> + diagnósticos + OcrTrace (só em memória)
ReferenceReadCounts / ReferencePdf (A4, uma página) / arquivo local / partilha / impressão
```

## Fluxo do operador e documento (etapa 10)

```
main.dart  Início: «Fotografar ecrã» / «Importar fotografia» · Documentos · engrenagem (Definições)
  OcrReviewPage (ocr.dart): leitura ─► ReportValuesView (mesmos valores do PDF) ─► «Gerar relatório»
    menu ⋮: Corrigir valores (opcional) · Ver fotografia · Repetir leitura · Diagnóstico técnico
  ReportPage (report_page.dart): PDF ─► arquivo ─► PdfReportView: «Imprimir» / «Partilhar»
    (a fotografia endireitada, screen_photo.dart, só entra no documento com fotografia)
report_values.dart  ReportContent.fromRows: modelo único de apresentação (valor, a confirmar, não lido, vazio)
reference_pdf.dart  preview: ficha de cliente, uma página A4, sem fotografia
                    photoOnly: ecrãs ainda não interpretados e ⋮ «Documento com a fotografia do ecrã»
workshop_profile.dart  dados da oficina (até 4 linhas, ficheiro local)
```

- O título do documento diz sempre «Valores de referência de alinhamento · Especificação do fabricante». Nunca se apresenta como medição do veículo.
- Ficha de cliente (etapa 10B): logótipo e dados da oficina, título, data, matrícula, veículo e as duas tabelas. Sem fotografia, rodapé, paginação, esquema nem texto técnico ou de desenvolvimento. A versão da aplicação fica só nas propriedades do PDF (`creator`).
- Campos assinalados: `*` + fundo âmbar. Valor duvidoso → valor com `*`. Sem valor apresentável (conflito, formato, posição) ou não reconhecido → «Por verificar *». Nunca se mostram como vazios. Só quando existe algum campo assinalado aparece uma linha: «Observações: campos assinalados requerem verificação manual.» `-` = vazio comprovado ou ausência confirmada. Linhas inteiramente vazias na fotografia são omitidas.
- O ecrã do operador continua a distinguir «Não lido» de valor duvidoso e indica como entregar sem marcas: confirmar no ecrã do alinhador e corrigir em ⋮ → Corrigir valores (opcional).
- Recorte da fotografia: só no ecrã de referências, ancorado nos rótulos e números lidos (≥ 6). Ecrãs ainda não interpretados mantêm a fotografia inteira, porque um recorte ao texto pode cortar mostradores sem texto. Os píxeis só são orientados, recortados, rodados e redimensionados; nunca editados.
- `pilotRelease` (app_info.dart) só aparece nas Definições da aplicação, nunca no PDF.

O motor de relatórios de medições (`domain/measurement.dart`, `report/report_pdf.dart`) é experimental e não está ligado ao OCR.

## Regras de evidência do OCR (`ReferenceCell`)

- Cada célula guarda **todos** os candidatos e a sua proveniência (`readings`: passagem, caixa, recorte e o token bruto `raw` quando a normalização o alterou). Nenhuma passagem apaga outra.
- Magnitudes diferentes ou sinais explícitos opostos dão `Conflito`. Nunca se escolhe arbitrariamente.
- **Tokens** (`normaliseNumericToken`): as confusões de glifo registadas são classificadas e nunca adivinhadas. Um `•`, `*` ou `·` na posição do sinal deixa o valor sem sinal. Um `o`, `O`, `º` ou `•` depois de exatamente duas casas é um glifo semelhante ao grau: é removido e não é convertido em `°`. Letras dentro dos dígitos (`-O0.50`) são rejeitadas.
- **Sinal**: um sinal perdido não contradiz um sinal lido. Um `+` explícito vale por si, porque o traço vertical foi visto. Um `-` ao lado de uma leitura sem sinal precisa de **duas passagens distintas**, porque um `+` que perca o traço vertical lê-se `-` e o inverso não acontece. As passagens sobre a mesma foto são evidência **correlacionada**, não independente: a segunda passagem só exclui um artefacto de uma passagem.
- O `°` lido como terceira casa `9`/`0` é variante tipográfica **apenas** se uma leitura de duas casas com os mesmos dígitos vier de **outra passagem**. Nunca é aceite sozinho.
- **Visualização**: é montada a partir de componentes lidos na própria célula (sinal explícito, dígitos concordantes, `°`). A única exceção é a **unidade do ecrã**: `°` estabelecido quando ≥ 6 células (e metade das lidas) mostram `°` explícito e não aparece outra unidade (mm, minutos, polegadas) no texto reconhecido. Só se estabelece o glifo: a notação decimal ou sexagesimal não é decidida e os dígitos nunca são convertidos. A proveniência fica em `unitFromScreen`.
- **Tinta** (`InkEvidence`): texto se ≥ 5 %; vazio comprovado se < 0,5 % e reflexo (píxeis quase brancos) ≤ 35 %; caso contrário, indeterminado. Na foto de referência, as 42 células preenchidas têm 25,5–51 % e as 10 vazias 0,00 %. Os limiares ficam por confirmar com mais fotografias. Um valor numa célula sem tinta é dúvida de posição. A tinta nunca cria valores. No PDF, o traço aparece **só** para vazio comprovado; tudo o resto sem leitura sai assinalado («Por verificar *»).
- **Geometria**: colunas detetadas pelos cabeçalhos, ou estimadas a partir do outro eixo e **validadas coluna a coluna** pelo cabeçalho próprio ou por tokens numéricos de duas linhas reconhecidas. Uma coluna sem evidência própria serve para colocar leituras, mas nunca é medida nem relida.
- **Releitura** (≤ 20 + 10 recortes): primeiro as não lidas e as duvidosas, por prioridade (dianteiro prioritário → restante dianteiro → traseiro); depois as de notação incompleta (sem sinal ou `°` lido).
- Relações matemáticas (por exemplo a coerência da convergência) servem só de diagnóstico e nunca preenchem valores. Os valores de teste nunca entram como constantes no código de produção.

## Ciclo de validação

1. No telemóvel: Leitura de fotografia → «Diagnóstico técnico» → **Exportar diagnóstico da leitura** (JSON com o texto reconhecido, caixas e confiança por símbolo, recortes, tinta, reflexo e tempos, sem a fotografia).
2. O JSON, a fotografia e a transcrição independente entram como caso no repositório privado de validação, **nunca no público**.
3. `replayTrace` reproduz a leitura sem ML Kit. `test/support/reference_scoring.dart` mede valores corretos, sinais errados, conflitos, não lidos, inventados e **erros silenciosos** (valor errado sem aviso, a falha crítica).
4. Uma alteração ao parser só entra se não piorar nenhuma métrica nem nenhuma célula do conjunto, e se mantiver zero inventados e zero erros silenciosos.

Testes com caixas OCR simuladas verificam a lógica e **não** provam precisão em fotografias reais.

## Validação com dados reais (privada)

- **Nunca** pôr fotografias, diagnósticos ou transcrições de leituras reais no repositório público. Isto inclui logs e artefactos do GitHub Actions.
- Os dados ficam no repositório **privado** `didi2003pt-pixel/alinhamento-imp-validacao`, em `casos/<nome>/{photo.jpg, trace.json, truth.json}`. O workflow «Validação OCR» desse repositório tem dois jobs: reprodução dos registos (rápida) e ML Kit num emulador Android.
- `app/test/real_trace_regression_test.dart` lê `MULTIPNEUS_VALIDATION_DIR` e é ignorado sem a variável. A linha de base por célula é o `result` gravado no registo do telemóvel. Falha se uma célula exata e sem aviso piorar, se uma das 15 prioritárias não coincidir com a transcrição, se surgir um erro silencioso ou um valor inventado, ou se alguma métrica piorar. Com `photo.jpg` (mesmo SHA-256), a tinta é medida de novo na foto (modo híbrido).
- Separar sempre: (a) melhoria demonstrada pela reprodução do registo; (b) melhoria que exige ML Kit novo (emulador ou telemóvel); (c) validação física no telemóvel.
- Localmente: `MULTIPNEUS_VALIDATION_DIR=/caminho/casos flutter test test/real_trace_regression_test.dart`.

## Assinatura Android

- O CI compila **release** (AOT). Os builds debug correm Dart em JIT e inflacionam os tempos do processamento de imagem.
- Assinatura de **teste** estável: a chave privada EC P-256 é derivada no CI (HKDF-SHA256) do segredo `MULTIPNEUS_TEST_SIGNING_SEED`, gerado pelo responsável no gestor de palavras-passe. **Ninguém mais conhece a semente, incluindo assistentes; nunca a pedir nem aceitar em conversas.** Só o certificado público fica em `scripts/android-test-signing-cert.pem`. Sem o segredo, cada run usa uma chave temporária. Se o segredo não corresponder ao certificado registado, o build não produz APK e publica o certificado público da semente para registo deliberado. Procedimento: `docs/ASSINATURA-TESTE.md`.
- Identidade registada a 02/12/2026 (semente gerada pelo responsável): certificado SHA-256 `1B:78:CE:74:92:9F:1E:7C:75:0C:E5:BE:EB:2A:1E:EA:96:D7:6F:7F:5A:3A:03:50:7A:FD:05:60:44:B7:03:35`. A identidade anterior (`7A:C8:BA:E7…`) foi exposta e retirada antes de qualquer uso.
- A assinatura de **produção** é separada, criada e guardada pela MULTIPNEUS, e nunca derivada desta semente nem guardada no repositório.
- Cada build gera também «MULTIPNEUS Verificação» (`…verificacao`, a mesma chave), para testar o restauro no próprio telemóvel antes de substituir a app. O log e o resumo do job mostram o tipo de assinatura e as impressões digitais. Migração: `docs/MIGRACAO-ASSINATURA-TESTE.md`.

## Critérios de aceitação

- Eixo dianteiro prioritário: convergência total, semi-convergência E/D, cambagem E/D e avanço E/D, mais as 8 tolerâncias associadas (15 campos). Alvo: correspondência integral nos campos legíveis do conjunto de validação, zero valores inventados e zero trocas de posição. Este alvo é um critério de aceitação do conjunto e não uma garantia universal.
- Depois, os restantes campos dianteiros e todo o traseiro, com o mesmo rigor. Não sacrificar o traseiro.
- PDF numa página A4, sem `N/A` estruturais, legível a preto e branco.
- Geração automática sem correções obrigatórias.

## Estado (02/12/2026)

- Linha de desenvolvimento: esta branch, a partir de `integracao-piloto-ocr-relatorios@286c673`, com os docs de `main` e as etapas 09A, 09B e 10.
- 0.4.0-pilot.1+22 (etapa 10): interface de três ações, PDF comercial, fotografia endireitada; OCR inalterado (`docs/ETAPA-10-ENTREGA-OPERACIONAL.md`). Substitui a 0.3.0-pilot.3 para a validação física, porque a leitura é a mesma.
- 0.4.0-pilot.2+23 (etapa 10B): o PDF passa a ficha de cliente numa página, sem fotografia nem texto técnico; OCR inalterado.
- 0.3.0-pilot.2+19 instalada e testada no telemóvel: prioritário 14/15 sem avisos. 0.3.0-pilot.3+20 compilada em release; o efeito no telemóvel está por medir.
- Assinatura de teste: identidade estável registada (`1B:78:CE:74…44:B7:03:35`). Primeiro build estável: run 46858033950 (`027c8cb`, 0.3.0-pilot.3+21), com o código OCR igual ao validado no emulador. A migração única da app instalada segue `docs/MIGRACAO-ASSINATURA-TESTE.md`.
- Por validar fisicamente: restauro, impressão real, modo avião completo, atualização sobre a instalação existente, iOS (nunca compilado), build release no telemóvel.
- Não desinstalar a app da oficina para resolver conflitos de assinatura sem exportar a cópia de teste e confirmar o ficheiro fora da app (plano de migração em `docs/ETAPA-09B-GEOMETRIA-REPRODUCAO.md`).

## Entregáveis de cada intervenção

Diagnóstico, alterações, ficheiros, justificação, testes executados e resultados reais, comparação antes/depois, limitações, riscos, branch e commits, estado da compilação, link do APK quando existir, instruções de instalação pelo telemóvel (não só ADB) e próxima etapa concreta.
