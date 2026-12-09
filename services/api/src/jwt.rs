// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use jsonwebtoken::{decode, encode, Algorithm, DecodingKey, EncodingKey, Header, Validation};
use nyrex_core::models::TokenClaims;

/// Encode a JWT access token from claims using `EdDSA` (Ed25519).
///
/// `private_key_der` is the Ed25519 private key in PKCS#8 DER form.
pub fn encode_token(
    claims: &TokenClaims,
    private_key_der: &[u8],
) -> Result<String, jsonwebtoken::errors::Error> {
    let mut header = Header::new(Algorithm::EdDSA);
    header.typ = Some("JWT".to_string());
    encode(&header, claims, &EncodingKey::from_ed_der(private_key_der))
}

/// Decode and validate (signature + `exp`) a JWT access token using `EdDSA` (Ed25519).
///
/// `public_key_der` is the raw 32-byte Ed25519 public key.
pub fn decode_token(
    token: &str,
    public_key_der: &[u8],
) -> Result<TokenClaims, jsonwebtoken::errors::Error> {
    decode::<TokenClaims>(
        token,
        &DecodingKey::from_ed_der(public_key_der),
        &Validation::new(Algorithm::EdDSA),
    )
    .map(|data| data.claims)
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::{Duration, Utc};

    // Test-only key pair (PKCS#8 private, raw public). Never use outside tests.
    const PRIV_B64: &str = "MFECAQEwBQYDK2VwBCIEIPOv+1x7QTK9++lp+K5/8+9U1KA5a9fehrseGcBFl21/gSEAUCLZNpuif7WM+F49mxwwnvP441mubTh+iIzuE6S8og0=";
    const PUB_B64: &str = "UCLZNpuif7WM+F49mxwwnvP441mubTh+iIzuE6S8og0=";

    fn keys() -> (Vec<u8>, Vec<u8>) {
        use base64::{engine::general_purpose, Engine as _};
        (
            general_purpose::STANDARD.decode(PRIV_B64).expect("valid base64"),
            general_purpose::STANDARD.decode(PUB_B64).expect("valid base64"),
        )
    }

    #[test]
    fn jwt_round_trip() {
        let (priv_key, pub_key) = keys();
        let claims = TokenClaims {
            sub: "user-123".to_string(),
            iat: Utc::now().timestamp(),
            exp: (Utc::now() + Duration::hours(1)).timestamp(),
            kv: 1,
        };
        let token = encode_token(&claims, &priv_key).expect("encode");
        let decoded = decode_token(&token, &pub_key).expect("decode");
        assert_eq!(decoded.sub, "user-123");
    }

    #[test]
    fn expired_token_is_rejected() {
        let (priv_key, pub_key) = keys();
        let claims = TokenClaims {
            sub: "user-123".to_string(),
            iat: (Utc::now() - Duration::hours(2)).timestamp(),
            exp: (Utc::now() - Duration::hours(1)).timestamp(),
            kv: 1,
        };
        let token = encode_token(&claims, &priv_key).expect("encode");
        assert!(decode_token(&token, &pub_key).is_err());
    }
}
