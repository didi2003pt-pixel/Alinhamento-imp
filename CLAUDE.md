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
.github/workflows/   android.yml: análise, testes, APK debug com SHA-256 (push em claude/**)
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
  prepareOcrImages (ocr_preprocess.dart): orientação EXIF, redução a ≤2400 px, imagem azul de ganho fixo
  ML Kit: passagem original + passagem azul ─► OcrPage (ocr_trace.dart, independente do motor)
  interpretReferencePages (ocr_trace.dart)  ← função pura, igual no telemóvel e em replay
    parseCorghiReference (corghi_reference.dart): rótulos + cabeçalhos ─► 15 linhas × 5 colunas
    CellEvidence.measure: tinta azul por célula, a partir da foto original numa só descodificação
    selectRereadTargets: dianteiro prioritário → restante dianteiro → traseiro; ignora vazias comprovadas
    releitura 1: recorte nativo com contraste adaptativo (OcrPass.blueCrop)
    releitura 2: recorte nativo a cores para células ainda duvidosas (OcrPass.originalCrop)
  ─► List<ReferenceRow> + diagnósticos + OcrTrace (só em memória)
ReferenceReadCounts / ReferencePdf (A4, uma página) / arquivo local / partilha / impressão
```

O motor de relatórios de medições (`domain/measurement.dart`, `report/report_pdf.dart`) é experimental e não está ligado ao OCR.

## Regras de evidência do OCR (`ReferenceCell`)

- Cada célula guarda **todos** os candidatos e a sua proveniência (`readings`: passagem, caixa, recorte). Nenhuma passagem apaga outra.
- Magnitudes diferentes ou sinais explícitos opostos dão `Conflito`. Nunca se escolhe arbitrariamente.
- Um sinal perdido não contradiz um sinal lido. Só deixa de haver aviso quando **duas passagens independentes** leem o mesmo sinal explícito.
- O `°` lido como terceira casa decimal `9`/`0` é uma variante tipográfica **apenas** se outra leitura tiver exatamente os mesmos dígitos. Nunca é aceite sozinho e nunca acrescenta unidade.
- Tinta (`ink`): cobertura de texto azul medida na fotografia. Com `< 3 %` a célula está vazia na origem (traço no PDF). Um valor numa célula sem tinta é dúvida de posição. Com tinta e sem leitura, a célula é «Não lido». A tinta nunca cria valores. Colunas estimadas a partir do outro eixo não são evidência física: nesse eixo não se mede tinta nem se relê.
- Relações matemáticas (por exemplo a coerência da convergência) servem só de diagnóstico. Nunca preenchem valores.
- Valores de teste nunca entram como constantes no código de produção.

## Ciclo de validação

1. No telemóvel: Leitura de fotografia → «Diagnóstico técnico» → **Exportar diagnóstico da leitura** (JSON com o texto reconhecido, caixas, confiança, recortes, tinta e tempos, sem a fotografia).
2. O JSON entra como fixture em `app/test/fixtures/` (não contém imagem) com a transcrição independente da fotografia.
3. `replayTrace` reproduz a leitura sem ML Kit. `test/support/reference_scoring.dart` mede valores corretos, sinais errados, conflitos, não lidos, inventados e **erros silenciosos** (valor errado sem aviso, a falha crítica).
4. Uma alteração ao parser só entra se não piorar nenhuma métrica do conjunto e mantiver zero inventados e zero erros silenciosos.

Testes com caixas OCR simuladas verificam a lógica e **não** provam precisão em fotografias reais.

## Critérios de aceitação

- Eixo dianteiro prioritário: convergência total, semi-convergência E/D, cambagem E/D e avanço E/D, mais as 8 tolerâncias associadas (15 campos). Alvo: correspondência integral nos campos legíveis do conjunto de validação, zero valores inventados e zero trocas de posição. Este alvo é um critério de aceitação do conjunto e não uma garantia universal.
- Depois, os restantes campos dianteiros e todo o traseiro, com o mesmo rigor. Não sacrificar o traseiro.
- PDF numa página A4, sem `N/A` estruturais, legível a preto e branco.
- Geração automática sem correções obrigatórias.

## Estado (01/12/2026)

- Base: `integracao-piloto-ocr-relatorios@286c673` (0.3.0-pilot.1+18, instalada e testada pelo utilizador), mais os docs de `main` e a etapa 09A nesta branch.
- Por validar fisicamente: restauro, impressão real, modo avião completo, atualização sobre a instalação existente, iOS (nunca compilado), assinatura release.
- Android usa assinatura debug. Não desinstalar a app da oficina para resolver conflitos de assinatura sem exportar e validar a recuperação.

## Entregáveis de cada intervenção

Diagnóstico, alterações, ficheiros, justificação, testes executados e resultados reais, comparação antes/depois, limitações, riscos, branch e commits, estado da compilação, link do APK quando existir, instruções de instalação pelo telemóvel (não só ADB) e próxima etapa concreta.
