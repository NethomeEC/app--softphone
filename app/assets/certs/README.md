# cacert.pem

Bundle de autoridades de certificación raíz de Mozilla (el mismo que distribuye curl /
Homebrew `ca-certificates`). La app lo copia a su directorio de soporte y se lo pasa a
pjproject (OpenSSL) para verificar el certificado TLS del FreePBX en todas las plataformas.

Actualizar periódicamente:

```bash
cp "$(brew --prefix)/etc/ca-certificates/cert.pem" app/assets/certs/cacert.pem
```

Licencia: MPL 2.0 (Mozilla CA Certificate Program).
