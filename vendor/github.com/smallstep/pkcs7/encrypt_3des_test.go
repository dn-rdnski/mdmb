package pkcs7

import (
	"bytes"
	"crypto/cipher"
	"crypto/des"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/asn1"
	"math/big"
	"testing"
)

func TestDiagnosticTripleDESEnvelope(t *testing.T) {
	privateKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	recipient := &x509.Certificate{
		PublicKey:    &privateKey.PublicKey,
		RawIssuer:    []byte{0x30, 0x00},
		SerialNumber: big.NewInt(1),
	}
	message := []byte("test CSR")
	der, err := Encrypt(message, []*x509.Certificate{recipient})
	if err != nil {
		t.Fatal(err)
	}

	var wrapper contentInfo
	if _, err := asn1.Unmarshal(der, &wrapper); err != nil {
		t.Fatal(err)
	}
	var envelope envelopedData
	if _, err := asn1.Unmarshal(wrapper.Content.Bytes, &envelope); err != nil {
		t.Fatal(err)
	}
	info := envelope.EncryptedContentInfo
	algorithm := info.ContentEncryptionAlgorithm
	if !algorithm.Algorithm.Equal(asn1.ObjectIdentifier{1, 2, 840, 113549, 3, 7}) {
		t.Fatalf("unexpected envelope cipher: %v", algorithm.Algorithm)
	}

	key, err := rsa.DecryptPKCS1v15(rand.Reader, privateKey, envelope.RecipientInfos[0].EncryptedKey)
	if err != nil {
		t.Fatal(err)
	}
	block, err := des.NewTripleDESCipher(key)
	if err != nil {
		t.Fatal(err)
	}
	plaintext := make([]byte, len(info.EncryptedContent.Bytes))
	cipher.NewCBCDecrypter(block, algorithm.Parameters.Bytes).CryptBlocks(plaintext, info.EncryptedContent.Bytes)
	want := append(message, bytes.Repeat([]byte{des.BlockSize}, des.BlockSize)...)
	if !bytes.Equal(plaintext, want) {
		t.Fatal("3DES decryption did not recover the padded message")
	}
}
