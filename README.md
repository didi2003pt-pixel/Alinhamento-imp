# MULTIPNEUS — Alignment Center

Aplicação móvel instalável para transformar fotografias de ecrãs de alinhamento CORGHI EXACT LINEAR PLUS em relatórios técnicos PDF. Português de Portugal.

## Requisitos
- Android e iOS, com interface nativa Flutter, não PWA nem site.
- Máquina CORGHI totalmente isolada: sem Internet, rede, instalação ou alteração de software/calibração.
- Captura pela câmara ou importação da galeria; OCR local, sem serviço externo obrigatório.
- Fluxo principal obrigatório: fotografar → leitura automática local → gerar PDF, sem confirmação campo a campo nem edição obrigatória. Correções manuais opcionais, preservadas e identificadas. Assinalar valores incertos ou não lidos; não inventar sinais, algarismos ou unidades. Distinguir referências, tolerâncias e medições reais. Um ecrã «Resumo dos dados do banco» não comprova medições reais. PDFs de teste não são documentos de clientes.
- PDF A4 com identidade MULTIPNEUS, identificação do veículo, data, número de relatório, valores disponíveis, tolerâncias e estado quando verificável. Dados ausentes explicitamente identificados.
- Histórico pesquisável por matrícula, data e veículo; abrir, partilhar e reimprimir PDFs; conservar fotografia original.
- Persistência local em SQLite e ficheiros privados da aplicação. Cópia de segurança e restauro explícitos antes de utilização em produção; controlar acesso e espaço ocupado, sem eliminar relatórios automaticamente.
- Partilha do PDF através do sistema operativo (WhatsApp, e-mail, ficheiros, impressão compatível). O escritório recebe o ficheiro por partilha; sincronização automática entre dispositivos é opcional futura e requer desenho separado.
- Sem contas, servidor, subscrição ou API externa obrigatórios para o núcleo offline.
- Não colocar fotografias reais, matrículas, documentos de clientes, chaves ou credenciais neste repositório público.

## Arquitetura proposta
Flutter/Dart (Android/iOS), SQLite para metadados, diretório privado da aplicação para PDF e fotos, OCR executado no dispositivo, gerador PDF local. Separar apresentação, domínio, leitura, armazenamento e exportação. Dependências e SDK serão fixados e validados no primeiro build.

## Entregas incrementais
- [x] 00 — Especificação e limites do projeto.
- [x] 01 — Base Flutter, identidade visual, navegação Início / Novo relatório / Histórico / Definições e primeiro APK de teste.
- [ ] 02 — Câmara, galeria, qualidade da captura e armazenamento local.
- [ ] 03 — OCR e parser CORGHI com testes de sinais, unidades, campos ausentes e tipos de ecrã; requer fotografias reais anonimizadas dos resultados.
- [ ] 04 — Revisão técnica e PDF A4 profissional com dados confirmados.
- [ ] 05 — Histórico persistente, pesquisa, partilha e gestão de documentos.
- [ ] 06 — Exportação/restauro de cópias de segurança, testes de armazenamento e privacidade.
- [ ] 07 — Testes na oficina, pacote Android assinado e distribuição iOS assinada.

Cada etapa: alteração pequena, testes, artefacto quando aplicável, validação do utilizador antes de prosseguir. Sem publicar dados de clientes.

## Instalação e distribuição
Android: APK de teste através de GitHub Actions/artefactos; APK de produção assinado com chave preservada para futuras atualizações. iOS: build macOS/Xcode, assinatura e canal Apple autorizado (TestFlight para testes, distribuição definitiva a definir). Não é possível instalar um IPA arbitrário como um APK. TestFlight tem validade limitada por build.

## Estado de validação (27/11/2026)

O main mantém a versão 0.1.0, instalada e testada no Android. As funcionalidades em desenvolvimento estão isoladas; os testes de código não substituem a validação no telefone.

