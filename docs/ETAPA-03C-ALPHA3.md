# Alpha 3 — correções após teste real Android

As capturas de Alpha 2 mostram conflitos de formatação (+00.00° / 00.00 e +00.20° / +00.20), perda de sinal em valores não nulos (01.00 em Tol. -), leituras suspeitas com terceira casa (+13.139 / +13.13; 00.009) e eixo traseiro vazio.

A alteração distingue diferenças de símbolo/zero de divergências numéricas e de sinal; conserva candidatos originais e não arredonda nem inventa sinais ou unidades. Candidatos sem sinal não nulo, sem símbolo angular ou com formato suspeito são assinalados. Para o eixo traseiro, tenta geometria dianteira apenas se os rótulos traseiros forem detetados independentemente e a deslocação for limitada. Mostra diagnóstico por eixo. A causa exata das células traseiras vazias na foto não está confirmada; a recuperação pode falhar se os rótulos também estiverem ausentes. Nenhum valor é confirmado ou emitido como relatório de cliente.

Os testes reproduzem os conflitos observados e a ausência simulada de cabeçalhos. Não substituem o teste real da fotografia. Sem alteração na câmara, galeria, armazenamento, PDF ou main.