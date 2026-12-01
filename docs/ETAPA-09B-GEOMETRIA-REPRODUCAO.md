# Etapa 09B — Reprodução do OCR real, geometria validada e assinatura de teste

Versão `0.3.0-pilot.3+20`. Branch `claude/multipneus-alignment-transfer-l9h6um`.

## 1. Ponto de partida reproduzido

O primeiro diagnóstico real da Pilot 2 (telemóvel, 01/12/2026) foi reproduzido offline com o código do APK (`2ffa461`). Visualização e avisos coincidem nas 52 células, e os contadores também: 25 sem avisos, 14 duvidosos, 4 vazios, 9 não lidos, prioritário 14/15. A fotografia usada na análise é o mesmo ficheiro que o telemóvel leu (SHA-256 igual ao do registo).

O registo, a fotografia e a transcrição estão **só** no repositório privado de validação. Este documento contém apenas métricas agregadas.

## 2. Causas encontradas no registo

| Problema | Causa demonstrada |
| --- | --- |
| Traseiro sem releituras nem tinta | Só um «Tolerância» traseiro reconhecido. O parser estimava as colunas a partir do dianteiro, e a 09A bloqueava qualquer medição com geometria estimada. Os números traseiros alinham-se, porém, em colunas nítidas (L≈735, G≈803, R≈866, T−≈1048, T+≈1267 px). |
| Ângulo de impulso sem valores | Rótulo `\|Āngulo de impulso`: a normalização não conhecia `ā`, por isso a linha era rejeitada antes da associação. Os valores `+00.00` e `+00.50` estavam lidos. |
| Dif. ângulo sem tinta | Rótulo `Dif. ångulo`: o mesmo problema com `å`. |
| Tol. − do esterçamento externo «Formato» | O recorte adaptativo leu `•00.00°` (o `+` como `•`) e foi descartado, porque se exigia sinal explícito. O recorte a cores leu `+00.009`. As duas leituras são compatíveis. |
| Avisos em valores corretos | `-01.00o` (`°` lido como `o`) era descartado. Faltava o `°` em 6 valores. |
| Pergunta: `_corroboratedGlyph` exige passagens distintas? | **Não exigia** (só candidatos diferentes). A documentação estava errada. Corrigido. |

## 3. Alterações

- **Rótulos**: dobragem de diacríticos latinos (`å`, `ā`, …). As marcas soltas viram espaço. Nenhuma letra é adivinhada.
- **Geometria traseira**: as colunas estimadas são validadas coluna a coluna pelo cabeçalho do próprio eixo ou por tokens numéricos de duas linhas reconhecidas, e o centro é refinado. Colunas sem evidência continuam sem medição nem releitura.
- **Confiança diferenciada**: a releitura exige geometria validada. Declarar vazio exige ainda tinta < 0,5 % e reflexo ≤ 35 %. A tinta passa a ter três estados (texto, vazio, indeterminado), e só o vazio comprovado aparece como traço no PDF.
- **Tokens**: confusões registadas são classificadas (`•`/`*` no sinal → sem sinal; `o`/`•` depois de duas casas → removido, sem criar `°`; letras nos dígitos → rejeitado). Tokens sem sinal dos recortes passam a contar como evidência de dígitos e unidade.
- **Composição**: a visualização junta componentes lidos na mesma célula. Exemplo: `+00.009` (cor) com `00.00°` (adaptativo) dá `+00.00°`, com proveniência guardada.
- **Sinal**: o `+` explícito vale por si. O `-` ao lado de uma leitura sem sinal exige uma segunda passagem distinta. Fundamento físico: o `-` é um subconjunto do `+`. As passagens são tratadas como evidência correlacionada, não independente.
- **Unidade do ecrã**: aprovada pelo responsável. `°` estabelecido quando ≥ 6 células o mostram explicitamente e não há outra unidade no ecrã. Os dígitos nunca são convertidos.
- **Releitura**: inclui notação incompleta depois das não lidas e duvidosas. Corrigiu uma regressão detetada pelo próprio teste, em que zeros perdiam o `+`.
- **Desempenho**: a imagem original orientada é partilhada em RGB bruto com a fase de células, eliminando a segunda descodificação JPEG (−730 ms localmente; a escrita custa 10–17 ms). Os tempos por subfase e o reflexo ficam no registo.
- **Build release**: o CI passa a compilar release (AOT). Todos os tempos medidos no telemóvel até agora vêm de builds debug (JIT).

