// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use argon2::{
    password_hash::{rand_core::OsRng, PasswordHash, PasswordHasher, PasswordVerifier, SaltString},
    Argon2,
};

/// Hash a secret (the Auth Key, D-046) with Argon2id.
/// Returns the PHC-formatted hash string (salt embedded).
pub fn hash_secret(secret: &[u8]) -> Result<String, argon2::password_hash::Error> {
    let salt = SaltString::generate(&mut OsRng);
    Ok(Argon2::default().hash_password(secret, &salt)?.to_string())
}

/// Verify a secret against a stored Argon2 hash.
pub fn verify_secret(secret: &[u8], hash: &str) -> Result<bool, argon2::password_hash::Error> {
    let parsed_hash = PasswordHash::new(hash)?;
    Ok(Argon2::default().verify_password(secret, &parsed_hash).is_ok())
}

/// Hash a refresh token using BLAKE3 for safe storage in the database.
pub fn hash_token(token: &str) -> String {
    blake3::hash(token.as_bytes()).to_hex().to_string()
}

/// Stable fake salt for an email without an Account (D-046), so
/// `/auth/prelogin` answers the same way for every email.
pub fn fake_salt(server_secret: &[u8; 32], email: &str) -> Vec<u8> {
    blake3::keyed_hash(server_secret, email.as_bytes()).as_bytes()[..16].to_vec()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn secret_hash_and_verify() {
        let secret = [7u8; 32];
        let hash = hash_secret(&secret).unwrap();

        assert!(verify_secret(&secret, &hash).unwrap());
        assert!(!verify_secret(&[8u8; 32], &hash).unwrap());
    }

    #[test]
    fn token_hashing_is_deterministic() {
        assert_eq!(hash_token("some-refresh-token"), hash_token("some-refresh-token"));
        assert_ne!(hash_token("some-refresh-token"), hash_token("different-token"));
    }

    #[test]
    fn fake_salt_is_stable_per_email() {
        let key = [1u8; 32];
        assert_eq!(fake_salt(&key, "a@b.co"), fake_salt(&key, "a@b.co"));
        assert_ne!(fake_salt(&key, "a@b.co"), fake_salt(&key, "c@b.co"));
        assert_eq!(fake_salt(&key, "a@b.co").len(), 16);
    }
}
