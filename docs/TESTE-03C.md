# Aceitação da leitura CORGHI — fotografia de referência

Testes automatizados de associação espacial com caixas OCR simuladas e valores transcritos visualmente da amostra. Não medem o desempenho real do ML Kit nem a precisão da foto. O ficheiro de teste contém 15 linhas (10 dianteiras e 5 traseiras), 42 células preenchidas e 3 linhas integralmente vazias. Os dados são referências, nunca medições. O ficheiro original não está no GitHub.

## Ensaio no Android
1. Usar a mesma fotografia original, sem recortar nem converter. Guardar a fotografia fora da app antes de qualquer desinstalação.
2. Capturar > Importar da galeria > Guardar e interpretar.
3. Confirmar que a imagem inteira aparece e a leitura se inicia automaticamente.
4. Registar o número de linhas com candidatos e se a segunda passagem de contraste azul foi executada.
5. Comparar todos os valores e sinais com a fotografia original. A cambagem traseira de ambas as rodas é -01.75°, não +01.75°. Ausências e conflitos devem permanecer explícitos.
6. Repetir em modo avião, sem emitir documentos de clientes.
7. Registar capturas da tabela completa e do diagnóstico se faltarem valores. Não considerar a leitura validada apenas por ter identificado os títulos ou as linhas.

O APK em compilação na branch etapa-03c-tabela-corghi permanece intacto. A branch de regressão acrescenta testes e documentação, não funcionalidades. Sem merge para main. Ainda falta uma fotografia real do ecrã de resultados finais para desenvolver/validar a emissão de relatório de cliente.