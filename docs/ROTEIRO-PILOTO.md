# Roteiro para piloto MULTIPNEUS

## Base de referência
Alpha 14 validada em CI e no telefone: geração direta com zero edições, sete valores nominais dianteiros prioritários coincidentes numericamente numa fotografia de referências. Persistem avisos, tolerâncias incompletas e outros campos ausentes. Não é uma medição de precisão geral. Coerência da convergência passou CI. Contraste alternativo: análise estática falhou por falta de chavetas; corrigido em dd5192e, nova validação pendente; não integrado nesta branch.

## Entregas até piloto
1. Consolidar a base aprovada e testar instalação incremental, modo avião, câmara, galeria, arquivo, matrícula, partilha e impressão.
2. Exportar ZIP de teste, depois implementar restauro validado, integridade e cópia de base de dados de clientes; proteger dados e testar recuperação real. Não gravar dados reais antes disto.
3. Obter exemplos anonimizados dos ecrãs de resultados iniciais/finais e unidades; reconhecer formato real, definir associações por eixo/lado/parâmetro, validar tolerâncias e valores contra fotografias diferentes, preservar zeros e ausências; não inferir medições a partir de referências.
4. Integrar gerador de relatório profissional, numeração persistente, histórico pesquisável e fotografia original. Manter caminho principal sem edição manual obrigatória; não emitir afirmações técnicas falsas.
5. Definir assinatura Android duradoura, preservação da chave fora do repositório, migração sem perda de dados e build iOS com assinatura Apple. Não há distribuição iOS validada.
6. Piloto controlado com documentos de teste e comparação independente, aceitação do eixo dianteiro, verificação do traseiro, envio/impressão no escritório e recuperação de dados. Só depois autorizar uso normal com clientes.

## Etapa 06A
Exportação experimental ZIP não encriptada iniciada manualmente nas definições, com fotografia, revisão e PDF de teste e metadados opcionais, manifesto versionado, máximo de 64 MiB dos ficheiros de origem. Exclui SQLite (relatórios reais ainda não integrados), ficheiros temporários e ligações simbólicas. Não é backup completo nem restauro. O sistema de partilha não comprova gravação no destino; utilizador deve confirmar. Testes automatizados e teste no telefone pendentes. Não usar dados reais nesta fase.