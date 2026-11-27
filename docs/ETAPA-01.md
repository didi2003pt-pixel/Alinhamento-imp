# Etapa 01 — Base móvel v0.1.0

Estado: código inicial, sujeito a validação do build e teste no dispositivo.

## Testar Android
1. Abrir a aba Actions do GitHub e selecionar "Android - APK de teste".
2. Abrir uma execução bem-sucedida e descarregar o artefacto MULTIPNEUS-v0.1.0-android.
3. Extrair o ZIP e abrir MULTIPNEUS-v0.1.0-debug.apk no Android. Autorizar instalação de origem desconhecida apenas se necessário, e revogar a autorização depois.
4. Verificar os quatro separadores, o botão Novo alinhamento, o estado vazio, armazenamento a 0 B e definições. Testar também em modo avião.
5. Enviar capturas do ecrã para validação antes de iniciar a etapa 02.

APK de debug: apenas para teste, não para dados reais. A chave de debug do runner pode mudar entre builds; não depender dela para atualizações ou preservação de dados. Antes de guardar relatórios reais, definir assinatura estável e implementar backup/restauro. O iOS ainda não foi compilado nem assinado.

## Desenvolvimento local
Requer Flutter 3.32.8 e toolchain Android; iOS requer macOS/Xcode.
Executar em bash (Linux/macOS ou Git Bash com Flutter disponível):
```bash
bash scripts/bootstrap.sh
cd .build/alignment_center
flutter pub get
flutter analyze
flutter test
flutter run
```

Os diretórios nativos são gerados no build pelo SDK fixado; o código mantido reside em app/. Não editar apenas .build/ pois é descartável. A versão fixa o SDK e dependências diretas; o lockfile transitivo deverá ser guardado após um build validado.

## Âmbito
Interface de quatro áreas, diretórios privados para futuros PDF/fotos, base SQLite inicial, contagens reais e teste de navegação. Sem câmara, OCR, PDF, pesquisa ou backup funcional ainda. Marca tipográfica provisória, sem logótipo oficial. Nenhum exemplo de cliente incluído. Não liga à CORGHI nem requer servidor.
