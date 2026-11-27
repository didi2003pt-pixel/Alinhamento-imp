# Validação técnica antes de emitir PDF

A leitura OCR atual produz texto bruto e não aprova qualquer relatório. A fotografia conhecida «Resumo dos dados do banco» apresenta referências e tolerâncias, não medições do cliente; não deve ser utilizada como resultado final.

## Estrutura a validar com fotografias reais anonimizadas
- Origem da imagem (identificador da captura) e tipo de ecrã confirmado.
- Veículo e matrícula confirmados; momento inicial/final/referência separados.
- Cada valor: eixo, roda ou parâmetro global, nome do parâmetro, texto original, sinal, unidade explícita, precisão, valor confirmado e estado de revisão.
- Conservar zero legítimo e valor ausente como estados diferentes.
- Nunca inferir o separador de graus decimais ou graus/minutos; unidade ambígua exige confirmação.
- Nunca atribuir um valor global a uma roda nem copiar valores de referência como medição.
- Tolerâncias só quando presentes e associadas ao veículo correto; cor verde/vermelha apenas com unidades e limites verificados.
- Não emitir relatório se não existir medição final confirmada; informação inicial ausente deve ser explicitada, não inventada.
- Guardar captura original, dados confirmados e versão do relatório, com consentimento e acesso adequado.

## Critérios de aceitação da próxima etapa
Amostras reais anonimizadas de ecrãs antes/depois ou resumo de resultados; conjunto de testes com sinais negativos, zero, valores em falta, reflexos, colunas trocadas, unidade ambígua e ecrã de referência. Comparação humana de todos os campos antes de validar emissão. Este documento é um contrato de desenho, não um parser implementado.
