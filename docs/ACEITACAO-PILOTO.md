# Aceitação da versão piloto

Estado: experimental. Nenhum APK debug é uma versão de produção. Aprovação da ideia pela oficina não equivale à certificação da precisão técnica.

## Instalação / distribuição
- O APK de teste deve passar análise estática e todos os testes automatizados antes de ser publicado.
- Cada artefacto contém APK, commit, execução CI, versão das ferramentas, dependências efetivamente resolvidas e SHA-256. Verificar os hashes após descarregar; hash não equivale a assinatura de confiança.
- Testar atualização por cima da instalação existente. Se Android recusar assinatura incompatível, não desinstalar antes de exportar/confirmar recuperação dos documentos.
- Definir e guardar chave de produção em local privado sob controlo da MULTIPNEUS. Nunca colocar a chave, palavras-passe ou dados reais neste repositório público. A assinatura definitiva e iOS continuam pendentes.

## Teste de aceitação A — fluxo local
1. Ativar modo avião; abrir aplicação, fotografar ou importar a mesma referência.
2. Gerar PDF sem editar números, confirmar que a imagem original permanece intacta.
3. Fechar completamente a aplicação e reabrir; localizar PDF por data/matrícula fictícia, confirmar conteúdo e partilhar/imprimir um exemplar de teste.
4. Exportar ZIP de teste v2 e guardar fora da aplicação. Confirmar existência no destino e não apenas abertura da folha de partilha.
5. Restaurar num dispositivo de teste ou perfil separado, confirmar bytes, datas, identificação, imagens, abertura do PDF e pesquisa. Repetir com documentos já existentes e verificar que não são substituídos. Importar apenas arquivos próprios; duplicados podem surgir.
6. Confirmar que ZIP inválido, alterado e fora do limite não afeta documentos existentes. Testar falta de espaço e interrupção durante restauro. Os limites atuais não são defesa completa contra ZIP hostil nem há transação global em interrupção abrupta. ZIP sem encriptação e sem SQLite de clientes: utilizar somente dados fictícios nesta fase.

## Teste de aceitação B — precisão
- Comparar fonte e PDF célula a célula, incluindo sinal, unidade, eixo e lado; os campos vazios não são zeros.
- Priorizar os sete valores nominais dianteiros e oito tolerâncias associadas; alvo de correspondência integral nos campos legíveis do conjunto de validação, sem inventar valores. Registar também King Pin e restantes parâmetros dianteiros/traseiros.
- Obter diferentes fotografias e o ecrã de resultados finais real; confirmar notação e semântica das tolerâncias. Não transformar resumo do banco em medições de cliente.
- Medir tempo do processo e confirmar que o operador não tem de corrigir números obrigatoriamente.
- Um relatório profissional só é libertado depois da validação de medições reais e da proteção dos dados, com assinatura estável e plano de recuperação.

## Evidências
Registar data, versão, commit, aparelho, cenário e resultado observado. Guardar fotografias e documentos de clientes fora do GitHub. Separar teste automatizado, teste em telefone e aprovação operacional. Nenhuma melhoria nova entra na versão candidata sem evidência; conservar a última versão funcional.
## Repetir a comparação Alpha 14, Alpha 15 e integração

1. Descarregar os ZIPs de CI aprovados. Identificar cada APK pelo commit, nome de versão e SHA-256. Para a Alpha 15 e a integração, extrair e executar `sha256sum --check SHA256SUMS.txt` no diretório extraído. O APK da Alpha 14 é anterior ao manifesto de integridade.
2. Utilizar um telefone ou perfil Android dedicado e verificá-lo com `adb devices`. Instalar com `adb install -r ficheiro-debug.apk` se a assinatura for compatível. Para o percurso comparativo, começar pela Alpha 14, subir para Alpha 15 e depois para a integração. Se a atualização for recusada por assinatura, usar outro perfil/aparelho limpo para esse ensaio e registar a diferença no ambiente. Preservar a instalação e os dados da oficina. Usar só matrículas fictícias e cópias de teste verificadas.
3. Guardar a fotografia original numa pasta privada do telefone e registar o hash de uma cópia local. Usar o mesmo ficheiro pela galeria, sem o reenviar ou recodificar. Com o mesmo telefone, versão do sistema, orientação e condições offline, repetir três leituras por APK. Registar latência mediana e máxima, configuração de unidade quando conhecida, resultado e diagnóstico disponível. Testar a câmara separadamente com pelo menos três novas capturas anonimizadas, registando reflexo, distância ou inclinação.
4. Gerar e arquivar o PDF em cada iteração sem editar. Comparar por eixo, parâmetro, posição e tipo (nominal ou tolerância) com transcrição visual independente. Assinalar cada célula da fonte como preenchida legível, vazia, não aplicável ou ilegível. Contar o zero explícito como preenchido. Conservar sinal, separador e anotação de unidade. Registar conflitos e os candidatos por passagem quando estiverem disponíveis no diagnóstico local. Guardar a grelha, os PDFs e os diagnósticos fora do Git.
5. Abrir novamente o PDF no histórico, verificar página A4, impressão a preto e branco, identidade opcional, aviso de teste e distinção entre conflito e falta de leitura. Exportar ZIP v2 da compilação anterior e restaurar num perfil de teste. Comparar bytes dos PDFs e fotografias e confirmar data, identidade, rascunho e arquivo pré-existente. Este procedimento não autoriza gravar dados reais.

| Métrica | Cálculo por APK, separado por eixo e conjunto prioritário |
| --- | --- |
| Reconhecimento correto | Valores numericamente corretos na célula de origem / células preenchidas e legíveis. Registar a fidelidade de notação e unidade à parte. |
| Sinal correto | Sinais explícitos reproduzidos na célula de origem / células legíveis com sinal explícito. Um sinal em falta conta como falha mesmo que o módulo coincida. |
| Associação | Candidatos associados à célula de origem / candidatos com origem visual identificável. Contar trocas de posição separadamente. |
| Erro ou omissão | Contagens de valores incorretos, células preenchidas sem leitura, conflitos tipográficos e conflitos com divergência real. Uma célula vazia sem leitura é esperada. |
| Valor inventado | Candidatos apresentados como valor sem suporte na célula da fonte, incluindo valor atribuído a célula vazia. Alvo zero. |
| Desempenho e PDF | Mediana e máximo de leitura, tempo até abrir o PDF e PDFs arquivados / tentativas elegíveis. Registar memória quando o aparelho disponibilizar medição. |
| Integridade | Ficheiros recuperados com SHA-256 igual / ficheiros esperados, consistência de metadados e contagem de documentos pré-existentes preservados. |

A aprovação do conjunto exige 100% de correspondência nos campos dianteiros preenchidos e legíveis, zero valores inventados e zero trocas de posição, com cobertura traseira comparada à base. As três repetições da mesma fotografia medem repetibilidade. A avaliação de generalização usa capturas independentes e fotos de ecrãs reais de medição.
