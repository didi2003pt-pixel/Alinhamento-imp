# Etapa 04A — Gerador PDF de pré-visualização

Gerador local Dart com pacote pdf 3.11.3. Relatório A4, marca tipográfica provisória, identificação e data, esquema das rodas, separação por eixos, parâmetros por posição, antes/depois, estado final e legenda. Estado só é calculado com tolerâncias verificadas para o veículo. N/D quando não existe valor ou avaliação. Cabeçalho em todas as páginas marca a pré-visualização como não entregável; não há emissão comercial.

O gerador rejeita revisões bloqueadas pelo domínio, mas isso não valida a completude técnica. Nenhum botão ou fluxo de OCR/PDF foi ligado à aplicação nesta etapa. Teste com dados totalmente fictícios gera o artefacto MULTIPNEUS-PDF-DEMO; requer inspeção visual após CI. Ainda faltam amostras reais anonimizadas, integração do parser e revisão humana, contactos/logótipo oficial, persistência, partilha e assinatura estável. Não instalar dados reais nem entregar o PDF de teste ao cliente.

A branch usa o pipeline de análise/testes sem Gradle. Não integrar em main antes de validar as etapas anteriores no dispositivo.
