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
- [ ] 01 — Base Flutter, identidade visual, navegação Início / Novo relatório / Histórico / Definições e primeiro APK de teste.
- [ ] 02 — Câmara, galeria, qualidade da captura e armazenamento local.
- [ ] 03 — OCR e parser CORGHI com testes de sinais, unidades, campos ausentes e tipos de ecrã; requer fotografias reais anonimizadas dos resultados.
- [ ] 04 — Revisão técnica e PDF A4 profissional com dados confirmados.
- [ ] 05 — Histórico persistente, pesquisa, partilha e gestão de documentos.
- [ ] 06 — Exportação/restauro de cópias de segurança, testes de armazenamento e privacidade.
- [ ] 07 — Testes na oficina, pacote Android assinado e distribuição iOS assinada.

Cada etapa: alteração pequena, testes, artefacto quando aplicável, validação do utilizador antes de prosseguir. Sem publicar dados de clientes.

## Instalação e distribuição
Android: APK de teste através de GitHub Actions/artefactos; APK de produção assinado com chave preservada para futuras atualizações. iOS: build macOS/Xcode, assinatura e canal Apple autorizado (TestFlight para testes, distribuição definitiva a definir). Não é possível instalar um IPA arbitrário como um APK. TestFlight tem validade limitada por build.

## Estado

O piloto Android tem captura/importação, OCR local para o resumo do banco CORGHI, geração e arquivo automáticos de PDFs de referências, pesquisa, partilha, impressão e exportação/restauro experimental. A ficha de referências é um documento de teste. A emissão para clientes depende da validação de ecrãs reais de medições e da proteção e recuperação dos dados. Consulta o [roteiro](docs/ROTEIRO-PILOTO.md) e o [protocolo de aceitação](docs/ACEITACAO-PILOTO.md).
