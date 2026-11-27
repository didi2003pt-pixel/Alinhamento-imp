# Etapa 03A — OCR experimental local

Branch isolada, baseada na etapa 02. Não integrar sem validação do APK e da captura no dispositivo.

- Google ML Kit Text Recognition através do plugin Flutter 0.15.1, modelo latino integrado no Android. Sem API key nem envio de imagens pelo nosso código.
- Abrir Capturar, guardar imagem e tocar na captura guardada; selecionar Ler fotografia. Verificar texto bruto e classificação do ecrã.
- Não interpretar números, associar linhas e colunas ou gerar PDFs nesta fase. Todo o texto é não confirmado. O ecrã de referência «Resumo dos dados do banco» é identificado quando possível; qualquer outro tipo permanece não confirmado. Todos ficam bloqueados para emissão.
- Testes de classificação e preservação do texto. Não constituem validação da precisão do OCR real.
- Testar em modo avião com imagens fictícias ou anonimizadas: referência, resultados reais anonimizados quando disponíveis, reflexo, texto desfocado, sinais negativos, graus e minutos. Comparar visualmente o texto bruto.
- iOS: SDK requer 15.5+, configuração do projeto inicial ajustada; Podfile e arquitetura ainda precisam de validação e build macOS/Xcode. Não há IPA nesta etapa.
- Próxima etapa: parser por posição de linha/coluna usando amostras reais confirmadas e revisão humana de valores; nunca assumir se um ponto significa decimal ou minutos. Só depois gerar PDF.
- APK debug experimental; não substituir uma instalação com documentos reais e não carregar dados no GitHub.

Referências: https://pub.dev/packages/google_mlkit_text_recognition/versions/0.15.1 e https://developers.google.com/ml-kit/vision/text-recognition/v2/android