## 4. Resultados demonstrados por reprodução

Comparação contra a transcrição independente (42 células preenchidas, 10 vazias).

| Conjunto | Pilot 2 no telemóvel | Código novo · só registo | Código novo · híbrido (tinta medida na foto) |
| --- | --- | --- | --- |
| Exatas / sem aviso | 30 / 25 | 38 / 36 | **39 / 37** |
| Prioritárias (15) sem aviso | 14 | 15 | **15** |
| Dianteiro (28) exatas sem aviso | 23 | 27 | **28** |
| Traseiro (14) exatas | 6 | 11 | **11** |
| Não lidas | 3 | 1 | 1 |
| Vazias comprovadas (10) | 4 | 4 | **10** |
| Erros silenciosos / inventados | 0 / 0 | 0 / 0 | 0 / 0 |

O modo híbrido mede a tinta na fotografia com o código de produção, como o telemóvel fará; os recortes vêm do registo. Nenhuma célula piorou face à Pilot 2: o teste falha se uma célula exata e sem aviso perder qualquer uma dessas propriedades.

**Ainda não demonstrável por reprodução** (exige ML Kit novo): as 3 células traseiras em falta. São a tol. + da convergência sem `+` e a tol. − da cambagem sem `-`, ambas assinaladas, e a tol. − do ângulo de impulso (`-O0.50•`, rejeitada). O registo não tem recortes traseiros, porque a Pilot 2 nunca os fez.

## 5. Validação privada

- Repositório privado `didi2003pt-pixel/alinhamento-imp-validacao` com o caso 01 (fotografia, registo, transcrição).
- Workflow «Validação OCR»: (1) reprodução dos registos contra qualquer versão pública; (2) leitura com ML Kit num emulador Android, com score e registo como artefacto privado.
- O teste de integração (`app/integration_test/ocr_validation_test.dart`) é genérico e não contém dados.

## 6. Assinatura de teste estável

- A chave privada EC P-256 é derivada no CI do segredo `MULTIPNEUS_TEST_SIGNING_SEED`. O certificado público está em `scripts/android-test-signing-cert.pem` e tem o SHA-256 `7A:C8:BA:E7:0C:95:22:37:8B:FD:30:FD:35:7E:71:CE:56:ED:00:98:7F:0B:01:56:02:D8:A7:9D:B4:38:64:B6`.
- O proxy desta sessão não permite criar segredos do Actions. O segredo tem de ser criado pelo responsável (uma vez).
- Sem o segredo, cada build usa uma chave temporária.
- Produção: separada, criada pela MULTIPNEUS, fora do repositório.

### Migração (uma vez, ao passar para a assinatura estável)

O Android recusa instalar por cima de uma app assinada com outra chave. Os builds anteriores usaram chaves de debug do runner, e não é possível verificar se coincidiam entre si.

1. Na versão atual: Definições → Cópias de segurança de teste → **Exportar** → guardar o ZIP fora da app (Transferências ou Drive) e confirmar que o ficheiro existe.
2. Desinstalar a versão atual.
3. Instalar o APK `…-teste-estavel.apk`.
4. Definições → Cópias de segurança de teste → **Restaurar** → escolher o ZIP.
5. Confirmar os PDFs de teste em Documentos.

O restauro nunca foi validado fisicamente. Se falhar, os PDFs continuam dentro do ZIP exportado. A partir daí, as versões seguintes atualizam por cima.

## 7. Limitações e riscos

- Os limiares de tinta e de reflexo foram calibrados numa só fotografia, com margens largas. Precisam de mais casos.
- A regra assimétrica do sinal assume que o OCR não acrescenta um traço vertical a um `-`. Com o moiré vertical das colunas de tolerância, isto é plausível mas não impossível. A verificação de sinal oposto por coluna de tolerância continua ativa, e o teste real mede erros silenciosos.
- O emulador aproxima o telemóvel (o mesmo modelo ML Kit, CPU diferente) mas não o substitui.
- Unidade do ecrã: com a máquina configurada para mm ou graus e minutos noutro ecrã, a regra só se aplica se essa unidade aparecer no texto reconhecido.
