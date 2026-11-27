# Teste de aceitação — Alpha 7

Requisito: não obrigar a editar ou confirmar campos manualmente.

1. Instalar o APK Alpha 7, preservando as fotografias de teste originais fora da app antes de qualquer desinstalação.
2. Importar a fotografia original do banco CORGHI e selecionar Guardar e interpretar.
3. Sem abrir Corrigir valores (opcional), carregar em Gerar PDF de referências.
4. Verificar que abre uma ficha PDF com candidatos OCR, marcações de incerteza e campos não lidos; não apresentar os dados como medições reais.
5. Se desejar, alterar uma célula, reabrir a ficha e verificar que a alteração é usada. A edição não deve ser condição para a primeira ficha.
6. Repetir em modo avião. Não utilizar dados reais de clientes.

Critérios de bloqueio: não abre PDF sem revisão; valores desaparecem ou são inventados; ecrã não identificado tratado como medição; erro ao gerar a ficha.
Os testes widget usam OCR simulado e verificam a disponibilidade do botão, não substituindo o ensaio de renderização do PDF em Android. Branch isolada: não altera o APK Alpha 7 em compilação.
