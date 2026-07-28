package `in`.patram.app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.charset.StandardCharsets
import java.nio.file.AtomicMoveNotSupportedException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.CipherInputStream
import javax.crypto.CipherOutputStream
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal class SecureStorageProcessor(private val context: Context) {
    private val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
    private val secureRoot = File(context.filesDir, SECURE_DIRECTORY)
    private val assetRoot = File(secureRoot, ASSET_DIRECTORY)
    private val recordRoot = File(secureRoot, RECORD_DIRECTORY)
    private val decryptedRoot = File(context.cacheDir, DECRYPTED_DIRECTORY)

    init {
        assetRoot.mkdirs()
        recordRoot.mkdirs()
        clearDecryptedFiles()
    }

    fun protectFile(sourcePath: String, assetId: String, deleteSource: Boolean): String {
        validateIdentity(assetId)
        val source = requireAppPrivateFile(sourcePath)
        require(source.isFile)
        val target = encryptedFile(assetRoot, assetId)
        encrypt(source, target)
        val materialized = materializedFile(assetId)
        decrypt(target, materialized)
        if (deleteSource && source.canonicalFile != materialized.canonicalFile) {
            check(source.delete() || !source.exists())
        }
        return materialized.path
    }

    fun materializeFile(assetId: String): String {
        validateIdentity(assetId)
        val encrypted = encryptedFile(assetRoot, assetId)
        require(encrypted.isFile)
        val materialized = materializedFile(assetId)
        if (!materialized.isFile) {
            decrypt(encrypted, materialized)
        }
        return materialized.path
    }

    fun writeRecord(recordId: String, value: String) {
        validateIdentity(recordId)
        encryptBytes(
            value.toByteArray(StandardCharsets.UTF_8),
            encryptedFile(recordRoot, recordId),
        )
    }

    fun readRecord(recordId: String): String? {
        validateIdentity(recordId)
        val source = encryptedFile(recordRoot, recordId)
        if (!source.isFile) {
            return null
        }
        return String(decryptBytes(source), StandardCharsets.UTF_8)
    }

    fun deleteAsset(assetId: String) {
        validateIdentity(assetId)
        encryptedFile(assetRoot, assetId).delete()
        materializedFile(assetId).delete()
    }

    fun deleteRecord(recordId: String) {
        validateIdentity(recordId)
        encryptedFile(recordRoot, recordId).delete()
    }

    fun clearDecryptedFiles() {
        if (decryptedRoot.exists()) {
            decryptedRoot.deleteRecursively()
        }
        decryptedRoot.mkdirs()
    }

    fun eraseAll() {
        clearDecryptedFiles()
        if (secureRoot.exists()) {
            secureRoot.deleteRecursively()
        }
        assetRoot.mkdirs()
        recordRoot.mkdirs()
        keyStore.deleteEntry(KEY_ALIAS)
    }

    private fun encrypt(source: File, target: File) {
        target.parentFile?.mkdirs()
        val temporary = File(target.parentFile, "${target.name}.writing")
        if (temporary.exists()) {
            temporary.delete()
        }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, encryptionKey())
        DataOutputStream(BufferedOutputStream(FileOutputStream(temporary))).use { output ->
            output.write(MAGIC)
            output.writeByte(cipher.iv.size)
            output.write(cipher.iv)
            CipherOutputStream(output, cipher).use { encrypted ->
                BufferedInputStream(FileInputStream(source)).use { input ->
                    input.copyTo(encrypted, BUFFER_SIZE)
                }
            }
        }
        replaceAtomically(temporary, target)
    }

    private fun decrypt(source: File, target: File) {
        target.parentFile?.mkdirs()
        val temporary = File(target.parentFile, "${target.name}.writing")
        if (temporary.exists()) {
            temporary.delete()
        }
        DataInputStream(BufferedInputStream(FileInputStream(source))).use { input ->
            val magic = ByteArray(MAGIC.size)
            input.readFully(magic)
            require(magic.contentEquals(MAGIC))
            val ivLength = input.readUnsignedByte()
            require(ivLength in 12..32)
            val iv = ByteArray(ivLength)
            input.readFully(iv)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(
                Cipher.DECRYPT_MODE,
                encryptionKey(),
                GCMParameterSpec(GCM_TAG_BITS, iv),
            )
            FileOutputStream(temporary).use { fileOutput ->
                CipherInputStream(input, cipher).use { decrypted ->
                    decrypted.copyTo(fileOutput, BUFFER_SIZE)
                }
                fileOutput.fd.sync()
            }
        }
        replaceAtomically(temporary, target)
    }

    private fun encryptBytes(value: ByteArray, target: File) {
        target.parentFile?.mkdirs()
        val temporary = File(target.parentFile, "${target.name}.writing")
        if (temporary.exists()) {
            temporary.delete()
        }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, encryptionKey())
        DataOutputStream(BufferedOutputStream(FileOutputStream(temporary))).use { output ->
            output.write(MAGIC)
            output.writeByte(cipher.iv.size)
            output.write(cipher.iv)
            CipherOutputStream(output, cipher).use { encrypted ->
                ByteArrayInputStream(value).use { input ->
                    input.copyTo(encrypted, BUFFER_SIZE)
                }
            }
        }
        replaceAtomically(temporary, target)
    }

    private fun decryptBytes(source: File): ByteArray {
        DataInputStream(BufferedInputStream(FileInputStream(source))).use { input ->
            val magic = ByteArray(MAGIC.size)
            input.readFully(magic)
            require(magic.contentEquals(MAGIC))
            val ivLength = input.readUnsignedByte()
            require(ivLength in 12..32)
            val iv = ByteArray(ivLength)
            input.readFully(iv)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(
                Cipher.DECRYPT_MODE,
                encryptionKey(),
                GCMParameterSpec(GCM_TAG_BITS, iv),
            )
            return CipherInputStream(input, cipher).use { decrypted ->
                ByteArrayOutputStream().use { output ->
                    decrypted.copyTo(output, BUFFER_SIZE)
                    output.toByteArray()
                }
            }
        }
    }

    private fun replaceAtomically(source: File, target: File) {
        try {
            Files.move(
                source.toPath(),
                target.toPath(),
                StandardCopyOption.ATOMIC_MOVE,
                StandardCopyOption.REPLACE_EXISTING,
            )
        } catch (_: AtomicMoveNotSupportedException) {
            Files.move(
                source.toPath(),
                target.toPath(),
                StandardCopyOption.REPLACE_EXISTING,
            )
        }
    }

    private fun encryptionKey(): SecretKey {
        val existing = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) {
            return existing
        }
        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            ANDROID_KEYSTORE,
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }

    private fun encryptedFile(root: File, identity: String): File {
        return File(root, "${digest(identity)}.patram")
    }

    private fun materializedFile(assetId: String): File {
        return File(decryptedRoot, "${digest(assetId)}.asset")
    }

    private fun digest(value: String): String {
        return MessageDigest.getInstance("SHA-256")
            .digest(value.toByteArray(StandardCharsets.UTF_8))
            .joinToString("") { byte -> "%02x".format(byte) }
    }

    private fun validateIdentity(value: String) {
        require(value.length in 1..240)
        require(IDENTITY.matches(value))
        require(!value.contains(".."))
    }

    private fun requireAppPrivateFile(value: String): File {
        val candidate = File(value).canonicalFile
        val allowedRoots = listOfNotNull(
            context.filesDir,
            context.cacheDir,
            context.noBackupFilesDir,
            context.getExternalFilesDir(null),
            context.externalCacheDir,
        ).map { it.canonicalFile }
        require(allowedRoots.any { root ->
            candidate.path == root.path ||
                candidate.path.startsWith("${root.path}${File.separator}")
        })
        return candidate
    }

    private companion object {
        const val ANDROID_KEYSTORE = "AndroidKeyStore"
        const val KEY_ALIAS = "patram_content_key_v1"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val GCM_TAG_BITS = 128
        const val SECURE_DIRECTORY = "patram_secure_v1"
        const val ASSET_DIRECTORY = "assets"
        const val RECORD_DIRECTORY = "records"
        const val DECRYPTED_DIRECTORY = "patram_decrypted_v1"
        const val BUFFER_SIZE = 64 * 1024
        val MAGIC = byteArrayOf(0x50, 0x54, 0x52, 0x31)
        val IDENTITY = Regex("^[A-Za-z0-9_./-]+$")
    }
}
