# Migração para a assinatura de teste estável

Uma única vez. As versões até à 0.3.0-pilot.2 foram assinadas com chaves de depuração temporárias. Os APKs de teste passam a usar o certificado estável registado em `scripts/android-test-signing-cert.pem`, com SHA-256 `1B:78:CE:74:92:9F:1E:7C:75:0C:E5:BE:EB:2A:1E:EA:96:D7:6F:7F:5A:3A:03:50:7A:FD:05:60:44:B7:03:35` (registo: `docs/ASSINATURA-TESTE.md`). A migração só começa depois de o resumo do build mostrar «ESTÁVEL de teste». O Android recusa instalar por cima de uma app assinada com outra chave, por isso a versão atual tem de ser desinstalada uma vez. Desinstalar apaga os dados da app; este procedimento garante que existe uma cópia **verificada** antes disso.

## Ficheiros do artefacto

- `MULTIPNEUS-…-teste-estavel.apk`: a aplicação, «MULTIPNEUS».
- `MULTIPNEUS-…-verificacao-estavel.apk`: «MULTIPNEUS Verificação», outro pacote (`pt.multipneus.alignment_center.verificacao`) com armazenamento próprio. Instala-se ao lado da versão atual sem a substituir e serve só para testar o restauro neste telemóvel.

Se os nomes terminarem em `-temporaria`, **parar**: o build não usou o certificado estável.

## Procedimento

Os passos 1 e 2 fazem-se na versão instalada (interface antiga). Os passos 3 a 5 fazem-se na versão nova (0.4.0 ou seguinte), cuja interface mudou: as definições abrem-se pelo ícone de engrenagem no canto superior direito.

1. **Exportar, na versão atual.** Definições → Cópias de segurança de teste → Exportar. Na folha de partilha, escolher «Guardar no Drive» ou «Ficheiros → Transferências». Abrir a aplicação Ficheiros e confirmar que `MULTIPNEUS-TESTE-….zip` existe e tem tamanho próximo do armazenamento indicado em Definições. Se possível, guardar uma segunda cópia (Drive e computador).
2. **Anotar o estado atual:** número de PDFs em Documentos → Consultar PDFs de teste, e número de capturas guardadas em Capturar.
3. **Testar o restauro sem tocar na versão atual.** Instalar `…-verificacao-estavel.apk`. Abrir «MULTIPNEUS Verificação» → engrenagem → Cópias de segurança → Restaurar ZIP de teste → escolher o ZIP → confirmar.
4. **Verificar na app de verificação:** em Documentos, o mesmo número de relatórios («Relatórios guardados») e de fotografias («Fotografias guardadas») do passo 2; abrir dois PDFs e uma fotografia. Os PDFs antigos mantêm o aspeto com que foram gerados.
   - Se alguma coisa falhar: **parar**. Não desinstalar a versão atual. Enviar capturas de ecrã da mensagem.
5. **Substituir a aplicação** (só depois de o passo 4 correr bem). Desinstalar «MULTIPNEUS». Instalar `…-teste-estavel.apk`. Restaurar o mesmo ZIP e repetir a verificação do passo 4.
6. **Opcional:** desinstalar «MULTIPNEUS Verificação» (Definições do Android → Aplicações). É só uma cópia.

A partir daqui, as versões seguintes assinadas com o certificado estável atualizam por cima, sem desinstalar.

## Limites

- A cópia de teste inclui fotografias, PDFs de teste, identificação opcional do veículo e correções manuais. Não inclui diagnósticos OCR, que se regeneram ao repetir a leitura.
- O ZIP não é encriptado. Contém só dados de teste, sem clientes.
- O restauro valida o manifesto, o SHA-256 de cada ficheiro e a estrutura antes de escrever. Nunca substitui ficheiros existentes.
- Limite de 64 MiB por cópia.
