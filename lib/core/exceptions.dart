// Exceptions of the crypto layer (see also crypto_interfaces.dart).
//
// The single definitions live in crypto_interfaces.dart so Member B's code and
// this package always throw and catch the exact same types. This library just
// re-exports them under the crypto folder for convenience.
export 'crypto_interfaces.dart'
    show
        CorruptedVaultException,
        InvalidPasswordException,
        TamperedDataException,
        VaultMissingException;
