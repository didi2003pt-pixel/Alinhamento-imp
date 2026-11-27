# MULTIPNEUS — Alignment Center

Aplicação móvel instalável para transformar fotografias de ecrãs de alinhamento CORGHI EXACT LINEAR PLUS em relatórios técnicos PDF. Português de Portugal.

## Requisitos
- Android e iOS, com interface nativa Flutter, não PWA nem site.
- Máquina CORGHI totalmente isolada: sem Internet, rede, instalação ou alteração de software/calibração.
- Captura pela câmara ou importação da galeria; OCR local, sem serviço externo obrigatório.
- Revisão das medições antes da emissão: distinguir referência, tolerâncias, medições iniciais e finais; preservar sinais, unidades e precisão; não inventar dados. Um ecrã «Resumo dos dados do banco» não comprova medições reais.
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
| 03C | etapa-03c-tabela-corghi | [Build Alpha 2](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46042006509); análise e testes passaram; aguarda validação no dispositivo |
| 03C regressão | etapa-03c-regressao | [Testes aprovados](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46042197111), 15 linhas e 42 células de referência com coordenadas simuladas, não OCR real |
| 04 | etapa-04-pdf | [Gerador de PDF experimental aprovado](https://github.com/didi2003pt-pixel/Alinhamento-imp/actions/runs/46040560315), sem integração na app |

### Porta de qualidade antes de integrar
1. Testar Alpha 2 com a fotografia original de referências, incluindo sinais negativos, colunas e células vazias. Consultar docs/TESTE-03C.md na branch etapa-03c-regressao.
2. Obter exemplos anonimizados do ecrã de resultados de alinhamento, confirmar notação angular e implementar a associação real antes/depois. Não emitir relatório de cliente a partir de uma fotografia de referências.
3. Integrar alterações validadas numa única linha de desenvolvimento, reconciliando as branches de validação, OCR e PDF, e repetir todos os testes.
4. Implementar biblioteca, partilha e backup/restauro; definir assinatura Android estável antes de guardar dados reais. Manter a instalação existente até existir um artefacto validado e preservar as fotografias de teste antes de substituir a app.

O logótipo e os contactos oficiais ainda não foram fornecidos. O iOS não foi compilado nem assinado. A versão atual é experimental e não deve ser utilizada para emissão de documentos de clientes.
