# processLock

A Clarity smart contract for the Stacks blockchain that secures confidential manufacturing process documentation using cryptographic keys managed on-chain, enabling token-gated access for authorized partners.

## Overview

processLock provides a decentralized solution for managing access to sensitive manufacturing documentation. The contract stores encrypted document hashes on-chain and uses a token-based access control system to grant time-limited, revocable permissions to authorized partners.

## Features

- **Encrypted Document Storage**: Store references to encrypted manufacturing documents with cryptographic hash verification
- **Token-Gated Access Control**: Grant and manage time-limited access tokens for authorized partners
- **Multiple Access Levels**: Support for different access levels (read-only, edit, admin, etc.)
- **Token Revocation**: Document owners can revoke access tokens at any time
- **Self-Renunciation**: Partners can voluntarily renounce their own access
- **Document Lifecycle Management**: Create, update, and deactivate documents with soft-delete functionality
- **Access Verification**: On-chain verification of partner access permissions
- **Audit Trail**: Track token grants, revocations, and document changes on-chain

## Technical Specifications

**Blockchain**: Stacks
**Language**: Clarity
**Contract Version**: 1.0.0
**Maximum Tokens per Partner**: 100
**Maximum Tokens per Document**: 100

### Data Structures

#### Documents
- `title`: ASCII string (max 100 characters)
- `encrypted-hash`: 32-byte buffer containing the document's encrypted content hash
- `encryption-key-hash`: 32-byte buffer containing the encryption key hash
- `owner`: Principal address of the document creator
- `created-at`: Block height when document was created
- `updated-at`: Block height when document was last modified
- `is-active`: Boolean flag for soft deletion

#### Access Tokens
- `document-id`: Reference to the protected document
- `granted-to`: Principal address of the authorized partner
- `granted-by`: Principal address who granted access
- `granted-at`: Block height when access was granted
- `expires-at`: Block height when access expires
- `is-revoked`: Boolean flag indicating revocation status
- `access-level`: ASCII string defining permission level (max 20 characters)

### Error Codes

- `u100`: ERR-NOT-AUTHORIZED - Caller lacks permission
- `u101`: ERR-DOCUMENT-NOT-FOUND - Document does not exist or is inactive
- `u102`: ERR-DOCUMENT-ALREADY-EXISTS - Document ID collision (unused)
- `u103`: ERR-INVALID-ACCESS-TOKEN - Token does not exist
- `u104`: ERR-TOKEN-EXPIRED - Expiration time is invalid
- `u105`: ERR-TOKEN-REVOKED - Token has been revoked (unused)
- `u106`: ERR-ALREADY-REVOKED - Token is already revoked

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development tool
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd processLock
```

2. Install dependencies:
```bash
cd processLock_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

## Usage Examples

### Creating a Document

Only the contract owner can create documents:

```clarity
(contract-call? .processLock create-document
    "Process-Manufacturing-Rev3"
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
    0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890
)
;; Returns: (ok u0) - document ID
```

### Granting Access to a Partner

Document owners can grant time-limited access:

```clarity
(contract-call? .processLock grant-access
    u0                          ;; document-id
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; partner principal
    u1000000                    ;; expires-at (block height)
    "read-only"                 ;; access-level
)
;; Returns: (ok u0) - token ID
```

### Checking Access Validity

Verify if a partner has valid access to a document:

```clarity
(contract-call? .processLock has-valid-access
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; partner
    u0                                           ;; document-id
)
;; Returns: (ok {document-id: u0, has-access: true})
```

### Revoking Access

Document owners can revoke access tokens:

```clarity
(contract-call? .processLock revoke-access u0)  ;; token-id
;; Returns: (ok true)
```

### Updating a Document

Update encrypted content and key hashes:

```clarity
(contract-call? .processLock update-document
    u0  ;; document-id
    0xnew-encrypted-hash...
    0xnew-encryption-key-hash...
)
;; Returns: (ok true)
```

## Contract Functions Documentation

### Public Functions

#### create-document
```clarity
(define-public (create-document
    (title (string-ascii 100))
    (encrypted-hash (buff 32))
    (encryption-key-hash (buff 32)))
```
Creates a new encrypted document entry. Only callable by contract owner.

**Parameters:**
- `title`: Document title or identifier
- `encrypted-hash`: Hash of the encrypted document content
- `encryption-key-hash`: Hash of the encryption key

**Returns:** `(ok document-id)` on success

**Errors:** `ERR-NOT-AUTHORIZED` if caller is not contract owner

#### update-document
```clarity
(define-public (update-document
    (document-id uint)
    (new-encrypted-hash (buff 32))
    (new-encryption-key-hash (buff 32)))
```
Updates an existing document's encrypted content and key hashes.

