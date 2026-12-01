# Etapa 09A — Evidência física e registo de leituras OCR

Versão `0.3.0-pilot.2+19`. Branch `claude/multipneus-alignment-transfer-l9h6um`, a partir de `integracao-piloto-ocr-relatorios@286c673`, com os docs de `main` reconciliados.

## 1. Diagnóstico da Pilot 1 (verificação independente)

Comparação célula a célula do PDF de 30/11 às 22:42 com a fotografia original (42 células preenchidas, 10 posições aplicáveis vazias):

| Resultado nas 42 células preenchidas | Células |
| --- | --- |
| Valor exato, sem aviso | 11 |
| Valor numericamente correto, com aviso | 19 (13 por falta de `°`, 6 por leitura sem sinal noutra passagem) |
| Sinal perdido, com aviso (`01.00 *`, `00.32° *`) | 3 |
| Conflito (King Pin E, esterçamento máx. interno) | 2 |
| Formato inválido | 1 |
| Não lidas (tol. − semi-conv., ester. ext. e desalinhamento; linha completa do ângulo de impulso) | 6 |
| **Valor errado sem aviso** | **0** |
| **Valor inventado em célula vazia** | **0** |

Isto confirma os contadores da aplicação (11 / 25 / 16). O problema da Pilot 1 não são valores errados silenciosos: é **excesso de avisos e de células por ler**. A maior causa isolada é a falta do `°` (13 de 25 avisos). As 16 "sem leitura ou vazias" misturavam 10 vazios reais com 6 falhas de leitura, que não se conseguiam distinguir.

## 2. Causas estruturais identificadas

1. **Ciclo de desenvolvimento sem dados.** Em 18 builds nunca se registaram as caixas OCR do telemóvel (a auditoria anterior diz "Faltam caixas OCR por passagem"). Cada heurística foi afinada sem conseguir reproduzir a leitura real.
2. **`°` lido como dígito.** Os registos brutos anteriores (ETAPA-03C, 03G) mostram `+13.139`, `00.109`, `00.009` e `+00.320`, ou seja, o anel do grau lido como terceira casa `9` ou `0`. O parser tratava isto como divergência numérica (conflito ou formato).
3. **Filtro azul de ganho fixo (×5).** Na fotografia real, o ganho engrossa os traços até o `+` (muito pequeno neste ecrã) se fundir com o primeiro dígito e o anel do `°` fechar. Sob reflexo, o `-` fica dessaturado e desaparece.
4. **Recortes da imagem reduzida.** A foto (4000×3000) é reduzida a 2400 px com amostragem bilinear pontual, e os recortes de releitura eram tirados dessa imagem e ampliados ×3. *Medido:* a diferença visual face aos recortes nativos é **modesta**, uma causa secundária. A causa principal é o ponto 3.
5. **Agregação "pior caso".** Qualquer candidato sem sinal assinalava a célula, mesmo quando outra passagem lia o sinal. Mais passagens só podiam acrescentar avisos.
6. **Vazio indistinguível de falha.** Não havia evidência física sobre a célula de origem.

## 3. Alterações

