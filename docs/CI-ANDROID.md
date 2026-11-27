# Compilação Android: recuperação de erros HTTP 429

A etapa 02 passou a análise e os testes, mas o Gradle não conseguiu resolver dependências Kotlin porque repo.maven.apache.org devolveu HTTP 429. A nova configuração de CI usa a réplica pública do Maven Central mantida pela Google, conserva os repositórios oficiais Android/Gradle, usa cache de Gradle/Flutter e faz até três tentativas com intervalo apenas em caso de 429. Os testes e a análise continuam obrigatórios. Não se alteram as dependências nem o comportamento do aplicativo.

A alteração aplica-se somente ao runner de compilação. O arquivo init não é instalado no telefone. A máquina CORGHI permanece isolada.

Referências: https://storage-download.googleapis.com/maven-central/index.html e https://docs.gradle.org/current/userguide/init_scripts.html

Estado: configuração aguardando validação pelo build. Se ocorrer falha diferente, analisar o log antes de repetir. Não contornar verificações de qualidade.
