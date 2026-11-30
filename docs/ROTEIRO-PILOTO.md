# Roteiro de implementação MULTIPNEUS

A [auditoria](AUDITORIA-PILOTO.md) documenta as versões, a amostra de referências, os limites do OCR e o estado de armazenamento e distribuição. O [protocolo de aceitação](ACEITACAO-PILOTO.md) define o ensaio físico. Manter a última versão funcional disponível e congelar cada conjunto de validação antes de medir alterações.

| Fase | Entrega e critério para avançar |
| --- | --- |
| A · Auditoria | Confirmar branches, APKs, análise/testes locais e a diferença entre referências e medições. Reunir evidência da regressão com a mesma imagem e o mesmo aparelho. |
| B · Consolidação | Integrar sobre a Alpha 15 validada, incluindo o restauro experimental e o domínio de medições. Versionar a compilação de teste e validar geração automática, arquivo, pesquisa, partilha, impressão e recuperação. |
| C · Reconhecimento | Validar primeiro os sete nominais dianteiros e as oito tolerâncias prioritárias, depois restantes dianteiros e traseiros. Assegurar correspondência integral nos campos dianteiros preenchidos e legíveis do conjunto de validação, zero valores inventados e zero trocas de posição. Comparar latência, memória e erros por cenário. Preservar candidatos e bloquear decisões onde a evidência diverge. |
| D · Relatório | Obter exemplos anonimizados dos ecrãs reais de resultados e das variantes de unidade. Integrar parser de medições, associação por chave e fase, referências e limites verificados, número persistente, preservação da foto e revisão opcional. Validar PDF A4 em cor e preto e branco. A emissão a clientes permanece bloqueada enquanto os campos, limites e unidades não estiverem validados. |
| E · Estabilização | Preparar esquema SQLite versionado para persistência e migrações, consistência entre ficheiros e metadados, gestão de espaço e recuperação de falhas. Proteger exportações, limitar descompressão, validar integridade antes de publicar o restauro e testar atualização incremental. Manter o leitor ZIP v2 para cópias próprias de teste. Validar acessibilidade, tempo de leitura e permissões mínimas. |
| F · Beta | Teste controlado com identificadores fictícios em Android e iOS físicos. Primeira abertura em modo avião, câmara, galeria, arquivo, pesquisa, partilha, impressão e recuperação validada no outro dispositivo. Usar capturas anonimizadas fora do GitHub e comparar com transcrição independente. A oficina confirma o fluxo sem edição obrigatória. |
| G · RC1 | Assinatura definitiva sob controlo da MULTIPNEUS, recuperação da chave ensaiada, atualização sem perda de dados, revisão de permissões e de backup do sistema, evidência de testes físicos, proteção de arquivo e aprovação operacional. Android release APK/AAB conforme canal aprovado. iOS arquivado em macOS/Xcode, assinatura Apple e validação em TestFlight. |
| H · 1.0 | Aprovação explícita para produção, validação técnica e operacional concluída, política de retenção e recuperação acordada e plano de suporte documentado. |

## Experiências OCR

Comparar a mesma entrada em todos os braços, incluindo um conjunto reservado com valores assimétricos, negativos, positivos e zeros. Usar o ML Kit local como controlo. Comparar uma mudança de cada vez: recorte/alinhamento geométrico, contraste, segmentação por linha/célula ou reconhecimento numérico especializado. Medir ganhos e perdas nos dois eixos, tempo de leitura, memória e taxa de rejeição segura. Adotar outra biblioteca apenas com vantagem observada e viabilidade offline em Android e iOS. Preservar a fotografia original.

## Dependências externas para distribuição

- **Oficina** — disponibilizar capturas anonimizadas de resultados iniciais/finais, variantes de notação e logótipo/contactos oficiais. Confirmar no aparelho as unidades configuradas, sem tocar na máquina.
- **Android** — o responsável do produto escolhe o canal (APK assinado para distribuição controlada ou AAB para Google Play), cria/guarda a chave em infraestrutura privada, prepara o processo de recuperação e autoriza a assinatura do release. Ensaiar atualização e restauro antes de substituir o piloto.
- **iOS** — o responsável disponibiliza acesso a macOS/Xcode e equipa Apple Developer. Registar o identificador no Apple Developer e a aplicação no App Store Connect, configurar Signing & Capabilities do Runner, compilar o arquivo release com `flutter build ipa --release`, enviar para TestFlight e validar no iPhone. Guardar perfis, certificados e credenciais fora do Git.
