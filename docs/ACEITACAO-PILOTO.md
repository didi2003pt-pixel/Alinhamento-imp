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