**Parameters:**
- `document-id`: ID of the document to update
- `new-encrypted-hash`: New document content hash
- `new-encryption-key-hash`: New encryption key hash

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-DOCUMENT-NOT-FOUND` if document doesn't exist or is inactive
- `ERR-NOT-AUTHORIZED` if caller is not document owner

#### deactivate-document
```clarity
(define-public (deactivate-document (document-id uint))
```
Soft-deletes a document by marking it as inactive.

**Parameters:**
- `document-id`: ID of the document to deactivate

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-DOCUMENT-NOT-FOUND` if document doesn't exist
- `ERR-NOT-AUTHORIZED` if caller is not document owner

#### grant-access
```clarity
(define-public (grant-access
    (document-id uint)
    (partner principal)
    (expires-at uint)
    (access-level (string-ascii 20)))
```
Grants a time-limited access token to a partner for a specific document.

**Parameters:**
- `document-id`: ID of the document to grant access to
- `partner`: Principal address of the partner receiving access
- `expires-at`: Block height when access expires
- `access-level`: String describing permission level (e.g., "read-only", "edit")

**Returns:** `(ok token-id)` on success

**Errors:**
- `ERR-DOCUMENT-NOT-FOUND` if document doesn't exist or is inactive
- `ERR-NOT-AUTHORIZED` if caller is not document owner
- `ERR-TOKEN-EXPIRED` if expires-at is not in the future

#### revoke-access
```clarity
(define-public (revoke-access (token-id uint))
```
Revokes an access token. Only callable by document owner.

**Parameters:**
- `token-id`: ID of the access token to revoke

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-INVALID-ACCESS-TOKEN` if token doesn't exist
- `ERR-DOCUMENT-NOT-FOUND` if associated document doesn't exist
- `ERR-NOT-AUTHORIZED` if caller is not document owner
- `ERR-ALREADY-REVOKED` if token is already revoked

#### renounce-access
```clarity
(define-public (renounce-access (token-id uint))
```
Allows a partner to voluntarily renounce their own access token.

**Parameters:**
- `token-id`: ID of the access token to renounce

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-INVALID-ACCESS-TOKEN` if token doesn't exist
- `ERR-NOT-AUTHORIZED` if caller is not the token holder
- `ERR-ALREADY-REVOKED` if token is already revoked

### Read-Only Functions

#### get-document
```clarity
(define-read-only (get-document (document-id uint))
```
Retrieves document details by ID.

**Returns:** `(ok (some {document-details}))` or `(ok none)`

#### get-access-token
```clarity
(define-read-only (get-access-token (token-id uint))
```
Retrieves access token details by ID.

**Returns:** `(ok (some {token-details}))` or `(ok none)`

#### get-partner-tokens
```clarity
(define-read-only (get-partner-tokens (partner principal))
```
Retrieves all token IDs associated with a partner.

**Returns:** `(ok (some (list uint)))` or `(ok none)`

#### get-document-tokens
```clarity
(define-read-only (get-document-tokens (document-id uint))
```
Retrieves all token IDs associated with a document.

**Returns:** `(ok (some (list uint)))` or `(ok none)`

#### has-valid-access
```clarity
(define-read-only (has-valid-access (partner principal) (document-id uint))
```
Checks if a partner has any valid, non-expired, non-revoked access token for a document.

**Returns:** `(ok {document-id: uint, has-access: bool})`

#### is-token-valid
```clarity
(define-read-only (is-token-valid (token-id uint))
```
Verifies if a specific token is valid (not revoked, not expired, document is active).

**Returns:** `(ok true)` or `(ok false)`

#### get-document-count
```clarity
(define-read-only (get-document-count))
```
Returns the total number of documents created.

**Returns:** `(ok uint)`

#### get-access-token-count
```clarity
(define-read-only (get-access-token-count))
```
Returns the total number of access tokens issued.

**Returns:** `(ok uint)`

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Update Clarinet.toml for mainnet:
```toml
[network]
name = "mainnet"
```

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

4. Verify the contract on a Stacks explorer

### Post-Deployment

After deployment, note the following:
- The deploying address becomes the CONTRACT-OWNER
- Only CONTRACT-OWNER can create documents
- Document owners can grant/revoke access independently

## Security Notes

### Best Practices

1. **Off-Chain Encryption**: The contract stores only encrypted hashes. Actual document encryption and key management must be handled off-chain using robust encryption standards (AES-256, RSA, etc.).

2. **Key Management**: Encryption key hashes stored on-chain should not reveal the actual encryption keys. Use strong one-way hash functions (SHA-256 or better).

3. **Access Control**:
   - Only CONTRACT-OWNER can create documents
   - Only document owners can grant/revoke access
   - Partners can only renounce their own access
   - All access tokens are time-limited by block height

4. **Token Expiration**: Set reasonable expiration times. Block heights on Stacks are approximately 10 minutes per block. Calculate expiration accordingly.

5. **Revocation**: Access can be revoked at any time by the document owner. Partners should verify token validity before each access attempt.

6. **Audit Trail**: All operations are recorded on-chain, providing an immutable audit trail of access grants, revocations, and document changes.

### Limitations

- Maximum 100 access tokens per partner
- Maximum 100 access tokens per document
- Document titles limited to 100 ASCII characters
- Access levels limited to 20 ASCII characters
- Hash sizes fixed at 32 bytes
- No automatic token cleanup after expiration (tokens remain queryable)

### Threat Model

**Protected Against:**
- Unauthorized document creation
- Unauthorized access grants
- Unauthorized document updates
- Access after token revocation
- Access after token expiration
- Tampering with document hashes

**Not Protected Against:**
- Off-chain encryption key compromise
- Side-channel attacks on encryption implementation
- Social engineering of document owners
- Blockchain reorganizations (use sufficient confirmation depth)

### Recommendations

1. Implement off-chain encryption using industry-standard libraries
2. Use hardware security modules (HSMs) for key storage when possible
3. Regularly rotate encryption keys and update document hashes
4. Monitor access token grants and revocations
5. Implement additional off-chain access logging
6. Use multi-signature wallets for high-value document ownership
7. Conduct regular security audits of both on-chain and off-chain components

## License

ISC

## Contributing

Contributions are welcome. Please ensure all tests pass before submitting pull requests.

## Support

For issues and questions, please open an issue in the repository.
