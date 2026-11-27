# Etapa 02 — Captura v0.2.0 (branch de teste)

Não integrar no main antes de a etapa 01 estar compilada e validada. Esta versão permite escolher a câmara ou a galeria, pré-visualizar, confirmar, guardar a fotografia original num diretório privado, consultar e eliminar capturas. Rejeita ficheiros vazios, acima de 30 MB, ilegíveis ou de resolução inferior a 640 × 480 (em qualquer orientação). Não mede a nitidez, não interpreta valores e não emite PDF. A recuperação Android de imagens interrompidas é tentada ao abrir o separador Capturar. Permissões iOS configuradas no bootstrap; iOS ainda não compilado. 

Testar no Android com fotografias fictícias: câmara, galeria, cancelamento, permissões negadas, guardar e voltar a abrir a aplicação, verificar armazenamento, eliminar e modo avião. Não utilizar dados reais até assinatura estável e backup/restauro. O APK debug da etapa 01 pode ter assinatura diferente: desinstalar apenas se não houver dados a preservar.

Dependência: image_picker 1.1.2. Compilação e testes ainda sujeitos a validação.