| Etapa | Branch | Evidência |
|---|---|---|
| 01 | main | Interface e navegação confirmadas pelo utilizador |
| 02 / 03A | etapa-03a-ocr | APK Alpha 1 instalado; câmara, galeria, armazenamento e leitura de texto confirmados; precisão numérica insuficientemente avaliada |
| 03B | etapa-03b-validacao | [Testes de domínio aprovados](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46040129409) |
| 03C | etapa-03c-tabela-corghi | [Build Alpha 2](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46042006509); teste real mostrou falsos conflitos, perda de sinais e eixo traseiro vazio |
| 03C regressão | etapa-03c-regressao | [Testes aprovados](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46042197111), 15 linhas e 42 células de referência com coordenadas simuladas, não OCR real |
| 03D | etapa-03d-revisao | [Alpha 4](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46045429344); teste real recuperou convergência e cambagem traseiras; interface de revisão abriu; ângulo de impulso e outras células ainda ausentes |
| 03E / 04A | etapa-03e-rascunhos | [Alpha 5](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46045892973); rascunhos e PDF de teste integrados; teste real revelou obrigatoriedade indevida de confirmação manual |
| 04C | etapa-03e-rascunhos | [Alpha 7](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46048652467); geração direta sem edição confirmada no Android com 0 de 52 campos revistos; PDF visualizado; precisão OCR ainda insuficiente |
| 04E | etapa-04c-fluxo-teste | [Alpha 8](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46050069814); interface simplificada e sinalização de formatos inválidos; APK disponível, teste em dispositivo pendente |
| 05B | etapa-05a-arquivo | [Alpha 9](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46051419888); arquivo automático de PDFs de teste, consulta e pesquisa por data; análise e testes passaram, APK em compilação |
| 05C | etapa-05c-partilha | [Alpha 10](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46051644668); configuração nativa de partilha/impressão testada em CI, interação real pendente |
| 03F | etapa-03f-sinais-ocr | [Testes de recuperação de sinais](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46051823367); código experimental, testes em execução |
| 04 | etapa-04-pdf | [Gerador de PDF experimental aprovado](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46040560315), sem integração na app |

### Prioridade operacional — eixo dianteiro (27/11/2026)

O utilizador confirmou que o trabalho diário da oficina se concentra no eixo dianteiro. A prioridade de desenvolvimento e validação do OCR é, portanto, o eixo dianteiro, mantendo o traseiro completo e com o mesmo rigor técnico.

- P0: convergência total, semi-convergência esquerda/direita e cambagem esquerda/direita; validar também ângulo de avanço esquerdo/direito e tolerâncias associadas.
- P1: restantes parâmetros dianteiros presentes no ecrã (inclinação King Pin, ângulo incluso, diferença de esterçamento, esterçamento máximo interno/externo e desalinhamento), distinguindo os campos realmente vazios.
- P2: eixo traseiro completo, sem suprimir campos nem relaxar critérios de exatidão.

Critério de aceitação dianteiro: comparar automaticamente extração e PDF com a transcrição independente das fotografias de teste, por célula, incluindo sinal, casas, unidade, eixo, lado e coluna. Alvo: 100% de correspondência nos campos dianteiros preenchidos e legíveis do conjunto de validação, zero valores inventados e zero trocas de posição. Reportar os campos não lidos e os conflitos separadamente; ausência de aviso não prova exatidão. O conjunto deve abranger fotografias e valores diferentes, incluindo sinais negativos e valores assimétricos. Não confundir referências do banco com resultados medidos. A geração do PDF experimental não exige correção manual; os critérios acima são condições de validação para utilização profissional, não um formulário obrigatório na oficina.

### Porta de qualidade antes de integrar
1. Geração automática com zero edições confirmada na Alpha 7. Na próxima versão instalável com arquivo e partilha, testar geração em modo avião, reabertura após fechar a app, consulta por data e partilha/ impressão de teste. Verificar os números contra a foto; melhorar OCR antes de uso profissional. Não instalar builds intermédios desnecessariamente.
2. Obter exemplos anonimizados do ecrã de resultados de alinhamento, confirmar notação angular e implementar a associação real antes/depois. Não emitir relatório de cliente a partir de uma fotografia de referências.
3. Integrar alterações validadas numa única linha de desenvolvimento, reconciliando as branches de validação, OCR e PDF, e repetir todos os testes.
4. Implementar biblioteca, partilha e backup/restauro; definir assinatura Android estável antes de guardar dados reais. Manter a instalação existente até existir um artefacto validado e preservar as fotografias de teste antes de substituir a app.

O logótipo e os contactos oficiais ainda não foram fornecidos. O iOS não foi compilado nem assinado. A versão atual é experimental e não deve ser utilizada para emissão de documentos de clientes.
