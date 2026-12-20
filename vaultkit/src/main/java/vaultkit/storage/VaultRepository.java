package vaultkit.storage;

import vaultkit.domain.Vault;
import vaultkit.exception.CorruptedVaultException;
import vaultkit.exception.InvalidMasterPasswordException;

import java.io.IOException;

/** Repository pattern: the rest of the app does not care where or how the vault is stored. */
public interface VaultRepository {
    boolean exists();

    void save(Vault vault, char[] masterPassword) throws IOException;

    Vault load(char[] masterPassword)
            throws IOException, InvalidMasterPasswordException, CorruptedVaultException;
}
