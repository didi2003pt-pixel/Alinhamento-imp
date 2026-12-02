# Etapa 10 — Entrega operacional (0.4.0-pilot.1+22)

Objetivo: três ações (fotografar ou importar, gerar, imprimir ou partilhar) e um documento A4 apresentável. **O OCR não foi alterado**: a reprodução do registo real dá o mesmo resultado célula a célula (`real_trace_regression_test.dart`).

## Interface

- **Início**: «Fotografar ecrã», «Importar fotografia», últimos 3 relatórios. **Documentos**: relatórios e fotografias guardados, armazenamento. **Engrenagem**: dados da oficina, cópias de segurança, privacidade, versão.
- **Depois da leitura**: tabela com os mesmos valores do PDF, campos opcionais de matrícula e veículo, interruptor «Anexar fotografia do ecrã» (ligado por omissão quando há valores a confirmar ou não lidos) e «Gerar relatório».
- O que era secundário passou para o menu ⋮: «Corrigir valores», «Ver fotografia», «Repetir leitura», «Diagnóstico técnico» (contagens, tabelas por célula, texto reconhecido, exportação do JSON).
- Ecrã que não é o de referências: «Gerar documento com a fotografia» (só a fotografia, sem valores interpretados).
- «Gerar relatório» fica fixo no fundo do ecrã; a matrícula, o veículo e o interruptor da fotografia ficam no topo, antes da tabela.
- Tabela no telemóvel: valores numa só linha (reduzem ligeiramente em ecrãs de 360 dp em vez de partir); os nomes partem só entre palavras ou depois do hífen. Verificado em capturas de 360 e 411 dp geradas nos testes, não num telemóvel.
- Relatório gerado: guardado no arquivo local e aberto com dois botões grandes, «Imprimir» e «Partilhar».

## Documento

- Cabeçalho MULTIPNEUS (vermelho, preto e branco), dados da oficina à direita, título «Valores de referência de alinhamento · Especificação do fabricante · banco de dados CORGHI EXACT LINEAR PLUS», data, matrícula e veículo, esquema de vista superior com as rodas dianteiras a vermelho.
- Uma tabela por eixo: Parâmetro, Esquerda, Direita, Tol. -, Tol. +. Os valores globais ocupam as colunas Esquerda e Direita.
- Retirado do documento: contagem de campos revistos, explicações do OCR, texto de desenvolvimento, parágrafos longos, `N/A`.
- Mantido, de forma curta: `*` com fundo âmbar = valor a confirmar; «Não lido»; legenda de duas linhas, só quando é necessária. Rodapé: aplicação, data e hora, «Versão piloto», página.
- Página 2 opcional: fotografia do ecrã, endireitada e recortada à tabela, com a indicação «os valores não foram alterados».

## Fotografia endireitada

`screenCropFor` usa os rótulos da tabela e os números lidos (≥ 6) para o retângulo, e a mediana das inclinações entre números da mesma linha para o ângulo (limitado a ±8°). `prepareScreenPhoto` corre num isolate: orientação EXIF, recorte, rotação, redimensionamento a ≤ 1800 px, JPEG 88. Não há filtros nem edição de píxeis. Na fotografia de referência: inclinação −0,29°, cerca de 2,2 s neste contentor.

Ecrãs ainda não interpretados ficam com a fotografia inteira. Um recorte ao texto poderia cortar mostradores ou gráficos sem texto, e não há fotografias desses ecrãs para o validar.

## Correção feita durante a revisão do PDF

A legenda dizia «Não lido: valor presente no ecrã mas não reconhecido». «Não lido» inclui células com tinta indeterminada ou não medida, que podem estar vazias. A legenda passou a «Não lido: não reconhecido automaticamente; consultar …». Um teste impede a palavra «presente».

## Resultado na fotografia de referência (reprodução híbrida, tinta medida na foto)

Dianteiro: todos os valores impressos coincidem com a fotografia, e as linhas vazias («Ângulo incluso», «Dif. ângulo de esterçamento») são omitidas. Traseiro: 4 células marcadas com `*` e 1 «Não lido» (Tol. − do ângulo de impulso). Das marcadas, 3 mostram o valor com sinal omitido ou não corroborado. Zero erros silenciosos. Esta é uma única fotografia e não prova o comportamento noutras.

## Testes

`flutter analyze` sem avisos; 117 testes aprovados, 1 ignorado (o de regressão real sem a variável); com `MULTIPNEUS_VALIDATION_DIR`, a regressão real passa. Novos: `report_values_test`, `screen_photo_test`, `workshop_profile_test`; atualizados os testes de PDF, de fluxo e de interface.

## Limitações

- Documento de **referências**, não de medições. Continua sem relatório de cliente até haver fotografias reais dos ecrãs de medição.
- Esquema do veículo genérico; não representa valores.
- Fonte Helvetica do PDF limitada a Latin-1 (suficiente para português).
- A interface nova não foi vista num telemóvel. Por validar fisicamente: leitura, impressão real, partilha, atualização sobre a instalação.

## 10B — Ficha de cliente (0.4.0-pilot.2+23)

Pedido: um PDF com aspeto de documento oficial da oficina, para entregar ao cliente. **Substitui** o que acima se diz sobre a página 2 e o interruptor «Anexar fotografia do ecrã».

- Removidos do PDF: a página com a fotografia, o rodapé («MULTIPNEUS Alignment Center · data», «Versão piloto», paginação), o esquema do veículo e as duas legendas («Valor a confirmar…», «Não lido…»).
- Mantidos: o logótipo e os dados da oficina (configurados nas Definições; vazios se não houver), o título «Valores de referência de alinhamento · Especificação do fabricante · base de dados CORGHI EXACT LINEAR PLUS», a data, a matrícula e o veículo (opcionais) e as tabelas dos dois eixos.
- Campos assinalados: o valor duvidoso mantém o valor com `*` e fundo âmbar. As células não reconhecidas e as que não têm valor apresentável passam a «Por verificar *» (antes «Não lido» e «Confirmar *»). Continuam visíveis e distintas do vazio. Só quando existe algum campo assinalado aparece, a 9,5 pt e a preto, a linha «**Observações:** campos assinalados requerem verificação manual.».
- O título continua a dizer «Valores de referência» e «Especificação do fabricante». Um título como «Ficha de alinhamento» faria o cliente ler as referências como medições do seu carro (restrição 7).
- A versão da aplicação fica nas propriedades do PDF (`creator`), para rastreabilidade sem texto visível.
- Interface: sai o interruptor da fotografia. O documento só com a fotografia do ecrã de referências passa para o menu ⋮ («Documento com a fotografia do ecrã»), fora do fluxo normal. O aviso no ecrã diz que os campos com `*` saem assinalados e como entregar sem marcas (confirmar no ecrã do alinhador → ⋮ → Corrigir valores, que continua opcional).

Na fotografia de referência (reprodução com a tinta medida na foto), a ficha ocupa uma página: o dianteiro sem marcas; o traseiro com 4 campos com `*` e 1 «Por verificar *»; e a linha de observações.

Testes: `flutter analyze` sem avisos; 117 aprovados e 1 ignorado; regressão real aprovada. Os testes de PDF verificam a ausência de «Não lido», «Versão piloto», «piloto», «1/1», «página», «fotografia» e «Valor a confirmar», e que a ficha tem sempre uma página.
