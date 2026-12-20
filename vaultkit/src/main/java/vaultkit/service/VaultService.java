package vaultkit.service;

import vaultkit.domain.Vault;
import vaultkit.domain.VaultItem;
import vaultkit.exception.CorruptedVaultException;
import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.storage.VaultRepository;

import java.io.IOException;
import java.util.Arrays;
import java.util.List;

/**
 * Business layer between the CLI and the repository: owns the unlocked vault and
 * the master password, and saves after every change.
 */
public final class VaultService implements AutoCloseable {
    private final VaultRepository repository;
    private Vault vault;
    private char[] master;

    public VaultService(VaultRepository repository) {
        if (repository == null) {
            throw new IllegalArgumentException("A repository is required");
        }
        this.repository = repository;
    }

    public boolean exists() {
        return repository.exists();
    }

    public boolean isOpen() {
        return vault != null;
    }

    /** Creates and saves a new, empty vault. The caller keeps ownership of the password array. */
    public void create(char[] masterPassword) throws IOException {
        requireClosed();
        if (repository.exists()) {
            throw new IllegalStateException("A vault already exists");
        }
        Vault fresh = new Vault();
        repository.save(fresh, masterPassword);
        vault = fresh;
        master = masterPassword.clone();
    }

    /** Loads the vault. The caller keeps ownership of the password array. */
    public void unlock(char[] masterPassword)
            throws IOException, InvalidMasterPasswordException, CorruptedVaultException {
        requireClosed();
        Vault loaded = repository.load(masterPassword);
        vault = loaded;
        master = masterPassword.clone();
    }

    public List<VaultItem> items() {
        return open().items();
    }

    public int size() {
        return open().size();
    }

    public List<VaultItem> search(String query) {
        return open().search(query);
    }

    /**
     * Validates, adds and saves. If the save fails the item is removed again, so
     * memory and disk stay in sync.
     *
     * @throws IllegalArgumentException if the item fails its own validation
     */
    public void add(VaultItem item) throws IOException {
        Vault current = open();
        current.add(item);
        try {
            repository.save(current, master);
        } catch (IOException e) {
            current.remove(current.size() - 1);
            throw e;
        }
    }

    /** Removes the item, saves, then wipes it. @return false when the index is out of range */
    public boolean remove(int index) throws IOException {
        Vault current = open();
        if (index < 0 || index >= current.size()) {
            return false;
        }
        VaultItem removed = current.remove(index);
        try {
            repository.save(current, master);
        } catch (IOException e) {
            current.add(removed);
            throw e;
        }
        removed.wipe();
        return true;
    }

    /** Saves the current state without changing the master password. */
    public void save() throws IOException {
        repository.save(open(), master);
    }

    /** Re-encrypts the vault with a new master password. The caller keeps ownership of the array. */
    public void changeMasterPassword(char[] fresh) throws IOException {
        repository.save(open(), fresh);
        Arrays.fill(master, '\0');
        master = fresh.clone();
    }

    /** Wipes the in-memory vault and master password. Safe to call more than once. */
    public void lock() {
        if (vault != null) {
            vault.wipe();
            vault = null;
        }
        if (master != null) {
            Arrays.fill(master, '\0');
            master = null;
        }
    }

    @Override
    public void close() {
        lock();
    }

    private Vault open() {
        if (vault == null) {
            throw new IllegalStateException("The vault is locked");
        }
        return vault;
    }

    private void requireClosed() {
        if (vault != null) {
            throw new IllegalStateException("A vault is already open");
        }
    }
}
