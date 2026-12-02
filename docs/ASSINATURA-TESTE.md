# Assinatura Android de teste: criar ou substituir a identidade

A identidade de teste é uma chave EC P-256 derivada de uma **semente secreta**. A semente existe apenas em dois sítios: no gestor de palavras-passe do responsável e no segredo `MULTIPNEUS_TEST_SIGNING_SEED` do GitHub Actions. O repositório guarda só o **certificado público** (`scripts/android-test-signing-cert.pem`), que vai dentro de cada APK. Esta identidade não é a de produção.

## Regras

- A semente nunca é escrita em conversas (incluindo com assistentes), mensagens, ficheiros partilhados, commits, issues, capturas de ecrã nem notas.
- Nenhum programador ou assistente precisa de conhecer a semente: o registo é feito pelo CI, que só publica o certificado público.
- Se a semente for exposta, substitui-se. Antes de qualquer APK estável estar instalado, a troca não tem custo. Depois disso, obriga a uma nova migração (`docs/MIGRACAO-ASSINATURA-TESTE.md`).

## Procedimento no telemóvel

1. **Gerar a semente no gestor de palavras-passe.** Criar a entrada «MULTIPNEUS — semente de assinatura de teste» com uma palavra-passe **aleatória de 40 ou mais caracteres** (Bitwarden, 1Password e semelhantes permitem escolher o comprimento). Se o gerador só criar palavras-passe curtas, gerar três e juntá-las na mesma entrada. Nunca inventar nem reutilizar uma palavra-passe.
2. **Criar ou substituir o segredo.** No browser: https://github.com/didi2003pt-pixel/Alinhamento-imp/settings/secrets/actions
   - Se `MULTIPNEUS_TEST_SIGNING_SEED` já existir: ícone do lápis → colar a semente → **Update secret**.
   - Caso contrário: **New repository secret** → Name `MULTIPNEUS_TEST_SIGNING_SEED` → colar a semente → **Add secret**.
   - Tem de ser um *Repository secret* deste repositório (não *Environments*, *Dependabot* nem *Codespaces*).
   - Depois de colar, limpar o histórico da área de transferência do teclado (no Gboard: área de transferência → apagar).
3. **Registar a identidade.** Actions → «Android - APK de teste» → o run mais recente da branch → **Re-run all jobs**. O job **falha de propósito** no passo «Preparar assinatura de teste» e o resumo mostra «Nova identidade de teste por registar», com o certificado público e o SHA-256. Não é produzido nenhum APK.
4. **Commit do certificado público.** O programador copia o certificado do resumo para `scripts/android-test-signing-cert.pem` e faz commit indicando o SHA-256. Confirmar que o SHA-256 do commit é igual ao do resumo do passo 3.
5. **Confirmar.** O build seguinte mostra **«ESTÁVEL de teste»**, o certificado do APK é igual ao registado e os ficheiros terminam em `-estavel.apk`. Só então se faz a migração (`docs/MIGRACAO-ASSINATURA-TESTE.md`).

## Comportamento do CI

| Segredo | Certificado registado | Resultado |
| --- | --- | --- |
| ausente | qualquer | APK com chave temporária (`-temporaria`); não atualiza outras versões |
| presente | corresponde à semente | APK com a identidade estável (`-estavel`); o build verifica o certificado de cada APK |
| presente | ausente ou diferente | sem APK; o certificado público da semente aparece no resumo para registo deliberado |

## Alternativa num computador de confiança

Com Python 3 e o pacote `cryptography`: remover deliberadamente o certificado atual e executar `python3 scripts/test_signing.py init semente.txt`. O comando cria a semente no ficheiro indicado (permissões 600) e o certificado em `scripts/`. Copiar a semente para o gestor de palavras-passe e para o segredo, e apagar `semente.txt` de forma segura. Nunca fazer commit de `semente.txt`.

## Histórico

- 01/12/2026: identidade `7A:C8:BA:E7…43864B6` criada. Nunca foi usada em nenhum APK.
- 02/12/2026: a semente dessa identidade foi exposta numa conversa. O certificado foi retirado do repositório e as cópias da semente no ambiente de desenvolvimento foram destruídas.
- 02/12/2026: nova semente gerada pelo responsável no gestor de palavras-passe e guardada só como *Repository secret*. O CI registou o certificado público (run 46849609687, tentativa 2): EC P-256, autoassinado, válido de 02/12/2026 a 24/11/2056, SHA-256 `1B:78:CE:74:92:9F:1E:7C:75:0C:E5:BE:EB:2A:1E:EA:96:D7:6F:7F:5A:3A:03:50:7A:FD:05:60:44:B7:03:35`.
- 02/12/2026: primeiro build com a identidade estável (run 46858033950, commit `027c8cb`, 0.3.0-pilot.3+21). Os dois APKs foram verificados com `apksigner` e coincidem com o certificado registado. O run anterior (46852610136) ficou parado 26 min no Gradle e foi cancelado pelo limite do job; a keystore foi excluída como causa e cada compilação passou a ter um limite de tempo e diagnóstico.