| Alteração | Ficheiros | Evidência / justificação |
| --- | --- | --- |
| Registo local de cada leitura (`OcrTrace`): linhas, elementos e **símbolos** com caixas e confiança, recortes, tinta e tempos. Exportação só a pedido, em «Diagnóstico técnico», sem a fotografia | `ocr_trace.dart`, `ocr.dart` | Torna o OCR real reprodutível |
| A interpretação passa a ser uma função pura de páginas OCR (`interpretReferencePages`), com reprodução offline (`replayTrace`) | `ocr_trace.dart` | A mesma lógica corre no telemóvel e nos testes |
| Medição de tinta azul por célula | `ocr_preprocess.dart`, `corghi_reference.dart` | Na foto real: 42 preenchidas ≥ 25,5 %, 10 vazias = 0,00 %. Limiar de 3 % |
| PDF: traço = vazio comprovado (ou não medido); «Não lido» = texto presente e não reconhecido; «Posição *» = valor numa célula sem texto | `reference_pdf.dart`, `reference_read_counts.dart`, `ocr.dart` | Responde ao ponto 14 |
| Releitura em ambos os eixos (dianteiro prioritário → restante dianteiro → traseiro), ignorando vazias comprovadas. Limites 20 + 10 recortes | `corghi_reference.dart` | O traseiro deixa de ficar sem releitura |
| Recortes da fotografia original (uma descodificação) e contraste azul adaptativo de meia altura, com margem branca | `ocr_preprocess.dart` | Comparação visual na foto real: `+` separado do dígito e anel do `°` limpo. A passagem global e as âncoras ficam **inalteradas** |
| `°` lido como `9`/`0`: variante tipográfica **só** quando corroborada por outra leitura com os mesmos dígitos | `corghi_reference.dart` | Padrão documentado nos registos anteriores. Não acrescenta unidade |
| Corroboração de sinal: um sinal perdido deixa de gerar aviso quando duas passagens independentes leem o mesmo sinal | `corghi_reference.dart` | Sinais opostos continuam em conflito |
| Desempenho: redimensionamento linear (o cúbico era ~5× mais lento sem ganho visível) e PNG temporários com compressão 1 (sem perdas) | `ocr_preprocess.dart` | Preparação de 2,49 s para 1,96 s. Células ~1,2 s (servidor de desenvolvimento, não telemóvel) |

## 4. Testes

`flutter analyze` sem problemas. **97 testes aprovados** (77 antes). Novos: corroboração de sinal, variante tipográfica do grau, semântica de tinta, contagens e PDF (vazio / não lido / posição), seleção de releitura por eixo, recortes nativos com recurso à imagem preparada, contraste adaptativo (mantém uma separação que o ganho fixo fecha), ida e volta JSON do registo e reprodução com tinta e recortes gravados, e versão consistente com o pubspec.

Os testes usam caixas simuladas e imagens sintéticas. **Não medem a precisão do ML Kit em fotografias reais.** A validação na foto real feita aqui cobre a medição de tinta e a qualidade visual dos recortes, não o reconhecimento.

## 5. Limitações e riscos

- O efeito real no reconhecimento só se mede no telemóvel, ou num emulador Android com ML Kit (ver ponto 7).
- Os recortes podem aumentar o tempo de leitura (até 30 chamadas ML Kit pequenas, contra 23 antes). O registo inclui os tempos por fase.
- O `-` sob reflexo intenso continua irrecuperável a partir do canal azul. Captar sem reflexo continua a ser a medida mais eficaz.
- A falta de `°` continua a gerar aviso quando nenhuma passagem o lê. Ver a decisão pendente no ponto 7.
- A linha do ângulo de impulso, quando o rótulo não é reconhecido, continua sem leitura. O registo dirá se é o rótulo ou a geometria.

## 6. Próximo teste físico (5 minutos)

1. Instalar o APK desta versão por cima da atual (ver instruções na entrega).
2. Capturar → abrir a **mesma** fotografia guardada → esperar pela leitura.
3. Fotografar o ecrã do resumo de leitura e gerar o PDF, como antes.
4. «Diagnóstico técnico» → **Exportar diagnóstico da leitura** → guardar ou enviar o JSON e anexá-lo à próxima sessão.
5. Opcional: repetir com uma segunda fotografia do mesmo ecrã com outro ângulo ou distância.

Com o JSON, a leitura real passa a fixture de regressão. Cada alteração seguinte é medida contra ela antes de chegar ao telemóvel.

## 7. Decisões pendentes do responsável

- **Fotografias de validação no CI.** Os runners do GitHub Actions suportam emulador Android com ML Kit real. Isso permitiria medir automaticamente cada commit. O repositório é público. Opções: (a) fotografias encriptadas no repositório com a chave num segredo do Actions, (b) repositório privado de validação, (c) manter só os registos JSON. Recomendação: (a) para a foto de referência, que não tem dados de clientes.
- **Unidade ao nível do ecrã.** O `°` é uma propriedade do ecrã (configuração de unidades da CORGHI), não de cada célula. Quando muitas células do mesmo ecrã mostram `°` explícito e a célula tem o mesmo formato de duas casas, o aviso "unidade a confirmar" é ruído. Mudar isto toca na regra "nunca inventar unidades", por isso requer decisão explícita.
