#!/usr/bin/env python3
"""Stable Android TEST signing identity derived from one short secret.

The private key is never stored anywhere: it is derived with HKDF-SHA256
from MULTIPNEUS_TEST_SIGNING_SEED (a GitHub Actions secret). Only the public
certificate is kept in the repository (it is embedded in every APK anyway);
the build refuses to sign if the derived key does not match it.

This identity is for test builds only. Production signing is separate,
created and kept by MULTIPNEUS, and never derived from this seed.

  python3 scripts/test_signing.py keystore OUT.p12   # CI: write PKCS12
  python3 scripts/test_signing.py init SEED_FILE      # once: new identity
"""
import datetime
import os
import secrets
import sys
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

CERT = Path(__file__).with_name('android-test-signing-cert.pem')
ALIAS = b'multipneus-teste'
P256_ORDER = int('FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551', 16)


def derive(seed: str) -> ec.EllipticCurvePrivateKey:
    if len(seed) < 32:
        raise SystemExit('Semente demasiado curta.')
    material = HKDF(algorithm=hashes.SHA256(), length=48,
                    salt=b'multipneus-android-test-signing-v1',
                    info=b'ec-p256-private-scalar').derive(seed.encode())
    scalar = int.from_bytes(material, 'big') % (P256_ORDER - 1) + 1
    return ec.derive_private_key(scalar, ec.SECP256R1())


def public_bytes(key) -> bytes:
    return key.public_bytes(serialization.Encoding.DER,
                            serialization.PublicFormat.SubjectPublicKeyInfo)


def keystore(out: str) -> None:
    seed = os.environ.get('MULTIPNEUS_TEST_SIGNING_SEED', '').strip()
    password = os.environ.get('MULTIPNEUS_TEST_KEYSTORE_PASSWORD', '')
    if not seed or not password:
        raise SystemExit('Semente ou palavra-passe temporária em falta.')
    key = derive(seed)
    cert = x509.load_pem_x509_certificate(CERT.read_bytes())
    if public_bytes(cert.public_key()) != public_bytes(key.public_key()):
        raise SystemExit('A semente não corresponde ao certificado de teste do repositório.')
    data = pkcs12.serialize_key_and_certificates(
        ALIAS, key, cert, None, serialization.BestAvailableEncryption(password.encode()))
    fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, 'wb') as handle:
        handle.write(data)


def init(seed_file: str) -> None:
    if CERT.exists():
        raise SystemExit('Já existe um certificado de teste; não substituir sem decisão explícita.')
    seed = secrets.token_urlsafe(32)
    key = derive(seed)
    name = x509.Name([
        x509.NameAttribute(NameOID.COMMON_NAME, 'MULTIPNEUS Alignment Center - TESTE'),
        x509.NameAttribute(NameOID.ORGANIZATIONAL_UNIT_NAME, 'Assinatura de teste, não produção'),
    ])
    start = datetime.datetime(2026, 12, 1, tzinfo=datetime.timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(start).not_valid_after(start + datetime.timedelta(days=365 * 30))
            .sign(key, hashes.SHA256()))
    CERT.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    fd = os.open(seed_file, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, 'w') as handle:
        handle.write(seed + '\n')
    print('SHA-256 do certificado:', cert.fingerprint(hashes.SHA256()).hex(':').upper())


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] == 'keystore':
        keystore(sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == 'init':
        init(sys.argv[2])
    else:
        raise SystemExit(__doc__)
