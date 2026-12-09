// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use crate::error::{CryptoError, Result};
use zeroize::ZeroizeOnDrop;

/// A secure wrapper around the 256-bit (32 byte) AES-GCM vault key.
///
/// Using `ZeroizeOnDrop` ensures that when this key goes out of scope,
/// its memory is overwritten with zeroes to protect against memory scraping.
#[derive(Clone, ZeroizeOnDrop)]
pub struct EncryptionKey {
    inner: [u8; 32],
}

impl EncryptionKey {
    /// Creates a new `EncryptionKey` from a 32-byte slice.
    ///
    /// # Errors
    /// Returns `CryptoError::InvalidKeyLength` if `bytes` is not exactly 32 bytes long.
    pub const fn new(bytes: &[u8]) -> Result<Self> {
        if bytes.len() != 32 {
            return Err(CryptoError::InvalidKeyLength { expected: 32, actual: bytes.len() });
        }
        let mut inner = [0u8; 32];
        inner.copy_from_slice(bytes);
        Ok(Self { inner })
    }

    /// Access the underlying bytes.
    #[must_use]
    pub const fn as_bytes(&self) -> &[u8; 32] {
        &self.inner
    }
}

// Do not implement standard Debug or Display for EncryptionKey to avoid accidental logging.
impl std::fmt::Debug for EncryptionKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "EncryptionKey([REDACTED])")
    }
}
